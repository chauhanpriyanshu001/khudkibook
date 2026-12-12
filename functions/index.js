'use strict';

/**
 * Automatic clean-up of the community chat.
 *
 * The app refuses abusive messages before they are sent and the Firestore
 * rules refuse them on the server. This function is the last line of defence:
 * it watches for messages that were written by an older app version or by a
 * patched client, deletes them, and leaves a record in `moderation_log` so a
 * moderator can look at them.
 *
 * Deploying it needs the Blaze plan:
 *
 *   firebase login           # with the account that owns the project
 *   firebase deploy --only functions
 *
 * The word list lives in `wordlist.json` and is kept in sync with the app by
 * `test/chat_moderation_test.dart`.
 */

const {onDocumentCreated} = require('firebase-functions/v2/firestore');
const {initializeApp} = require('firebase-admin/app');
const {getFirestore, FieldValue} = require('firebase-admin/firestore');
const {getMessaging} = require('firebase-admin/messaging');

initializeApp();

const db = getFirestore();
const {blocked, phrases, obfuscated} = require('./wordlist.json');

/** Letters people swap for others to slip a word past a filter. */
const LOOKALIKES = {
  0: 'o', 1: 'i', 3: 'e', 4: 'a', 5: 's', 7: 't', '@': 'a', $: 's', '|': 'i',
};

/** Lowercases, folds lookalike letters and drops punctuation. */
function normalize(text) {
  let out = '';
  for (const character of String(text || '').toLowerCase()) {
    out += LOOKALIKES[character] || character;
  }
  return out.replace(/[^a-z0-9ऀ-ॿ઀-૿\s]/g, '');
}

/** `shit` and `shittttt` are the same word. */
function squeeze(word) {
  return word.replace(/(.)\1+/g, '$1');
}

/** `fuck` and `fck` are the same word. */
function withoutVowels(word) {
  return word.replace(/[aeiou]/g, '');
}

function isLatin(word) {
  return /^[a-z0-9]+$/.test(word);
}

function sameWord(left, right) {
  if (left === right) return true;
  if (squeeze(left) === squeeze(right)) return true;
  if (left.length >= 4 && right.length >= 4 && isLatin(left)) {
    return withoutVowels(left) === withoutVowels(right);
  }
  return false;
}

/** Whether the text must not be in the chat. */
function isBlocked(text) {
  const raw = String(text || '').toLowerCase();

  // A word split by dots or spaces is still that word.
  for (const pattern of obfuscated) {
    if (new RegExp(pattern, 'i').test(raw)) return true;
  }

  const tokens = raw.split(/\s+/).map(normalize).filter(Boolean);
  for (const token of tokens) {
    for (const word of blocked) {
      const needle = normalize(word);
      if (needle && sameWord(token, needle)) return true;
    }
  }

  const whole = normalize(raw);
  for (const phrase of phrases) {
    const needle = normalize(phrase);
    if (needle && whole.includes(needle)) return true;
  }
  return false;
}

/** Deletes the message and leaves a record of it. */
async function cleanUp(event, kind) {
  const snap = event.data;
  if (!snap) return;

  const data = snap.data() || {};
  const text = data.text || '';
  if (!isBlocked(text)) return;

  await snap.ref.delete();
  await db.collection('moderation_log').add({
    kind,
    roomId: event.params.roomId || '',
    messageId: event.params.messageId || '',
    replyId: event.params.replyId || '',
    text,
    authorId: data.userId || '',
    username: data.username || '',
    action: 'deleted',
    at: FieldValue.serverTimestamp(),
  });
}

exports.keepChatClean = onDocumentCreated(
  {
    document: 'chat_rooms/{roomId}/messages/{messageId}',
    region: 'asia-south1',
  },
  (event) => cleanUp(event, 'message'),
);

exports.keepRepliesClean = onDocumentCreated(
  {
    document: 'chat_rooms/{roomId}/messages/{messageId}/replies/{replyId}',
    region: 'asia-south1',
  },
  (event) => cleanUp(event, 'reply'),
);

const COURSE_MATCHERS = {
  diploma: /diploma/i,
  be: /bachelor of engineering|\bb\.?e\.?\b|\bbe\b/i,
  me: /master of engineering|\bm\.?e\.?\b|\bm\.?tech\b/i,
};

const PROGRAM_DOMAINS = {
  de: 'diploma',
  be: 'be',
  me: 'me',
};

function matchesAudience(profile, audience) {
  const domains = Array.isArray(audience.domains) ? audience.domains : [];
  const programs = Array.isArray(audience.programs) ? audience.programs : [];
  const semesters = (Array.isArray(audience.semesters) ? audience.semesters : [])
    .map(value => String(value));
  const branches = Array.isArray(audience.branches) ? audience.branches : [];
  const course = String(profile.course || '');
  const semester = String(profile.semester || '');
  const branchSlug = String(profile.branchSlug || '');

  const wantedDomains = new Set(domains);
  for (const program of programs) {
    const domain = PROGRAM_DOMAINS[String(program).toLowerCase()];
    if (domain) wantedDomains.add(domain);
  }

  if (wantedDomains.size) {
    const domainMatch = Array.from(wantedDomains).some(domain => {
      const matcher = COURSE_MATCHERS[domain];
      return matcher ? matcher.test(course) : course.toLowerCase() === domain;
    });
    if (!domainMatch) return false;
  }
  if (semesters.length && !semesters.includes(semester)) return false;
  if (branches.length && !branches.includes(branchSlug)) return false;
  return true;
}

function notificationMessage(token, data) {
  return {
    token,
    notification: {
      title: String(data.title || 'GTU update'),
      body: String(data.body || 'A new GTU update is live.'),
    },
    data: {
      url: String(data.url || ''),
      slug: String(data.slug || ''),
      type: String(data.type || ''),
      topicKey: String(data.topicKey || ''),
    },
    android: {
      priority: 'high',
      notification: {
        channelId: 'gtu_updates',
        sound: 'default',
      },
    },
    apns: {
      payload: {
        aps: {
          sound: 'default',
        },
      },
    },
  };
}

function isInvalidTokenError(error) {
  const code = error && error.code ? String(error.code) : '';
  return code.includes('invalid-registration-token')
    || code.includes('registration-token-not-registered');
}

exports.sendGtuNotification = onDocumentCreated(
  {
    document: 'notification_events/{eventId}',
    region: 'asia-south1',
  },
  async event => {
    const snap = event.data;
    if (!snap) return;
    const data = snap.data() || {};
    if (data.source !== 'gtu_watch' || data.status !== 'pending') return;

    const audience = data.audience || {};
    const profiles = await db.collection('users')
      .where('notificationEnabled', '==', true)
      .get();

    const tokenOwners = new Map();
    for (const doc of profiles.docs) {
      const profile = doc.data() || {};
      if (!matchesAudience(profile, audience)) continue;
      const tokens = Array.isArray(profile.fcmTokens) ? profile.fcmTokens : [];
      for (const token of tokens) {
        if (typeof token === 'string' && token.length > 20) tokenOwners.set(token, doc.id);
      }
    }

    const tokens = Array.from(tokenOwners.keys());
    if (!tokens.length) {
      await snap.ref.update({
        status: 'no_recipients',
        recipients: 0,
        finishedAt: FieldValue.serverTimestamp(),
      });
      return;
    }

    let successCount = 0;
    let failureCount = 0;
    const invalidTokens = [];
    const messaging = getMessaging();

    for (let index = 0; index < tokens.length; index += 500) {
      const chunk = tokens.slice(index, index + 500);
      const result = await messaging.sendAll(chunk.map(token => notificationMessage(token, data)));
      result.responses.forEach((response, offset) => {
        if (response.success) {
          successCount++;
        } else {
          failureCount++;
          if (isInvalidTokenError(response.error)) invalidTokens.push(chunk[offset]);
        }
      });
    }

    for (const token of invalidTokens) {
      const uid = tokenOwners.get(token);
      if (!uid) continue;
      await db.collection('users').doc(uid).update({
        fcmTokens: FieldValue.arrayRemove(token),
      }).catch(() => null);
    }

    await snap.ref.update({
      status: failureCount ? (successCount ? 'partial' : 'failed') : 'sent',
      recipients: tokens.length,
      successCount,
      failureCount,
      finishedAt: FieldValue.serverTimestamp(),
    });
  },
);

exports.awardMaterialReward = onDocumentCreated(
  {
    document: 'materialActivity/{activityId}',
    region: 'asia-south1',
  },
  async event => {
    const snap = event.data;
    if (!snap) return;
    const data = snap.data() || {};
    const uid = data.uid;
    if (typeof uid !== 'string' || !uid) return;
    if (data.kind !== 'view' && data.kind !== 'download') return;

    const activityId = event.params.activityId;
    const grantRef = db.collection('rewardGrants').doc('material_' + activityId);
    const counterRef = db.collection('materialActivityCounters').doc(uid);
    const ledgerRef = db.collection('pointTransactions').doc('material_' + activityId);
    const userRef = db.collection('users').doc(uid);

    await db.runTransaction(async transaction => {
      const grant = await transaction.get(grantRef);
      if (grant.exists) return;

      const counter = await transaction.get(counterRef);
      const previous = counter.exists ? Number(counter.data().count || 0) : 0;
      const count = previous + 1;

      transaction.set(counterRef, {
        uid,
        count,
        updatedAt: FieldValue.serverTimestamp(),
      }, {merge: true});

      if (count % 3 !== 0) return;

      transaction.set(grantRef, {
        uid,
        activityId,
        count,
        awardedAt: FieldValue.serverTimestamp(),
      });
      transaction.set(ledgerRef, {
        uid,
        type: 'earned',
        amount: 1,
        source: 'material_activity',
        activityId,
        createdAt: FieldValue.serverTimestamp(),
      });
      transaction.set(userRef, {
        points: FieldValue.increment(1),
      }, {merge: true});
    });
  },
);

const fs = require('fs');
const path = require('path');
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require('@firebase/rules-unit-testing');
const {
  Timestamp,
  doc,
  getDoc,
  setDoc,
  addDoc,
  collection,
  updateDoc,
  deleteDoc,
  serverTimestamp,
  increment,
} = require('firebase/firestore');

const RULES = fs.readFileSync(
  path.join(__dirname, '..', '..', 'firestore.rules'),
  'utf8',
);

let failures = 0;
async function check(name, fn) {
  try {
    await fn();
    console.log('  ok   ' + name);
  } catch (e) {
    failures += 1;
    console.log('  FAIL ' + name + ' -> ' + e.message.split('\n')[0]);
  }
}

const roomDoc = {
  name: 'General',
  kind: 'general',
  branch: '',
  branchSlug: '',
  semester: '',
};

const message = (userId, username, text) => ({
  userId,
  username,
  text,
  timestamp: serverTimestamp(),
  isDeleted: false,
  replyCount: 0,
  reactions: {},
});

(async () => {
  const env = await initializeTestEnvironment({
    projectId: 'demo-khudki',
    firestore: { rules: RULES },
  });
  const user = (uid) => env.authenticatedContext(uid).firestore();
  const guest = () => env.unauthenticatedContext().firestore();

  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/admin1'), { username: 'Mod', isAdmin: true });
    await setDoc(doc(db, 'users/alice'), {
      username: 'Alice',
      isAdmin: false,
      points: 100,
      contributionsCount: 1,
      badges: ['first_upload'],
    });
    await setDoc(doc(db, 'users/bob'), { username: 'Bob', isAdmin: false });
    await setDoc(doc(db, 'users/muted'), {
      username: 'Muted',
      isAdmin: false,
      chatBannedUntil: Timestamp.fromMillis(Date.now() + 3600000),
    });
    await setDoc(doc(db, 'users/expired'), {
      username: 'Expired',
      isAdmin: false,
      chatBannedUntil: Timestamp.fromMillis(Date.now() - 3600000),
    });
    await setDoc(doc(db, 'notification_events/gtu_demo'), {
      source: 'gtu_watch',
      status: 'pending',
      slug: 'gtu-demo',
      title: 'GTU update',
      body: 'Sem 4 result declared',
      url: 'https://khudkibook.in/blog/gtu-demo',
      createdAt: '2026-09-27T12:00:00.000Z',
    });
    await setDoc(doc(db, 'rewards/coffee'), {
      title: 'Coffee voucher',
      cost: 40,
      active: true,
      stock: 10,
    });
    await setDoc(doc(db, 'rewards/exam_guide'), {
      title: 'Exam guide',
      cost: 5000,
      active: true,
      stock: 1,
    });
  });

  console.log('rooms');
  await check('a guest can read a room', () =>
    assertSucceeds(getDoc(doc(guest(), 'chat_rooms/general'))));
  await check('a student can create the room (ensureRoom payload)', () =>
    assertSucceeds(setDoc(doc(user('alice'), 'chat_rooms/general'), roomDoc)));
  await check('ensureRoom on an existing room (same fields)', () =>
    assertSucceeds(setDoc(doc(user('alice'), 'chat_rooms/general'), roomDoc)));
  await check('a student can update the activity line', () =>
    assertSucceeds(
      updateDoc(doc(user('alice'), 'chat_rooms/general'), {
        lastMessage: 'hi',
        lastMessageBy: 'Alice',
        lastTimestamp: serverTimestamp(),
        messageCount: increment(1),
      }),
    ));
  await check('a guest cannot create a room', () =>
    assertFails(setDoc(doc(guest(), 'chat_rooms/other'), roomDoc)));
  await check('a student cannot rewrite the room name', () =>
    assertFails(
      updateDoc(doc(user('alice'), 'chat_rooms/general'), { name: 'Hacked' }),
    ));
  await check('only a moderator can delete a room', () =>
    assertFails(deleteDoc(doc(user('alice'), 'chat_rooms/general'))));

  console.log('messages');
  await check('a guest can read messages', () =>
    assertSucceeds(getDoc(doc(guest(), 'chat_rooms/general/messages/m1'))));
  const mine = await addDoc(
    collection(user('alice'), 'chat_rooms/general/messages'),
    message('alice', 'Alice', 'hello'),
  ).then((ref) => ref.path);
  const other = await addDoc(
    collection(user('bob'), 'chat_rooms/general/messages'),
    message('bob', 'Bob', 'hi alice'),
  ).then((ref) => ref.path);

  await check('a guest cannot post', () =>
    assertFails(
      addDoc(
        collection(guest(), 'chat_rooms/general/messages'),
        message('ghost', 'Ghost', 'hi'),
      ),
    ));
  await check('a student cannot post as somebody else', () =>
    assertFails(
      addDoc(
        collection(user('alice'), 'chat_rooms/general/messages'),
        message('bob', 'Bob', 'not me'),
      ),
    ));
  await check('an empty message is refused', () =>
    assertFails(
      addDoc(
        collection(user('alice'), 'chat_rooms/general/messages'),
        message('alice', 'Alice', ''),
      ),
    ));
  await check('a student can react', () =>
    assertSucceeds(
      updateDoc(doc(user('alice'), mine), {
        reactions: { like: ['alice'] },
      }),
    ));
  await check('a student can edit their own text', () =>
    assertSucceeds(updateDoc(doc(user('alice'), mine), { text: 'hello!' })));
  await check("a student cannot edit somebody else's text", () =>
    assertFails(updateDoc(doc(user('alice'), other), { text: 'edited' })));
  await check('a student can remove their own message', () =>
    assertSucceeds(
      updateDoc(doc(user('alice'), mine), {
        isDeleted: true,
        deletedBy: 'alice',
      }),
    ));
  await check("a student cannot remove somebody else's message", () =>
    assertFails(
      updateDoc(doc(user('alice'), other), {
        isDeleted: true,
        deletedBy: 'alice',
      }),
    ));

  console.log('replies');
  await check('a student can reply', () =>
    assertSucceeds(
      addDoc(
        collection(user('alice'), other + '/replies'),
        message('alice', 'Alice', 'reply'),
      ),
    ).then((ref) => ref));
  await check('the reply counter can be bumped', () =>
    assertSucceeds(
      updateDoc(doc(user('alice'), other), { replyCount: increment(1) }),
    ));
  await check('a student cannot reply as somebody else', () =>
    assertFails(
      addDoc(
        collection(user('alice'), other + '/replies'),
        message('bob', 'Bob', 'fake'),
      ),
    ));

  console.log('mute');
  await check('a muted student cannot post', () =>
    assertFails(
      addDoc(
        collection(user('muted'), 'chat_rooms/general/messages'),
        message('muted', 'Muted', 'hello'),
      ),
    ));
  await check('a muted student cannot reply', () =>
    assertFails(
      addDoc(
        collection(user('muted'), other + '/replies'),
        message('muted', 'Muted', 'reply'),
      ),
    ));
  await check('an expired mute lets the student post again', () =>
    assertSucceeds(
      addDoc(
        collection(user('expired'), 'chat_rooms/general/messages'),
        message('expired', 'Expired', 'hello'),
      ),
    ));
  await check('a muted student can still read', () =>
    assertSucceeds(getDoc(doc(user('muted'), 'chat_rooms/general/messages/m1'))));
  await check('a moderator can mute a student', () =>
    assertSucceeds(
      updateDoc(doc(user('admin1'), 'users/bob'), {
        chatBannedUntil: Timestamp.fromMillis(Date.now() + 3600000),
      }),
    ));
  await check('a student cannot clear their own mute', () =>
    assertFails(
      updateDoc(doc(user('muted'), 'users/muted'), {
        chatBannedUntil: null,
      }),
    ));
  await check('a student cannot shorten their own mute', () =>
    assertFails(
      updateDoc(doc(user('muted'), 'users/muted'), {
        chatBannedUntil: Timestamp.fromMillis(Date.now() - 1000),
      }),
    ));

  console.log('word filter');
  await check('a spam word is refused', () =>
    assertFails(
      addDoc(
        collection(user('alice'), 'chat_rooms/general/messages'),
        message('alice', 'Alice', 'I will CHEAT the exam'),
      ),
    ));
  await check('a masked word passes', () =>
    assertSucceeds(
      addDoc(
        collection(user('alice'), 'chat_rooms/general/messages'),
        message('alice', 'Alice', 'I will **** the exam'),
      ),
    ));
  await check('a regional word in Gujarati script is refused', () =>
    assertFails(
      addDoc(
        collection(user('alice'), 'chat_rooms/general/messages'),
        message('alice', 'Alice', 'તું ભોસડી છે'),
      ),
    ));
  await check('a regional word in Devanagari is refused', () =>
    assertFails(
      addDoc(
        collection(user('alice'), 'chat_rooms/general/messages'),
        message('alice', 'Alice', 'तू माँदरचोद है'),
      ),
    ));
  await check('an obfuscated slur is refused', () =>
    assertFails(
      addDoc(
        collection(user('alice'), 'chat_rooms/general/messages'),
        message('alice', 'Alice', 'f.u.c.k you'),
      ),
    ));
  await check('a word that merely contains a listed one passes', () =>
    assertSucceeds(
      addDoc(
        collection(user('alice'), 'chat_rooms/general/messages'),
        message('alice', 'Alice', 'I attended a hackathon yesterday'),
      ),
    ));
  await check('an innocent sentence passes', () =>
    assertSucceeds(
      addDoc(
        collection(user('alice'), 'chat_rooms/general/messages'),
        message('alice', 'Alice', 'Does anybody have the class assignment?'),
      ),
    ));
  await check('a spam phrase is refused', () =>
    assertFails(
      addDoc(
        collection(user('alice'), 'chat_rooms/general/messages'),
        message('alice', 'Alice', 'Click here to win free money'),
      ),
    ));

  console.log('profiles');
  await check('a student can edit their profile', () =>
    assertSucceeds(updateDoc(doc(user('alice'), 'users/alice'), { branch: 'IT' })));
  await check('a student cannot make themselves a moderator', () =>
    assertFails(updateDoc(doc(user('alice'), 'users/alice'), { isAdmin: true })));
  await check('a moderator can edit any profile', () =>
    assertSucceeds(updateDoc(doc(user('admin1'), 'users/bob'), { semester: '5' })));

  console.log('reports and feedback');
  await check('a student can report a message', () =>
    assertSucceeds(
      addDoc(collection(user('alice'), 'reports'), {
        roomId: 'general',
        messageId: 'm1',
        reporterId: 'alice',
        timestamp: serverTimestamp(),
        resolved: false,
      }),
    ));
  await check('a student cannot report in somebody else name', () =>
    assertFails(
      addDoc(collection(user('alice'), 'reports'), {
        roomId: 'general',
        messageId: 'm1',
        reporterId: 'bob',
        timestamp: serverTimestamp(),
        resolved: false,
      }),
    ));
  await check('a student cannot read the report queue', () =>
    assertFails(getDoc(doc(user('alice'), 'reports/x'))));
  await check('a moderator can read the report queue', () =>
    assertSucceeds(getDoc(doc(user('admin1'), 'reports/x'))));
  await check('a guest can send feedback', () =>
    assertSucceeds(
      addDoc(collection(guest(), 'feedback'), {
        email: 'a@b.c',
        message: 'Great app',
        timestamp: serverTimestamp(),
      }),
    ));
  await check('a guest cannot read feedback', () =>
    assertFails(getDoc(doc(guest(), 'feedback/x'))));

  console.log('library');
  await check('a student cannot write materials', () =>
    assertFails(setDoc(doc(user('alice'), 'materials/x'), { title: 'fake' })));
  await check('a moderator can write materials', () =>
    assertSucceeds(setDoc(doc(user('admin1'), 'materials/x'), { title: 'notes' })));


  console.log('contributions');
  const upload = (uid, title) => ({
    uid,
    displayName: 'Alice',
    email: 'alice@gtu.ac.in',
    college: 'Diploma',
    subjectCode: '3161301',
    subjectName: 'Programming in C',
    branch: 'Computer Engineering',
    sem: '3',
    type: 'notes',
    title,
    year: '2025',
    description: 'Unit 1 and 2',
    fileName: 'notes.pdf',
    fileSize: 1024,
    storagePath: 'contributions/' + uid + '/notes.pdf',
    downloadUrl: 'https://example.invalid/notes.pdf',
    status: 'pending',
    submittedAt: serverTimestamp(),
  });
  const mineUpload = await addDoc(
    collection(user('alice'), 'contributions'),
    upload('alice', 'Unit 1 notes'),
  ).then((ref) => ref.path);

  await check('a student can send an upload', () =>
    assertSucceeds(
      addDoc(collection(user('bob'), 'contributions'), upload('bob', 'Notes')),
    ));
  await check('a student cannot send an upload in another name', () =>
    assertFails(
      addDoc(collection(user('bob'), 'contributions'), upload('alice', 'Fake')),
    ));
  await check('an upload cannot start as approved', () =>
    assertFails(
      addDoc(
        collection(user('bob'), 'contributions'),
        Object.assign(upload('bob', 'Notes'), { status: 'approved' }),
      ),
    ));
  await check('an upload needs a title', () =>
    assertFails(
      addDoc(
        collection(user('bob'), 'contributions'),
        Object.assign(upload('bob', ''), {}),
      ),
    ));
  await check('a file of more than 20 MB is refused', () =>
    assertFails(
      addDoc(
        collection(user('bob'), 'contributions'),
        Object.assign(upload('bob', 'Big'), { fileSize: 21 * 1024 * 1024 }),
      ),
    ));
  await check('a student can read their own upload', () =>
    assertSucceeds(getDoc(doc(user('alice'), mineUpload))));
  await check("a student cannot read somebody else's upload", () =>
    assertFails(getDoc(doc(user('bob'), mineUpload))));
  await check('a moderator can read every upload', () =>
    assertSucceeds(getDoc(doc(user('admin1'), mineUpload))));
  await check('a student cannot approve an upload', () =>
    assertFails(
      updateDoc(doc(user('alice'), mineUpload), { status: 'approved' }),
    ));
  await check('a moderator can approve an upload', () =>
    assertSucceeds(
      updateDoc(doc(user('admin1'), mineUpload), { status: 'approved' }),
    ));
  const withdrawable = await addDoc(
    collection(user('bob'), 'contributions'),
    upload('bob', 'To withdraw'),
  );
  await check('a student can withdraw their own waiting upload', () =>
    assertSucceeds(deleteDoc(doc(user('bob'), withdrawable.path))));
  await check("a student cannot withdraw somebody else's upload", () =>
    assertFails(deleteDoc(doc(user('bob'), mineUpload))));

  console.log('points');
  await check('a student cannot give themselves points', () =>
    assertFails(updateDoc(doc(user('alice'), 'users/alice'), { points: 9999 })));
  await check('a student cannot give themselves a badge', () =>
    assertFails(
      updateDoc(doc(user('alice'), 'users/alice'), { badges: ['champion'] }),
    ));
  await check('a student cannot raise their upload count', () =>
    assertFails(
      updateDoc(doc(user('alice'), 'users/alice'), { contributionsCount: 99 }),
    ));
  await check('a student can spend their points', () =>
    assertSucceeds(updateDoc(doc(user('alice'), 'users/alice'), { points: 60 })));
  await check('a moderator can award points', () =>
    assertSucceeds(
      updateDoc(doc(user('admin1'), 'users/alice'), {
        points: 120,
        contributionsCount: 2,
        badges: ['first_upload', 'rising_star'],
      }),
    ));

  console.log('rewards');
  await check('the rewards are public', () =>
    assertSucceeds(getDoc(doc(guest(), 'rewards/coffee'))));
  await check('only a moderator can change the rewards', () =>
    assertFails(setDoc(doc(user('alice'), 'rewards/coffee'), { cost: 1 })));
  await check('a student can ask for a reward they can pay for', () =>
    assertSucceeds(
      setDoc(doc(user('alice'), 'redemptionRequests/r1'), {
        uid: 'alice',
        rewardId: 'coffee',
        rewardTitle: 'Coffee voucher',
        cost: 40,
        status: 'requested',
        createdAt: serverTimestamp(),
      }),
    ));
  await check('a student cannot ask for a reward they cannot pay for', () =>
    assertFails(
      setDoc(doc(user('alice'), 'redemptionRequests/r2'), {
        uid: 'alice',
        rewardId: 'exam_guide',
        rewardTitle: 'Exam guide',
        cost: 5000,
        status: 'requested',
        createdAt: serverTimestamp(),
      }),
    ));
  await check('a student cannot ask for a reward in another name', () =>
    assertFails(
      setDoc(doc(user('bob'), 'redemptionRequests/r3'), {
        uid: 'alice',
        rewardId: 'coffee',
        rewardTitle: 'Coffee voucher',
        cost: 10,
        status: 'requested',
        createdAt: serverTimestamp(),
      }),
    ));
  await check('a student cannot fulfil their own request', () =>
    assertFails(
      updateDoc(doc(user('alice'), 'redemptionRequests/r1'), {
        status: 'fulfilled',
      }),
    ));
  await check('a moderator can fulfil a request', () =>
    assertSucceeds(
      updateDoc(doc(user('admin1'), 'redemptionRequests/r1'), {
        status: 'fulfilled',
      }),
    ));
  await check('a student can write their own spending', () =>
    assertSucceeds(
      setDoc(doc(user('alice'), 'pointTransactions/t1'), {
        uid: 'alice',
        type: 'redeemed',
        amount: -40,
        reason: 'Redeemed',
        refId: 'r1',
        createdAt: serverTimestamp(),
      }),
    ));
  await check("a student cannot write what they 'earned'", () =>
    assertFails(
      setDoc(doc(user('alice'), 'pointTransactions/t2'), {
        uid: 'alice',
        type: 'earned',
        amount: 500,
        reason: 'Nice try',
        refId: 'r1',
        createdAt: serverTimestamp(),
      }),
    ));
  await check("a student cannot read somebody else's ledger", () =>
    assertFails(getDoc(doc(user('bob'), 'pointTransactions/t1'))));
  await check('a student can read their own ledger', () =>
    assertSucceeds(getDoc(doc(user('alice'), 'pointTransactions/t1'))));

  console.log('notification events');
  await check('a student can read the GTU update inbox', () =>
    assertSucceeds(getDoc(doc(user('alice'), 'notification_events/gtu_demo'))));
  await check('a guest cannot read the GTU update inbox', () =>
    assertFails(getDoc(doc(guest(), 'notification_events/gtu_demo'))));
  await check('a student cannot forge a GTU update', () =>
    assertFails(
      setDoc(doc(user('alice'), 'notification_events/forged'), {
        title: 'Fake result',
        createdAt: '2026-09-27T12:00:00.000Z',
      }),
    ));
  await check('a moderator cannot write a GTU update', () =>
    assertFails(
      setDoc(doc(user('admin1'), 'notification_events/forged_admin'), {
        title: 'Fake result',
        createdAt: '2026-09-27T12:00:00.000Z',
      }),
    ));

  await env.cleanup();
  console.log(failures === 0 ? '\nALL RULES CHECKS PASSED' : `\n${failures} FAILED`);
  process.exit(failures === 0 ? 0 : 1);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});

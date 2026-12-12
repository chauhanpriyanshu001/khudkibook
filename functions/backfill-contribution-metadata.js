'use strict';

const { applicationDefault, initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');

initializeApp({
  credential: applicationDefault(),
  storageBucket:
    process.env.FIREBASE_STORAGE_BUCKET || 'khudkibook-7c412.firebasestorage.app',
});

const dryRun = process.argv.includes('--dry-run');
const validStatuses = new Set(['pending', 'approved', 'rejected']);

function ownerFromPath(filePath, fallback) {
  const parts = String(filePath || '').split('/');
  if (parts.length >= 3 && parts[0] === 'contributions' && parts[1]) {
    return parts[1];
  }
  return fallback;
}

async function main() {
  const snap = await getFirestore().collection('contributions').get();
  const bucket = getStorage().bucket();
  let updated = 0;
  let missing = 0;
  let skipped = 0;

  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const filePath = data.filePath || data.storagePath || '';
    if (!filePath) {
      skipped += 1;
      continue;
    }

    const status = validStatuses.has(data.status) ? data.status : 'pending';
    const metadata = {
      uid: ownerFromPath(filePath, data.uid || ''),
      status,
    };

    if (!metadata.uid) {
      skipped += 1;
      continue;
    }

    const file = bucket.file(filePath);
    const [exists] = await file.exists();
    if (!exists) {
      missing += 1;
      continue;
    }

    if (!dryRun) {
      await file.setMetadata({ metadata });
    }
    updated += 1;
  }

  console.log(
    `${dryRun ? 'Would update' : 'Updated'} ${updated} file(s); ` +
      `missing ${missing}; skipped ${skipped}.`,
  );
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});

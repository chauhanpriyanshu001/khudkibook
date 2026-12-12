const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const fs = require('fs');
const path = require('path');

const pdf = Buffer.from([0x25, 0x50, 0x44, 0x46, 0x2d, 0x31, 0x2e, 0x37]);
const zip = Buffer.from([0x50, 0x4b, 0x03, 0x04, 0x00, 0x00]);
const pending = { uid: 'alice', status: 'pending' };
const approved = { uid: 'alice', status: 'approved' };

let failures = 0;

async function check(name, run) {
  try {
    await run();
    console.log(`  ok   ${name}`);
  } catch (e) {
    failures += 1;
    console.log(`  FAIL ${name}: ${e && e.message}`);
  }
}

(async () => {
  const env = await initializeTestEnvironment({
    projectId: 'demo-khudki',
    storage: {
      rules: fs.readFileSync(
        path.join(__dirname, '..', '..', 'storage.rules'),
        'utf8',
      ),
    },
  });

  const asUser = (uid) => env.authenticatedContext(uid).storage();
  const asGuest = () => env.unauthenticatedContext().storage();

  const put = (ctx, path, data, contentType, customMetadata) =>
    ctx.ref(path).put(data, {
      contentType,
      ...(customMetadata ? { customMetadata } : {}),
    });

  await check('a student can upload their own pending PDF', () =>
    assertSucceeds(
      put(
        asUser('alice'),
        'contributions/alice/1_notes.pdf',
        pdf,
        'application/pdf',
        pending,
      ),
    ));

  await check('an upload must be marked pending', () =>
    assertFails(
      put(
        asUser('alice'),
        'contributions/alice/2_no_metadata.pdf',
        pdf,
        'application/pdf',
      ),
    ));

  await check('an upload cannot claim another owner in metadata', () =>
    assertFails(
      put(
        asUser('alice'),
        'contributions/alice/3_wrong_uid.pdf',
        pdf,
        'application/pdf',
        { uid: 'bob', status: 'pending' },
      ),
    ));

  await check('a student cannot upload a file that is not a PDF', () =>
    assertFails(
      put(
        asUser('alice'),
        'contributions/alice/4_notes.zip',
        zip,
        'application/zip',
        pending,
      ),
    ));

  await check('a student cannot write into somebody else\'s folder', () =>
    assertFails(
      put(
        asUser('bob'),
        'contributions/alice/5_notes.pdf',
        pdf,
        'application/pdf',
        { uid: 'bob', status: 'pending' },
      ),
    ));

  await check('a student can read their own pending upload', () =>
    assertSucceeds(
      asUser('alice').ref('contributions/alice/1_notes.pdf').getMetadata(),
    ));

  await check('a guest cannot read a pending upload', () =>
    assertFails(
      asGuest().ref('contributions/alice/1_notes.pdf').getMetadata(),
    ));

  await check('an upload cannot publish itself', () =>
    assertFails(
      put(
        asUser('alice'),
        'contributions/alice/6_not_approved.pdf',
        pdf,
        'application/pdf',
        approved,
      ),
    ));

  await check('a moderator can publish a pending upload', () =>
    env.withSecurityRulesDisabled((ctx) =>
      ctx
        .storage()
        .ref('contributions/alice/6_public.pdf')
        .put(pdf, { contentType: 'application/pdf', customMetadata: approved }),
    ));

  await check('anybody can read an approved contribution', () =>
    assertSucceeds(
      asGuest().ref('contributions/alice/6_public.pdf').getMetadata(),
    ));

  await env.cleanup();
  console.log(
    failures === 0 ? '\nALL STORAGE CHECKS PASSED' : `\n${failures} FAILED`,
  );
  process.exit(failures === 0 ? 0 : 1);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});

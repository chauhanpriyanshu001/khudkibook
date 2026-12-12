# Rules tests

The rules are the last line of defence, so they are tested the same way the
app is: with the real rule file, against the emulator, with a signed-in
student and a moderator.

```
cd tool/rules-test
npm install
npm run firestore   # chat moderation + contributions
npm run storage     # the contribution file store
```

`firestore_rules_test.js` covers the chat rules (`isCleanText`, the mute,
reports, the moderator queue) and the contribution rules (uploads, the point
ledger, the rewards, the redemption requests). `storage_rules_test.js` covers
the contribution store: own folder only, PDF only, 20MB max.

Both scripts read the rule file from the repository root, so a change in
`firestore.rules` or `storage.rules` is picked up without copying anything.

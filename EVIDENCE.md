# Homework 02 - ChatBoard Evidence + Reflection Worksheet

**Status:** PREPARATORY DOCUMENT. Do not submit as a completed test report until
real release-build evidence and your personal analysis have been added.

**Name:** [ENTER]  **Test date:** [ENTER]  **Device/Android version:** [ENTER]
**GitHub repository URL:** [ENTER]  **Release APK filename/hash:** [ENTER]

## What has actually been checked (2026-12-14)

- Source files exist and have been packaged.
- JavaScript rules test **syntax check** completed with `node --check`.
- Firestore Emulator Suite tests **not run**: dependencies/emulator not available.
- Flutter analyzer, widget tests and APK build **not run**: Flutter/Android SDK
  not available in the current execution container.
- Firebase project deployment **not run**: no configured target project/account.
- Android device launch and multi-device streams **not run**.
- Seven PNG images are DESIGN PREVIEWS; **not** captured from Flutter or Firebase.

## Test matrix - replace NOT RUN with actual observed behavior

| ID | Action | Expected | Observed | Result | Evidence to attach |
| --- | --- | --- | --- | --- | --- |
| R01 | Install exact release APK and launch | Splash, then login | NOT RUN | NOT RUN | APK hash + splash photo |
| R02 | Register with invalid email/short password | Form validates and blocks | NOT RUN | NOT RUN | Screenshot |
| R03 | Register valid profile | Private document with 5 required fields | NOT RUN | NOT RUN | Auth and Firestore console |
| R04 | Sign out, relaunch, sign in | Board only when authenticated | NOT RUN | NOT RUN | Two screenshots |
| R05 | Start on empty messages collection | Intentional empty state | NOT RUN | NOT RUN | App screenshot |
| R06 | Create a message | One owned timestamped document | NOT RUN | NOT RUN | App + Firestore console |
| R07 | Second device creates message | First device updates live, no refresh | NOT RUN | NOT RUN | Video/screenshots |
| R08 | Edit owned message | One document text and editedAt change | NOT RUN | NOT RUN | Before/after |
| R09 | Delete owned message among several | Only selected document disappears | NOT RUN | NOT RUN | Before/after |
| R10 | Anonymous SDK read | `permission-denied` | NOT RUN | NOT RUN | Real emulator/SDK log |
| R11 | Other-user update and delete | `permission-denied` both | NOT RUN | NOT RUN | Real emulator/SDK log |
| R12 | Forged `authorUid` on create | `permission-denied` | NOT RUN | NOT RUN | Real emulator/SDK log |
| R13 | Rapid Post double-tap | Exactly one document | NOT RUN | NOT RUN | Firestore query screenshot |
| R14 | Two concurrent transactions, same ID | Exactly one document | NOT RUN | NOT RUN | `npm test` output |
| R15 | Offline post transaction | Helpful error; retry on reconnect | NOT RUN | NOT RUN | Device screenshot/log |
| S01 | Emulator Explorer | Demo data only; production untouched | NOT RUN | NOT RUN | Emulator UI + real project |
| S02 | Rules Unit Tester | Rules tests succeed | NOT RUN | NOT RUN | Terminal output |
| S04 | Idempotent Alchemist | Same ID results in one record | NOT RUN | NOT RUN | Test output and count |
| MAIN | Release Readiness Gate | Every R01-R15 relevant case passes on exact APK | NOT RUN | NOT RUN | Release test record |

### Caption format for every REAL screenshot

**Figure [number] - [action].** Expected: [...]. Observed: [...].
Result: PASS/FAIL. Source: real test on [device + build hash].

Do not label a preview image or planned test as PASS. Do not change evidence to
match an expected behavior if it was not observed.

## Firestore schema decision

See `ARCHITECTURE.md` for every field and its authorized writer. Passwords are
managed by Firebase Authentication, never written into a Firestore document.
`users/{uid}` is private to its owner; `messages/{id}` is shared for reads by
signed-in members but owner-controlled for edits/deletes. The descriptive role
is fixed to `member` at creation and grants no privileges.

## Critical-thinking case file 1 - The Ghost Editor (draft answer)

**Diagnosis.** A rule like `allow read, write: if request.auth != null;` only
checks whether a user is signed in, not whether they authored the document.
Demos passed because testers voluntarily edited only their own posts. A raw
REST client can bypass the hidden menu and submit another user's document ID.
That is an authorization bug, not an authentication bug.

**Fix.** Give all authenticated users read access, but require the existing
message owner to equal `request.auth.uid` for update/delete, require the author
UID on create to equal the signed-in UID, and prevent changes to `authorUid`,
`authorName` and `createdAt`. See `firestore.rules`.

**Trade-off.** Prevents client-side ownership transfer; an administrative
transfer would need a trusted server workflow. It also adds a rules lookup of
the private profile on message create to verify `authorName`.

**Proof to collect.** Use Ada and Grace authenticated test contexts. Ada creates
`messages/m1`. Grace's raw `updateDoc` and `deleteDoc` must fail with a
Firestore permission error while Ada's operations pass. Add an anonymous read
denial. The automated test suite describes this experiment but was not run here.

## Critical-thinking case file 2 - The Runaway Dupes (draft answer)

**Diagnosis.** Firestore can queue ordinary offline writes and sync after a
reconnection. Repeated `add()` operations allocate different random IDs. The
client-side Post button guard stops a fast double tap in the same screen but
cannot always recognize a retry after a timeout, app restart or queued write.
Two identical text payloads do not prove whether one or two requests were made.

**Decision.** Use a stable document ID per submission attempt and a
create-if-absent Firestore transaction. Both concurrent calls or retries using
that ID target the same document, which is created only once. Keep the button
disabled while pending as a separate UX improvement.

**Trade-off and residual risk.** Transactions fail offline rather than queueing,
so the user must reconnect and retry. The ID is currently stored only in memory;
if the app dies before an acknowledgement, a new attempt after restart may get a
new ID. A durable draft/request key would address that. Users may intentionally
send identical text twice after the first success.

**Proof to collect.** Run two simultaneous creates with the same request ID,
verify exactly one Firestore document, and check the live listener. Then test
an offline transaction, reconnect, retry, and inspect the count. The test code
contains the concurrent case; actual results are still needed.

## AI comparison - do not invent the student's original prediction

**Student's five pre-AI predictions:** [ADD YOUR OWN GENUINE NOTES, IF ANY]

**AI tool and date:** ChatGPT (GPT-6), December 14, 2026. The assistant
suggested auth-state routing, a stable `snapshots()` listener, server timestamp
fields, owner-enforced Firestore rules and transactional deduplication.

**Important claim requiring verification:** General Firestore mobile writes
may be queued offline, but Firestore transactions require connectivity. This is
why the app's idempotent message POST should show an offline error rather than
promise that it will sync later. Compare the actual device test to the official
Firestore offline and transaction references below. Do not claim an experiment
has confirmed this until it is run.

**Comparison with your prediction:** [ADD BEFORE/AFTER DECISION IN YOUR WORDS]

**Official evidence:**
- https://firebase.google.com/docs/firestore/manage-data/enable-offline
- https://firebase.google.com/docs/firestore/manage-data/transactions
- https://firebase.google.com/docs/firestore/query-data/listen
- https://firebase.google.com/docs/auth/flutter/start

## Reflection prompts - technical starting points, NOT invented observations

1. **Expectation vs. obtained:** Expected signed-in board actions to propagate
   to the ordered listener. **Actually observed:** [NOT TESTED]. Record the
   specific discrepancy, if any, plus its root cause after testing.
2. **Debug evidence:** A static source inspection found incorrectly escaped
   regex characters in the earlier rule draft; the rule expression was
   simplified and corrected. **Runtime retest:** [NOT TESTED]. Compare the
   corrected rule to an emulator denial or success before claiming a fix.
3. **Next improvement:** Add a bounded live query plus cursor pagination to
   avoid reading an unbounded board as the app scales.
4. **Privacy decision:** Passwords are Auth-managed, while only the five
   profile attributes are stored under a rules-protected user document.
   Client UI should not store tokens or credentials manually.
5. **Cloud vs device:** Cloud stores profiles/posts for cross-device access;
   the UI holds text drafts and same-request IDs only in memory. The Firebase
   SDK manages the cached session. Clearing app data may clear session/cache
   but does not delete cloud documents. Verify persistence with real tests.
6. **Scale:** One unlimited `orderBy(createdAt).snapshots()` listener is simple
   but costly as history grows. A live bounded window with historical cursor
   pagination reduces reads at the cost of old-page immediate updates.

## Release-readiness Main Spice record

- Exact installed APK build and SHA-256: [NOT BUILT]
- Device/emulator and Android version: [NOT TESTED]
- Firebase project ID (non-sensitive): [NOT CONFIGURED]
- Registration + profile record: [NOT RUN]
- Create/read/edit/delete: [NOT RUN]
- Live second-device changes: [NOT RUN]
- Signed-out and cross-user denials: [NOT RUN]
- Double-submission result: [NOT RUN]
- Final PASS/FAIL: **NOT VERIFIED**

## Screens supplied with this package

The `previews/01_splash.png` through `previews/07_invalid_login.png` files are
watermarked visual representations of the intended UI. They were **not**
produced from a running Flutter APK and do **not** prove Firebase behavior.
Replace these illustrations in the submitted evidence document with real
captured screenshots from the tested release build and Firebase console.
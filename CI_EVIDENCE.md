# Verified automated security-rules evidence

**Date:** 2026-12-14

**System under test:** Firebase Emulator Suite / Firestore Security Rules, using isolated project `demo-chatboard`, not production `chatboard-b98f3`.

**GitHub Actions run:** https://github.com/Moksha2609/ChatBoard/actions/runs/49364833452

**Recorded outcome:** 12 tests passed, 0 failed. The GitHub Actions `firestore-rules` job completed successfully.

The suite covers:
- correct-UID private user-record create/read and schema enforcement
- signed-out read rejection and cross-UID private profile access rejection
- profile editing/deletion/forged-role rejection
- signed-in public board reads and signed-out denial
- author create/update/delete success
- other-user update/delete denial
- forged author UID, author display name and extra-field rejection
- immutable ownership/creation time and content validation
- idempotent same-ID transaction retry
- live listener observing a second account's message
- default-deny unknown collection access

**Limitations:** This is automated **emulator** evidence. It does not prove that Firestore production rules have been deployed or that the exact release APK has been built, installed, and tested. Release-readiness Main Spice remains incomplete.

**Expected vs observed:** Expected all allowed operations to succeed, all prohibited operations to fail, and the live listener to receive the new message. Observed 12 successful test cases, including intentionally denied Firestore requests inside `assertFails` checks. **Result: PASS for the emulator rules suite.**

Never treat screenshot design previews as screenshots of a running app.

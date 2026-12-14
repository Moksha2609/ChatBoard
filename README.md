# ChatBoard - Homework 02

A compact Flutter message board for Android. Firebase Authentication proves identity;
Cloud Firestore Security Rules decide what each authenticated user is allowed to
read or write. Flutter widgets own presentation, `AuthService` owns account/profile
operations, and `BoardService` owns all message CRUD.

**Delivery status (updated 2026-12-14):** GitHub project: https://github.com/Moksha2609/ChatBoard ; Firebase project ID: `chatboard-b98f3`. These links identify the intended destination; they do not establish successful deployment. Source code, rules, emulator configuration,
12 automated rules test cases, three chosen spice implementations/workflows,
GitHub CI, and evidence worksheet are prepared. **The Firestore rules test suite passed 12/12 in GitHub Actions** (see [CI_EVIDENCE.md](CI_EVIDENCE.md)). The Flutter APK has **not** been
built, installed, or runtime-verified; the rules test suite **has passed on the GitHub-hosted Firestore emulator**, but was not executed locally. The seven image previews
are explicitly *design illustrations*, not screenshots from an emulator/device.
A Firebase project, generated credentials/configuration, real release APK and
actual evidence captures are still necessary for submission.

## Features

- Branded splash while Firebase initializes; retry on initialization failure.
- Create account with first name, last name, email and password; validate input.
- Sign in/sign out; `authStateChanges()` switches between account screen and board.
- Create one private `users/{uid}` record with UID, names, role=`member`, and
  server registration timestamp. Interrupted profile creation can be repaired.
- Create, list and live-stream, edit and delete messages with typed service methods.
- Message IDs generated once per posting attempt, transaction-based retry dedupe.
- Empty/loading/error views and clear error messages.
- Security rules enforce signed-in reads, owner-only writes and immutable author.
- Local Firebase Emulator Suite integration, automated rules tests and CI workflow.

## Folder structure

```
lib/main.dart                  Splash, registration/login, auth route, board UI
lib/services.dart              AuthService, BoardService, typed data objects
lib/firebase_options.dart      Safe placeholder - replace with FlutterFire output
firestore.rules                Firestore authorization policy
firebase.json                  Rules file and Emulator Suite ports
tests/rules.test.mjs           Automated rules unit tests
.github/workflows/            GitHub CI for rules tests and optional remote APK
ARCHITECTURE.md                Firestore field map, writers, trade-offs
EVIDENCE.md                    Evidence worksheet, case files, reflection drafts
previews/*.png                 Labeled concept images, NOT test evidence
setup.ps1 / setup.sh           Generate Android platform files
```

## Run on Windows (once disk space is available)

Requirements: installed Flutter SDK, Android SDK/device or emulator, Java 21,
Node 22+, a Firebase account and internet access for packages/build tools.

```powershell
cd chatboard
powershell -ExecutionPolicy Bypass -File .\setup.ps1
flutter doctor
```

1. Use the already-created Firebase project at https://console.firebase.google.com/project/chatboard-b98f3/overview .
2. In **Authentication > Sign-in method**, enable **Email/Password**.
3. In **Firestore Database**, create the database in an appropriate region.
4. Register the **Android app**, package ID `com.example.chatboard` (the ID
   produced by the included scaffold command).
5. Install Firebase CLI and FlutterFire CLI if needed:

   ```powershell
   npm install -g firebase-tools
   dart pub global activate flutterfire_cli
   firebase login
   flutterfire configure --platforms=android --project chatboard-b98f3
   ```

6. **Allow FlutterFire to overwrite the placeholder** `lib/firebase_options.dart`.
   It should produce a real `DefaultFirebaseOptions.currentPlatform`. Never
   use the placeholder in production.
7. Deploy your rules to the right project:

   ```powershell
   firebase deploy --only firestore:rules --project chatboard-b98f3
   flutter run
   ```

8. Confirm first registration creates `users/{uid}` with exactly five keys;
   then post, edit, delete, sign out and test a second user.

**Do not** enable anonymous Firestore access. The UI hiding edit/delete controls
for other authors is not the permission boundary - the rules file is.

## Test locally without touching production

From `chatboard`:

```powershell
npm install
npm test
```

The test command starts the Firestore emulator on port 8080 with project
`demo-chatboard`, mocks authenticated users, runs the 12 rules-test cases, and
stops the emulator. No production project or real credentials are used.

To run the actual app against emulators:

```powershell
npx firebase emulators:start --project demo-chatboard --only auth,firestore
flutter run --dart-define=USE_EMULATOR=true
```

An Android emulator reaches the host at `10.0.2.2`. For a **physical phone**,
pass `--dart-define=EMULATOR_HOST=YOUR_COMPUTER_LAN_IP` and ensure local firewall
access. The debug Android manifest enables cleartext traffic only in debug mode.
The emulator UI appears at http://localhost:4000/ . Capture it if completing
Emulator Explorer. Emulated data is separate from real production data.

## Build the release APK

```powershell
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

A successful build alone does **not** complete Main Spice. Install and test the
**exact same APK** on a device. Capture the full register/login, private user
record, create/read/edit/delete, live multi-client stream, rules denials and
same-ID double-submit behavior. Also record APK hash (`Get-FileHash`), device,
expected/observed, and result. Production Firebase credentials/configuration are
required; this source ZIP does not contain them.

**Low-storage alternative:** Copy the source to a dedicated GitHub repository
and use `.github/workflows/android-release.yml` on a hosted GitHub runner.
Provide either your real generated FlutterFire options via `FIREBASE_OPTIONS_DART_B64`,
or your Firebase Android client `google-services.json` file via
`GOOGLE_SERVICES_JSON_B64` as a repository secret. The latter is transformed
into Android-only `lib/firebase_options.dart` by the included Python helper.
Neither option can be invented from the Firebase project ID alone. The workflow builds and uploads the APK as a
GitHub Actions artifact, so no local Android build files are created. This still
does not install/test that release artifact for you. The workflow is manual
(`workflow_dispatch`) to avoid building with missing Firebase configuration.

## Chosen Extra Spices - undergraduate pathway

1. **Emulator Explorer:** emulator configuration and isolated workflow ready;
   a real emulator UI screenshot and production non-impact observation remain.
2. **Rules Unit Tester:** 12 Node cases written for profile, anonymous, wrong-UID,
   malformed message, tampering, valid CRUD, idempotence and live listener;
   a real successful `npm test` output remains to be captured.
3. **Idempotent Alchemist:** a stable request ID and transactional `create-if-
   absent` implemented. A real double-submit test with exactly one Firestore
   document remains to be captured.

**Required Main Spice:** not verified until the *release APK* is installed,
used and documented. Do not claim it is done based on source review.

## Architecture, decisions and privacy

See [ARCHITECTURE.md](ARCHITECTURE.md). `member` is a descriptive role that cannot
authorize access, and rules prevent a user changing it. Passwords are never
stored in Firestore. This is one shared authenticated board, not chat rooms or
anonymous public access. `registrationDateTime`, `createdAt`, and `editedAt` are
server timestamps; author identity and creation date are immutable. Posts are
idempotent for **one request ID**, not permanently deduplicated by text.

For offline behavior, Firestore normal writes can be locally queued, but
Firestore transactions fail while offline. We chose a transaction for once-only
creation; retries after connectivity returns reuse the same in-memory ID. A
process crash can lose that ID: durable request-ID persistence is future work.

## Submission and evidence

See [EVIDENCE.md](EVIDENCE.md) and `ChatBoard_Evidence_Packet.pdf` (provided
alongside the project ZIP). You must replace all NOT RUN entries with **genuine**
results from your release build and screenshots. Concept images cannot stand in
for Firebase-console, emulator, permission-denied, or APK proof. Submit repository
URL, release APK and one PDF/Word evidence document only after validation.

## Official references checked

- Firebase Flutter setup: https://firebase.google.com/docs/flutter/setup
- Firebase Auth for Flutter: https://firebase.google.com/docs/auth/flutter/start
- Firestore live listeners: https://firebase.google.com/docs/firestore/query-data/listen
- Firestore rules: https://firebase.google.com/docs/firestore/security/rules-conditions
- Rules emulator tests: https://firebase.google.com/docs/rules/unit-tests
- Firestore transactions: https://firebase.google.com/docs/firestore/manage-data/transactions
- Offline behavior: https://firebase.google.com/docs/firestore/manage-data/enable-offline
- Flutter Android release: https://docs.flutter.dev/deployment/android

## Cloud-only Android configuration alternative (2026-12-14)

When Firebase's Android app is registered, download its `google-services.json`
(client configuration, **not** a service-account key). Its `package_name` must
match `com.example.chatboard` and `project_id` must be `chatboard-b98f3`.

The workflow accepts one of two GitHub Actions secrets:

- `FIREBASE_OPTIONS_DART_B64`: generated FlutterFire `firebase_options.dart`, base64 encoded.
- `GOOGLE_SERVICES_JSON_B64`: Android `google-services.json`, base64 encoded.

The workflow does not require both. A Python helper validates the project/package
while converting the Android JSON client config into `FirebaseOptions`. The
converter itself is independently tested with synthetic example data:
`python3 -m unittest discover -s scripts -p 'test_*.py'`.
This converter does **not** enable Authentication, create the Firestore database,
or deploy Firestore Security Rules. Those require an authorized Firebase account.
No real Firebase credentials have been supplied, and no cloud deployment has
been performed in the current chat.
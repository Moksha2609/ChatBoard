# ChatBoard Firebase integration checklist

Target Firebase project: **chatboard-b98f3** (project ID).
Target GitHub repository: https://github.com/Moksha2609/ChatBoard .
Android application ID: **com.example.chatboard**.

These project identifiers do not grant authentication to the Firebase project and cannot substitute for the Firebase Android app ID and API key. Do **not** invent identifiers.

## In the Firebase Console

1. Open https://console.firebase.google.com/project/chatboard-b98f3/overview .
2. Open **Project settings** (gear) → **Your apps** → add Android application if one does not yet exist. Enter **com.example.chatboard** (match the package ID in Flutter scaffold). A display nickname is optional.
3. Under **Build → Authentication → Sign-in method**, enable **Email/Password** (not just the Email link option).
4. Under **Build → Firestore Database**, create a database if absent, choosing your preferred region. Use locked/production-mode rules initially.
5. Run `flutterfire configure --project=chatboard-b98f3 --platforms=android` in a Flutter development environment authenticated to the same Google account. This registers/matches the Android app and generates `lib/firebase_options.dart`. Generated client config is *not a service-account secret*; service-account JSON/private keys should never be placed in this public repo.
6. Deploy `firestore.rules` to this project using `firebase deploy --only firestore:rules --project chatboard-b98f3` after logging into Firebase CLI or through an authorized Firebase connector. Running tests against `demo-chatboard` never deploys these rules.

## For the remote GitHub Actions APK build

The release workflow intentionally refuses to build when Firebase configuration is missing. Once `lib/firebase_options.dart` is generated, set GitHub Actions secret `FIREBASE_OPTIONS_DART_B64` to its base64-encoded file contents. Alternatively commit the generated non-secret `firebase_options.dart` only if no credentials besides public Firebase client configuration are present, and adjust the workflow to use that file. No service-account key, password, or access token belongs in the repo.

GitHub Actions may build an APK remotely, without using local Android SDK disk space. It cannot prove the Main Spice without installing the **same release APK** on Android and capturing actual observations. UI concept images are not runtime test evidence.

## Verification checklist (pending real execution)

- [ ] The Android app is registered in project `chatboard-b98f3` and `firebase_options.dart` contains its actual appId/API key.
- [ ] Email/Password is enabled.
- [ ] Firestore database is provisioned and rules deployed.
- [ ] Android release build succeeds on GitHub Actions.
- [ ] The installed release APK passes registration, login, CRUD, streaming, ownership denial, duplicate post tests.
- [ ] Real device/emulator screenshots are captured and labeled with observed outcomes.

## Cloud configuration without local FlutterFire CLI

If you already registered the Android Firebase app, its `google-services.json`
can provide the *client* Android Firebase options. To generate a local options file:

```bash
python3 scripts/firebase_options_from_google_services.py \
  --input google-services.json --output lib/firebase_options.dart \
  --project chatboard-b98f3 --package com.example.chatboard
```

The GitHub Actions Android workflow also accepts the base64-encoded file via
`GOOGLE_SERVICES_JSON_B64` as a GitHub Actions secret, avoiding a local SDK.
This **does not** authorize deployment or create backend services.
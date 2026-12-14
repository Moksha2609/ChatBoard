# Architecture and security rationale

## Trust boundaries

Authentication is performed by Firebase Authentication (email/password and
`authStateChanges()`). Authorization is evaluated by Cloud Firestore Security
Rules independently of the client UI. Hiding a menu is a usability safeguard,
not access control. A fake role value can never grant write privileges.

## Firestore schema, writers, and scope

| Path | Field | Writer | Access policy |
| --- | --- | --- | --- |
| `users/{uid}` | `uid` | AuthService at registration, once | Owner `get` only; equals path uid |
| `users/{uid}` | `firstName` | AuthService, once | Owner `get` only; 1-60 characters |
| `users/{uid}` | `lastName` | AuthService, once | Owner `get` only; 1-60 characters |
| `users/{uid}` | `role` | AuthService, once | Literal `member` only; NOT authority |
| `users/{uid}` | `registrationDateTime` | Server timestamp, once | Must equal `request.time` |
| `messages/{messageId}` | `text` | Author create/update | Signed-in read; author write only; 1-1000 chars |
| `messages/{messageId}` | `authorUid` | Author create, immutable | Must equal signed-in UID |
| `messages/{messageId}` | `authorName` | Author create, immutable | Matches name in author's profile |
| `messages/{messageId}` | `createdAt` | Server timestamp on create | Immutable, equals `request.time` |
| `messages/{messageId}` | `editedAt` | Null on create, server timestamp on update | Author update only |

Public board = shared with all **authenticated** users, not with anonymous Internet
users. Private account documents are not listed and cannot be read by another
user. No passwords are stored in Firestore. Unmatched paths are denied.

## Service ownership and lifecycle

- `AuthService` owns Firebase Auth and per-user profile persistence.
- `BoardService` owns every message collection operation, including the
  stable `snapshots()` stream used by the board.
- `SplashScreen` initializes Firebase before either service is constructed.
- `AuthGate` observes one stable auth stream; `ProfileGate` observes the
  private profile stream. Board widget owns one stream, and Flutter's
  `StreamBuilder` cancels its subscription when disposed.
- Profile creation is a UID-keyed idempotent transaction. Auth and Firestore
  cannot share a single atomic transaction. If an interrupted registration
  leaves an Auth account with no profile, the repair screen requires profile
  completion before board access.

## Duplicate/offline decisions

Posting uses a stable request ID retained for retries of the same draft. A
Firestore transaction creates the document **only if it does not exist**. A
busy flag also blocks immediate double-clicks, but is not the security
mechanism. The request ID remains only in memory, so a process death while
sending can leave an ambiguous result; a durable ID would improve this.

Firestore mobile SDK can cache reads and queue ordinary writes offline. Our
idempotent transaction **requires network** and may fail rather than queue. We
intentionally choose this behavior to avoid duplicate posts; it must be tested
on an actual device. Existing message update/delete operations may be queued
when offline. Neither behavior is a replacement for server rules.

## Scale considerations

One ordered collection stream is adequate for the small assignment board. With
100,000 messages, fetching all documents repeatedly is expensive. Next step:
windowed live `orderBy('createdAt', descending: true).limit(50)` for current
posts, with cursor pagination (`startAfterDocument`) for older pages.

## Authoritative references

- https://firebase.google.com/docs/flutter/setup
- https://firebase.google.com/docs/firestore/security/rules-conditions
- https://firebase.google.com/docs/firestore/query-data/listen
- https://firebase.google.com/docs/firestore/manage-data/transactions
- https://firebase.google.com/docs/firestore/manage-data/enable-offline
- https://firebase.google.com/docs/rules/unit-tests
- https://docs.flutter.dev/deployment/android
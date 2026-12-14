import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Firebase Auth proves identity; Firestore rules independently authorize access.
class AuthService {
  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  User? get currentUser => _auth.currentUser;

  /// True while register() runs. Auth reports the new user before the profile
  /// is saved, so the UI must not offer profile repair during this window.
  final ValueNotifier<bool> registering = ValueNotifier<bool>(false);
  late final Stream<User?> authState = _auth.authStateChanges();

  Future<void> register({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
  }) async {
    registering.value = true;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(), password: password,
      );
      final uid = credential.user?.uid;
      if (uid == null) throw StateError('Registration did not return a user ID.');
      // Firebase Auth and Firestore are separate services, so they cannot share
      // a transaction. ProfileGate repairs an interrupted profile creation.
      await ensureProfile(UserProfile(
        uid: uid, firstName: firstName.trim(), lastName: lastName.trim(),
      ));
    } finally {
      registering.value = false;
    }
  }

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(), password: password,
    );
  }

  Future<void> signOut() => _auth.signOut();

  Stream<UserProfile?> watchProfile(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      return UserProfile.fromDocument(snapshot);
    });
  }

  /// Safe to retry: the UID is a deterministic doc ID and no updates are allowed.
  Future<void> ensureProfile(UserProfile profile) async {
    if (_auth.currentUser?.uid != profile.uid) {
      throw StateError('A user may only create their own profile.');
    }
    final reference = _db.collection('users').doc(profile.uid);
    await _db.runTransaction((transaction) async {
      if (!(await transaction.get(reference)).exists) {
        transaction.set(reference, <String, Object?>{
          'uid': profile.uid,
          'firstName': profile.firstName,
          'lastName': profile.lastName,
          'role': 'member',
          'registrationDateTime': FieldValue.serverTimestamp(),
        });
      }
    });
  }
}

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.firstName,
    required this.lastName,
  });

  final String uid;
  final String firstName;
  final String lastName;
  String get displayName => '$firstName $lastName';

  factory UserProfile.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data()!;
    return UserProfile(
      uid: data['uid'] as String,
      firstName: data['firstName'] as String,
      lastName: data['lastName'] as String,
    );
  }
}

class BoardMessage {
  const BoardMessage({
    required this.id,
    required this.text,
    required this.authorUid,
    required this.authorName,
    this.createdAt,
    this.editedAt,
  });

  final String id;
  final String text;
  final String authorUid;
  final String authorName;
  final Timestamp? createdAt;
  final Timestamp? editedAt;

  factory BoardMessage.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return BoardMessage(
      id: doc.id,
      text: data['text'] as String,
      authorUid: data['authorUid'] as String,
      authorName: data['authorName'] as String,
      createdAt: data['createdAt'] as Timestamp?,
      editedAt: data['editedAt'] as Timestamp?,
    );
  }
}

/// Only this service makes message collection requests.
class BoardService {
  BoardService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;
  CollectionReference<Map<String, dynamic>> get _messages =>
      _db.collection('messages');

  String newRequestId() => _messages.doc().id;

  Stream<List<BoardMessage>> watchMessages() => _messages
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snapshot) => snapshot.docs.map(BoardMessage.fromDocument).toList());

  Future<void> createMessage({
    required String requestId,
    required UserProfile author,
    required String text,
  }) async {
    final content = text.trim();
    if (content.isEmpty || content.length > 1000) {
      throw ArgumentError('Message must contain 1 to 1000 characters.');
    }
    final reference = _messages.doc(requestId);
    // Retrying the SAME request ID is idempotent, even across overlapping calls.
    // Unlike normal Firestore writes, transactions require connectivity.
    await _db.runTransaction((transaction) async {
      if (!(await transaction.get(reference)).exists) {
        transaction.set(reference, <String, Object?>{
          'text': content,
          'authorUid': author.uid,
          'authorName': author.displayName,
          'createdAt': FieldValue.serverTimestamp(),
          'editedAt': null,
        });
      }
    });
  }

  Future<void> updateMessage(String id, String text) {
    final content = text.trim();
    if (content.isEmpty || content.length > 1000) {
      throw ArgumentError('Message must contain 1 to 1000 characters.');
    }
    return _messages.doc(id).update(<String, Object>{
      'text': content,
      'editedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteMessage(String id) => _messages.doc(id).delete();
}

String friendlyError(Object error) {
  if (error is FirebaseException) {
    switch (error.code) {
      case 'email-already-in-use':
        return 'This email address already has an account.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'The email or password is incorrect.';
      case 'weak-password':
        return 'Choose a password with at least six characters.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'permission-denied':
        return 'Permission denied. You do not have access to do that.';
      case 'unavailable':
      case 'network-request-failed':
        return 'You appear to be offline. Reconnect and retry.';
    }
  }
  if (error is TimeoutException) {
    return 'No connection yet. Your change will sync when you reconnect.';
  }
  if (error is ArgumentError) return error.message.toString();
  return 'Something went wrong. Please try again.';
}

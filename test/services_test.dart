import 'dart:async';

import 'package:chatboard/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('display name combines first and last name', () {
    const profile = UserProfile(uid: 'a', firstName: 'Ada', lastName: 'Lovelace');
    expect(profile.displayName, 'Ada Lovelace');
  });

  test('permission errors map to safe feedback', () {
    final error = FirebaseException(
      plugin: 'cloud_firestore', code: 'permission-denied',
    );
    expect(friendlyError(error), contains('Permission denied'));
  });

  test('offline errors suggest a retry', () {
    final error = FirebaseException(
      plugin: 'cloud_firestore', code: 'unavailable',
    );
    expect(friendlyError(error), contains('Reconnect'));
  });

  test('write timeouts say the change will sync', () {
    expect(friendlyError(TimeoutException('slow')), contains('will sync'));
  });
}

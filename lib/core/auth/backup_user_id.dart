import 'package:firebase_auth/firebase_auth.dart';

/// Firebase Auth UID used consistently for backup, restore, and local prefs keys.
String? getBackupUserId() => FirebaseAuth.instance.currentUser?.uid;

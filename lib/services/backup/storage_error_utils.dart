import 'package:firebase_storage/firebase_storage.dart';

/// Storage errors that are expected during restore (file never uploaded, wrong ext).
bool isBenignStorageError(Object? error) {
  if (error == null) return false;
  if (error is FirebaseException) {
    return error.code == 'object-not-found' ||
        error.code == 'not-found' ||
        error.code == '-13010';
  }
  final text = error.toString();
  return text.contains('object-not-found') ||
      text.contains('not-found') ||
      text.contains('-13010');
}

/// Billing / quota issues — user must fix Firebase console.
bool isBillingStorageError(Object? error) {
  if (error == null) return false;
  final text = error.toString().toLowerCase();
  return text.contains('402') ||
      text.contains('delinquent') ||
      text.contains('billing') ||
      text.contains('quota-exceeded');
}

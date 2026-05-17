import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';
import 'package:sunshine_life_hub/features/cloud/services/authentication_guard.dart';

/// Tam çıkış: Google/Firebase oturumu + cloud guard + Riverpod auth state.
/// Sıra önemli — önce Google, sonra Firebase (sessiz giriş kalıntısı kalmasın).
Future<void> performFullSignOut(WidgetRef ref) async {
  try {
    await ref.read(authenticationGuardProvider).signOut();
  } catch (_) {}
  if (FirebaseAuth.instance.currentUser != null) {
    await FirebaseAuth.instance.signOut();
  }
  await ref.read(authProvider.notifier).signOut();
}

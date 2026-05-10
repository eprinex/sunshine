import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';
import 'package:sunshine_life_hub/features/auth/models/google_user_model.dart';

void main() {
  group('AuthProvider State Management Improvements', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    test('AuthProvider initializes with correct default state', () {
      final authState = container.read(authProvider);
      
      expect(authState.isAuthenticated, false);
      expect(authState.user, null);
      expect(authState.isLoading, false);
      expect(authState.error, null);
    });

    test('AuthProvider state management preserves existing behavior', () {
      final authNotifier = container.read(authProvider.notifier);
      final initialState = container.read(authProvider);
      
      // Verify initial state matches expected behavior
      expect(initialState.isAuthenticated, false);
      expect(initialState.user, null);
      
      // Test state copying functionality
      final newState = initialState.copyWith(isLoading: true);
      expect(newState.isLoading, true);
      expect(newState.isAuthenticated, false); // Preserved
      expect(newState.user, null); // Preserved
    });

    test('AuthState copyWith preserves existing values when not specified', () {
      final testUser = GoogleUserModel(
        id: 'test123',
        email: 'test@example.com',
        displayName: 'Test User',
        photoUrl: 'https://example.com/photo.jpg',
        signInTime: DateTime.now(),
      );
      
      final originalState = AuthState(
        isAuthenticated: true,
        user: testUser,
        isLoading: false,
        error: null,
      );
      
      // Test partial updates preserve other values
      final updatedState = originalState.copyWith(isLoading: true);
      
      expect(updatedState.isAuthenticated, true); // Preserved
      expect(updatedState.user, testUser); // Preserved
      expect(updatedState.isLoading, true); // Updated
      expect(updatedState.error, null); // Preserved
    });

    test('AuthProvider Firebase Auth integration is properly initialized', () {
      final authNotifier = container.read(authProvider.notifier);
      
      // Verify that the notifier was created successfully
      // This indirectly tests that Firebase Auth integration doesn't break initialization
      expect(authNotifier, isNotNull);
      
      // Verify initial state is correct
      final state = container.read(authProvider);
      expect(state.isAuthenticated, false);
      expect(state.user, null);
    });
  });
}
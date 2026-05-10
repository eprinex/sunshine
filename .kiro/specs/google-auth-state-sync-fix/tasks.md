# Implementation Plan

- [ ] 1. Write bug condition exploration test
  - **Property 1: Bug Condition** - Auth State Not Updated After CloudAuthScreen Sign-In
  - **CRITICAL**: This test MUST FAIL on unfixed code - failure confirms the bug exists
  - **DO NOT attempt to fix the test or the code when it fails**
  - **NOTE**: This test encodes the expected behavior - it will validate the fix when it passes after implementation
  - **GOAL**: Surface counterexamples that demonstrate the bug exists
  - **Scoped PBT Approach**: Scope the property to concrete failing case: CloudAuthScreen sign-in with valid Google account
  - Test that after successful Google sign-in in CloudAuthScreen, authProvider state is updated with isAuthenticated: true and user: GoogleUserModel
  - Verify authenticationGuardProvider.isAuthenticated() returns true but authProvider.state.isAuthenticated is false (bug condition)
  - Run test on UNFIXED code
  - **EXPECTED OUTCOME**: Test FAILS (this is correct - it proves the bug exists)
  - Document counterexamples found: "After CloudAuthScreen._signInWithGoogle() succeeds, authProvider.state.isAuthenticated remains false while authenticationGuardProvider.isAuthenticated() returns true"
  - Mark task complete when test is written, run, and failure is documented
  - _Requirements: 2.1, 2.2, 2.3, 2.4_

- [ ] 2. Write preservation property tests (BEFORE implementing fix)
  - **Property 2: Preservation** - Non-CloudAuthScreen Sign-In Flows Unchanged
  - **IMPORTANT**: Follow observation-first methodology
  - Observe behavior on UNFIXED code for non-buggy inputs (sign-in from SettingsScreen, app restart auth check, sign-out)
  - Write property-based tests capturing observed behavior patterns:
    - SettingsScreen "Google ile Bağlan" button sign-in flow works correctly
    - Sign-out clears authProvider state properly
    - App restart triggers _checkAuthStatus() and restores auth state
    - Firebase Auth state changes listener works correctly
  - Property-based testing generates many test cases for stronger guarantees
  - Run tests on UNFIXED code
  - **EXPECTED OUTCOME**: Tests PASS (this confirms baseline behavior to preserve)
  - Mark task complete when tests are written, run, and passing on unfixed code
  - _Requirements: 3.1, 3.2, 3.3, 3.4_

- [ ] 3. Fix for Google Auth State Synchronization

  - [ ] 3.1 Implement authProvider state update in CloudAuthScreen
    - Open `lib/features/cloud/screens/cloud_auth_screen.dart`
    - Locate `_signInWithGoogle()` method
    - After successful `authenticationGuardProvider.signInWithGoogle()` call
    - Add explicit authProvider state update: `ref.read(authProvider.notifier).signIn()`
    - Ensure state is updated BEFORE navigation to home screen
    - Alternative: Call `ref.read(authProvider.notifier)._checkAuthStatus()` to refresh state
    - _Bug_Condition: isBugCondition(input) where input.eventType == 'GOOGLE_SIGN_IN_SUCCESS' AND authenticationGuard.isAuthenticated() == true AND authProvider.state.isAuthenticated == false_
    - _Expected_Behavior: authProvider state SHALL be updated to isAuthenticated: true with correct GoogleUserModel after CloudAuthScreen sign-in_
    - _Preservation: Non-CloudAuthScreen sign-in flows (SettingsScreen, app restart, sign-out) SHALL remain unchanged_
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 3.1, 3.2, 3.3, 3.4_

  - [ ] 3.2 Generate new SHA-1 fingerprint for Firebase
    - Navigate to android directory: `cd android`
    - Run signing report: `./gradlew signingReport`
    - Copy the SHA-1 fingerprint from debug variant output
    - Document the new SHA-1 fingerprint for Firebase Console update
    - _Requirements: Firebase configuration update for Google Sign-In_

  - [ ] 3.3 Update Firebase Console with new SHA-1
    - Open Firebase Console: https://console.firebase.google.com/project/superapp-9d985
    - Navigate to Project Settings → Your apps → Android app
    - Add new SHA-1 fingerprint to SHA certificate fingerprints section
    - Remove old conflicting SHA-1 if present
    - Download updated `google-services.json` file
    - _Requirements: Firebase configuration update for Google Sign-In_

  - [ ] 3.4 Replace google-services.json with updated version
    - Backup current `android/app/google-services.json`
    - Replace with newly downloaded `google-services.json` from Firebase Console
    - Verify `client_type: 3` web client ID is correct: `869609126212-p0kct7ncgfe9ugvfejk4vb2e67qtte24.apps.googleusercontent.com`
    - _Requirements: Firebase configuration update for Google Sign-In_

  - [ ] 3.5 Verify bug condition exploration test now passes
    - **Property 1: Expected Behavior** - Auth State Updated After CloudAuthScreen Sign-In
    - **IMPORTANT**: Re-run the SAME test from task 1 - do NOT write a new test
    - The test from task 1 encodes the expected behavior
    - When this test passes, it confirms the expected behavior is satisfied
    - Run bug condition exploration test from step 1
    - **EXPECTED OUTCOME**: Test PASSES (confirms bug is fixed)
    - Verify authProvider.state.isAuthenticated is true after CloudAuthScreen sign-in
    - Verify authProvider.state.user contains correct GoogleUserModel
    - _Requirements: 2.1, 2.2, 2.3, 2.4_

  - [ ] 3.6 Verify preservation tests still pass
    - **Property 2: Preservation** - Non-CloudAuthScreen Sign-In Flows Unchanged
    - **IMPORTANT**: Re-run the SAME tests from task 2 - do NOT write new tests
    - Run preservation property tests from step 2
    - **EXPECTED OUTCOME**: Tests PASS (confirms no regressions)
    - Confirm SettingsScreen sign-in flow still works
    - Confirm sign-out still clears state properly
    - Confirm app restart auth check still works
    - Confirm Firebase Auth listener still works
    - _Requirements: 3.1, 3.2, 3.3, 3.4_

- [ ] 4. Checkpoint - Ensure all tests pass
  - Run all tests (bug condition + preservation)
  - Verify CloudAuthScreen sign-in updates authProvider state
  - Verify SettingsScreen displays user profile after CloudAuthScreen sign-in
  - Verify non-CloudAuthScreen flows remain unchanged
  - Test on physical device or emulator with new SHA-1 configuration
  - Ask user if any questions arise or manual testing is needed

# Firebase SHA-1 Fingerprint Fix

## Problem
Google Sign-In fails with ApiException: 10 because the SHA-1 fingerprint in Firebase Console doesn't match your debug keystore.

## Your Debug Keystore SHA-1 Fingerprint
```
8D:4A:F0:ED:C2:A0:E4:22:3E:DD:29:B3:54:06:22:C7:14:93:95:EB
```

## Steps to Fix

1. **Go to Firebase Console:**
   - Visit: https://console.firebase.google.com/
   - Select project: `superapp-a1097`

2. **Navigate to Project Settings:**
   - Click the gear icon (⚙️) next to "Project Overview"
   - Select "Project settings"

3. **Add SHA-1 Fingerprint:**
   - Scroll down to "Your apps" section
   - Find your Android app: `com.superapp`
   - Click "Add fingerprint" button
   - Paste this SHA-1: `8D:4A:F0:ED:C2:A0:E4:22:3E:DD:29:B3:54:06:22:C7:14:93:95:EB`
   - Click "Save"

4. **Download Updated Config:**
   - After adding the fingerprint, download the new `google-services.json`
   - Replace `android/app/google-services.json` with the new file

5. **Clean and Rebuild:**
   ```bash
   flutter clean
   flutter pub get
   flutter run
   ```

## Alternative: Quick Fix
If you can't access Firebase Console right now, you can temporarily use the existing certificate hash by generating a keystore that matches the Firebase configuration, but updating Firebase is the recommended approach.
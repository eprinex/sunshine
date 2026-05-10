# Technology Stack

## Frontend (Flutter)

**Framework**: Flutter 3.9.0+ with Dart
**State Management**: Riverpod (flutter_riverpod ^3.0.3)
**Navigation**: GoRouter (go_router ^16.3.0)
**UI/Theming**: Material Design 3 with Google Fonts

### Key Dependencies

- **Authentication**: google_sign_in, firebase_auth, flutter_secure_storage
- **Cloud Services**: firebase_core, cloud_firestore, firebase_storage, googleapis
- **Local Storage**: shared_preferences, sqflite, path_provider
- **Media**: just_audio, audioplayers, camera, image_picker
- **Networking**: http, connectivity_plus
- **PDF/Export**: pdf, printing, share_plus
- **Security**: encrypt, crypto
- **UI Components**: webview_flutter, url_launcher

### Development Tools

- **Linting**: flutter_lints ^5.0.0 (follows package:flutter_lints/flutter.yaml)
- **Testing**: flutter_test, test ^1.25.8, mockito ^5.4.4
- **Build Tools**: build_runner ^2.4.13
- **Icons**: flutter_launcher_icons ^0.13.1

## Backend (Node.js)

**Runtime**: Node.js with Express.js
**Database**: SQLite3 with direct SQL queries
**Authentication**: JWT (jsonwebtoken) with bcryptjs for password hashing
**Environment**: dotenv for configuration

### Backend Dependencies

```json
{
  "express": "^4.19.2",
  "sqlite3": "^5.1.7", 
  "jsonwebtoken": "^9.0.2",
  "bcryptjs": "^2.4.3",
  "cors": "^2.8.5",
  "dotenv": "^16.4.5"
}
```

## Common Commands

### Flutter Development

```bash
# Install dependencies
flutter pub get

# Run app in development
flutter run

# Run on specific device
flutter run -d chrome  # Web
flutter run -d android # Android
flutter run -d ios     # iOS

# Build for production
flutter build apk      # Android APK
flutter build ios      # iOS
flutter build web      # Web

# Testing
flutter test
flutter analyze

# Clean build
flutter clean
flutter pub get
```

### Backend Development

```bash
# Install dependencies
cd backend && npm install

# Development server (with nodemon)
npm run dev

# Production server
npm start

# Server runs on http://localhost:8081
```

### Code Generation & Assets

```bash
# Generate launcher icons
flutter pub run flutter_launcher_icons:main

# Run code generation (if using build_runner)
flutter packages pub run build_runner build
```

## Build System

- **Flutter**: Uses standard Flutter build system with pubspec.yaml
- **Android**: Gradle build system (build.gradle.kts files)
- **iOS**: Xcode project configuration
- **Backend**: npm scripts for Node.js server management

## Environment Configuration

### Flutter (.env or config files)
- Firebase configuration via google-services.json (Android) and GoogleService-Info.plist (iOS)
- API endpoints configured in lib/core/config/api_config.dart

### Backend (.env)
```
PORT=8081
JWT_SECRET=your_secret_key_here
CORS_ORIGIN=*
```

## Testing Strategy

- **Unit Tests**: Standard Flutter test framework
- **Property-Based Testing**: test package for advanced testing scenarios
- **Mocking**: mockito for service mocking
- **Integration**: Flutter integration test support
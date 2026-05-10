# Project Structure

## Root Directory Layout

```
sunshine_life_hub/
├── lib/                    # Flutter application code
├── backend/               # Node.js backend server
├── android/               # Android-specific configuration
├── ios/                   # iOS-specific configuration
├── assets/                # Static assets (images, sounds, icons)
├── .kiro/                 # Kiro configuration and specs
├── pubspec.yaml           # Flutter dependencies and configuration
└── analysis_options.yaml  # Dart/Flutter linting rules
```

## Flutter App Structure (lib/)

### Core Architecture Pattern
The app follows a **feature-based architecture** with shared core utilities:

```
lib/
├── main.dart              # App entry point with Firebase initialization
├── core/                  # Shared utilities and configuration
│   ├── config/           # API endpoints, app flags, Google config
│   ├── preferences/      # SharedPreferences wrapper
│   ├── router/           # GoRouter configuration
│   ├── theme/            # Material Design 3 theming
│   ├── units/            # Unit definitions and conversions
│   ├── utils/            # Helper utilities
│   └── widgets/          # Reusable UI components
├── features/             # Feature modules (domain-driven)
├── models/               # Shared data models
├── screens/              # Legacy screen organization
├── services/             # Global services
└── widgets/              # Legacy widget organization
```

### Feature Module Structure
Each feature follows a consistent internal organization:

```
features/{feature_name}/
├── controllers/          # Riverpod controllers/providers
├── models/              # Feature-specific data models
├── providers/           # Riverpod providers
├── screens/             # UI screens for the feature
├── services/            # Feature-specific services
├── widgets/             # Feature-specific UI components
└── interfaces/          # Abstract interfaces/contracts
```

### Current Features
- **annotate/**: Project annotation and PDF export system
- **auth/**: Authentication with Google Sign-In and JWT
- **cloud/**: Cloud storage and synchronization
- **games/**: Built-in games (memory, puzzles, Sudoku)
- **navigation_hub/**: Main app navigation
- **radio/**: Audio streaming functionality
- **settings/**: App configuration and theming
- **splash/**: App startup screen
- **sync/**: Data backup and synchronization
- **work/**: Productivity and task management

## Backend Structure (backend/)

```
backend/
├── server.js             # Express server entry point
├── db.js                 # SQLite database configuration
├── routes/               # API route handlers
├── utils/                # Backend utilities and middleware
├── package.json          # Node.js dependencies
├── .env                  # Environment configuration
└── data.sqlite           # SQLite database file
```

## Asset Organization

```
assets/
├── icon/                 # App launcher icons
├── images/               # Static images (logos, etc.)
└── sounds/               # Audio files and sound effects
```

## Configuration Files

### Flutter Configuration
- **pubspec.yaml**: Dependencies, assets, and Flutter configuration
- **analysis_options.yaml**: Dart linting rules (extends flutter_lints)
- **devtools_options.yaml**: Flutter DevTools configuration

### Platform-Specific
- **android/**: Gradle build files, AndroidManifest.xml, google-services.json
- **ios/**: Xcode project, Info.plist, GoogleService-Info.plist

### Firebase & Cloud
- **firestore.rules**: Firestore security rules
- **FIREBASE_*.md**: Firebase setup and deployment documentation

## Naming Conventions

### Files and Directories
- **snake_case** for file names: `auth_controller.dart`
- **snake_case** for directory names: `navigation_hub/`
- **PascalCase** for class names: `AuthController`
- **camelCase** for variables and methods: `getUserData()`

### Feature Organization
- Group related functionality in feature directories
- Keep feature-specific code within feature boundaries
- Use barrel exports (index.dart) for clean imports
- Shared utilities go in `core/`

### State Management (Riverpod)
- Controllers end with `Controller`: `AuthController`
- Providers end with `Provider`: `authControllerProvider`
- Models are plain Dart classes with immutable properties

## Import Organization

```dart
// 1. Dart/Flutter imports
import 'package:flutter/material.dart';

// 2. Third-party package imports
import 'package:flutter_riverpod/flutter_riverpod.dart';

// 3. Internal app imports (relative paths)
import '../models/user_model.dart';
import '../services/auth_service.dart';
```

## Testing Structure

```
test/
├── unit/                 # Unit tests
├── widget/               # Widget tests
├── integration/          # Integration tests
└── mocks/                # Mock objects and test utilities
```

## Development Workflow

1. **Feature Development**: Create new features in `lib/features/`
2. **Shared Code**: Add reusable components to `lib/core/`
3. **State Management**: Use Riverpod providers for state
4. **Navigation**: Configure routes in `core/router/app_router.dart`
5. **Theming**: Extend Material Design 3 themes in `core/theme/`
6. **Assets**: Add new assets to `assets/` and register in `pubspec.yaml`
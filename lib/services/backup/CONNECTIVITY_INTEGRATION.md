# Connectivity Integration Guide

This document explains how the automatic backup system integrates with connectivity tracking to handle offline scenarios.

## Overview

The backup system now includes:
1. **Automatic connectivity detection** - Detects when the device is online/offline
2. **Offline queue management** - Queues backup operations when offline
3. **Automatic sync on reconnection** - Processes queued operations when coming back online

## Components

### ConnectivityService
- Monitors network connectivity using `connectivity_plus` package
- Automatically processes offline queue when device comes online
- Provides current connectivity status

### Integration Points

The following data change points now trigger automatic backup:

1. **Task Changes** (`lib/features/work/controllers/task_controller.dart`)
   - Task creation, update, deletion
   - Folder creation, deletion

2. **Project Changes** (`lib/features/annotate/annotation_storage_service.dart`)
   - Project creation, update
   - Annotation changes
   - Project deletion

3. **User Preferences** (`lib/features/settings/settings_screen.dart`)
   - Settings changes (measurement unit, theme, etc.)

## How It Works

### When Online
1. User makes a change (e.g., creates a task)
2. Data is saved locally
3. `BackupService.scheduleBackup()` is called
4. After 5-second debounce, backup is performed
5. Data is synced to Firebase

### When Offline
1. User makes a change (e.g., creates a task)
2. Data is saved locally
3. `BackupService.scheduleBackup()` is called
4. Connectivity check detects offline status
5. Operation is added to offline queue
6. User sees "Offline - Backup pending" status

### When Coming Back Online
1. ConnectivityService detects connection
2. Offline queue is automatically processed
3. All pending operations are synced
4. Queue is cleared
5. User sees "Backup complete" status

## Usage Example

### Initialize ConnectivityService (in main.dart or app initialization)

```dart
import 'package:sunshine_life_hub/services/backup/connectivity_service.dart';
import 'package:sunshine_life_hub/services/backup/offline_queue_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> initializeConnectivity() async {
  final prefs = await SharedPreferences.getInstance();
  final offlineQueue = OfflineQueueManager(prefs);
  final connectivityService = ConnectivityService(offlineQueue: offlineQueue);
  
  // Start monitoring connectivity
  await connectivityService.initialize();
}
```

### Using with Riverpod

```dart
import 'package:sunshine_life_hub/services/backup/connectivity_provider.dart';

// In your widget
class MyWidget extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connectivityStatus = ref.watch(connectivityStatusProvider);
    
    return connectivityStatus.when(
      data: (isOnline) => Text(isOnline ? 'Online' : 'Offline'),
      loading: () => CircularProgressIndicator(),
      error: (_, __) => Text('Connection error'),
    );
  }
}
```

## Testing

### Test Offline Scenario
1. Turn off WiFi/mobile data
2. Make changes (create task, update project, etc.)
3. Verify changes are saved locally
4. Turn on WiFi/mobile data
5. Verify automatic sync occurs

### Manual Queue Processing
```dart
final service = await ConnectivityService.getInstance();
await service.processOfflineQueueManually();
```

## Configuration

### Debounce Delay
Default: 5 seconds
Can be configured in `BackupService.scheduleBackup()`:

```dart
await backupService.scheduleBackup(
  type: BackupType.delta,
  debounceDelay: Duration(seconds: 10), // Custom delay
);
```

## Requirements Met

This implementation satisfies the following requirements from the spec:

- **Requirement 1.1**: Project create/update triggers automatic backup
- **Requirement 2.1**: Task create/update/delete triggers automatic backup  
- **Requirement 4.1**: Annotation create triggers automatic backup
- **Requirement 5.1**: User preferences changes trigger automatic backup
- **Requirement 6.1**: Debounce timer (5 seconds) before backup
- **Requirement 6.6**: Offline queue when user is offline
- **Requirement 17.1**: Data changes stored in local queue when offline
- **Requirement 17.2**: Queue processed automatically when online
- **Requirement 17.3**: "Offline - Backup pending" status display
- **Requirement 17.4**: "Backup starting" status when online

## Future Enhancements

1. Add UI indicators for backup status
2. Add manual sync button
3. Add conflict resolution for offline changes
4. Add retry logic for failed sync operations
5. Add analytics for sync success/failure rates

import 'dart:async';
import 'dart:collection';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/notification_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/notification_widgets.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/fcm_notification_controller.dart';

/// In-App Notification Manager
/// Uygulama içi bildirim overlay'lerini yönetir
class InAppNotificationManager {
  static final InAppNotificationManager _instance = InAppNotificationManager._internal();
  factory InAppNotificationManager() => _instance;
  InAppNotificationManager._internal();

  final List<OverlayEntry> _activeOverlays = [];
  final Queue<NotificationModel> _notificationQueue = Queue<NotificationModel>();
  Timer? _queueTimer;
  bool _isShowingNotification = false;

  /// Overlay context'i
  BuildContext? _overlayContext;

  /// Overlay context'i ayarlar
  void setOverlayContext(BuildContext context) {
    _overlayContext = context;
  }

  /// In-app notification gösterir
  void showNotification(NotificationModel notification) {
    // Queue'ya ekle
    _notificationQueue.add(notification);
    
    // Queue'yu işle
    _processQueue();
  }

  /// Notification queue'sunu işler
  void _processQueue() {
    if (_isShowingNotification || _notificationQueue.isEmpty || _overlayContext == null) {
      return;
    }

    _isShowingNotification = true;
    final notification = _notificationQueue.removeFirst();
    
    _showOverlay(notification);
  }

  /// Overlay gösterir
  void _showOverlay(NotificationModel notification) {
    final overlayContext = _overlayContext;
    if (overlayContext == null) return;

    final overlay = Overlay.of(overlayContext);
    
    late OverlayEntry overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => InAppNotificationOverlay(
        notification: notification,
        onDismiss: () {
          _removeOverlay(overlayEntry);
        },
        onTap: () {
          _handleNotificationTap(notification);
          _removeOverlay(overlayEntry);
        },
      ),
    );

    overlay.insert(overlayEntry);
    _activeOverlays.add(overlayEntry);

    // Auto dismiss after 5 seconds
    Timer(const Duration(seconds: 5), () {
      if (_activeOverlays.contains(overlayEntry)) {
        _removeOverlay(overlayEntry);
      }
    });
  }

  /// Overlay'i kaldırır
  void _removeOverlay(OverlayEntry overlayEntry) {
    if (_activeOverlays.contains(overlayEntry)) {
      overlayEntry.remove();
      _activeOverlays.remove(overlayEntry);
    }

    _isShowingNotification = false;
    
    // Queue'da başka notification varsa göster
    if (_notificationQueue.isNotEmpty) {
      _queueTimer?.cancel();
      _queueTimer = Timer(const Duration(milliseconds: 500), () {
        _processQueue();
      });
    }
  }

  /// Notification tap'ını işler
  void _handleNotificationTap(NotificationModel notification) {
    final context = _overlayContext;
    if (context == null) return;

    // Navigation logic burada implement edilecek
    switch (notification.type) {
      case NotificationType.teamInvite:
        // Navigate to team invite
        break;
      case NotificationType.messageReceived:
        // Navigate to chat
        final channelId = notification.data['channelId'] as String?;
        if (channelId != null) {
          // Navigate to specific channel
        }
        break;
      case NotificationType.callIncoming:
        // Navigate to call screen
        final callId = notification.data['callId'] as String?;
        if (callId != null) {
          // Navigate to call screen
        }
        break;
      case NotificationType.projectUpdate:
        // Navigate to project
        final projectId = notification.data['projectId'] as String?;
        if (projectId != null) {
          // Navigate to project
        }
        break;
      default:
        // Default action
        break;
    }
  }

  /// Tüm overlay'leri temizler
  void clearAllOverlays() {
    for (final overlay in _activeOverlays) {
      overlay.remove();
    }
    _activeOverlays.clear();
    _notificationQueue.clear();
    _queueTimer?.cancel();
    _isShowingNotification = false;
  }

  /// Manager'ı dispose eder
  void dispose() {
    clearAllOverlays();
    _queueTimer?.cancel();
    _overlayContext = null;
  }

  /// Debug bilgilerini getirir
  Map<String, dynamic> getDebugInfo() {
    return {
      'activeOverlays': _activeOverlays.length,
      'queuedNotifications': _notificationQueue.length,
      'isShowingNotification': _isShowingNotification,
      'hasOverlayContext': _overlayContext != null,
    };
  }
}

/// In-App Notification Provider
final inAppNotificationManagerProvider = Provider<InAppNotificationManager>((ref) {
  return InAppNotificationManager();
});

/// In-App Notification Widget
/// Bu widget ana app widget'ında kullanılır
class InAppNotificationWrapper extends ConsumerStatefulWidget {
  final Widget child;

  const InAppNotificationWrapper({
    super.key,
    required this.child,
  });

  @override
  ConsumerState<InAppNotificationWrapper> createState() => _InAppNotificationWrapperState();
}

class _InAppNotificationWrapperState extends ConsumerState<InAppNotificationWrapper> {
  StreamSubscription<NotificationModel>? _notificationSubscription;

  @override
  void initState() {
    super.initState();
    
    // Notification stream'i dinle
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final manager = ref.read(inAppNotificationManagerProvider);
      manager.setOverlayContext(context);
      
      // FCM notification service'ten gelen bildirimleri dinle
      final notificationController = ref.read(fcmNotificationControllerProvider.notifier);
      _notificationSubscription = notificationController.notificationService
          .onNotificationReceived
          .listen((notification) {
        // Sadece uygulama açıkken gelen bildirimleri göster
        if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
          manager.showNotification(notification);
        }
      });
    });
  }

  @override
  void dispose() {
    _notificationSubscription?.cancel();
    final manager = ref.read(inAppNotificationManagerProvider);
    manager.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

/// Queue implementation
class Queue<T> {
  final List<T> _items = [];

  void add(T item) {
    _items.add(item);
  }

  T removeFirst() {
    if (_items.isEmpty) {
      throw StateError('Queue is empty');
    }
    return _items.removeAt(0);
  }

  bool get isEmpty => _items.isEmpty;
  bool get isNotEmpty => _items.isNotEmpty;
  int get length => _items.length;

  void clear() {
    _items.clear();
  }
}
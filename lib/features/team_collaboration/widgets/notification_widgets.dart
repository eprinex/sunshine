import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/notification_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/fcm_notification_controller.dart';

/// Notification Badge Widget - Unread count gösterir
class NotificationBadge extends ConsumerWidget {
  final Widget child;
  final bool showZero;

  const NotificationBadge({
    super.key,
    required this.child,
    this.showZero = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationCountProvider);
    
    if (unreadCount == 0 && !showZero) {
      return child;
    }

    return Badge(
      label: Text(
        unreadCount > 99 ? '99+' : unreadCount.toString(),
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      backgroundColor: Colors.red,
      child: child,
    );
  }
}

/// Notification List Item Widget
class NotificationListItem extends ConsumerWidget {
  final NotificationModel notification;
  final VoidCallback? onTap;
  final VoidCallback? onDismiss;

  const NotificationListItem({
    super.key,
    required this.notification,
    this.onTap,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final controller = ref.read(fcmNotificationControllerProvider.notifier);

    return Dismissible(
      key: Key(notification.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: Colors.red,
        child: const Icon(
          Icons.delete,
          color: Colors.white,
        ),
      ),
      onDismissed: (_) {
        controller.deleteNotification(notification.id);
        onDismiss?.call();
      },
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        elevation: notification.isUnread ? 2 : 1,
        child: InkWell(
          onTap: () {
            if (notification.isUnread) {
              controller.markAsRead(notification.id);
            }
            onTap?.call();
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row
                Row(
                  children: [
                    // Notification type icon
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _getTypeColor(notification.type).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        _getTypeIcon(notification.type),
                        color: _getTypeColor(notification.type),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    
                    // Title and priority
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  notification.title,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: notification.isUnread 
                                        ? FontWeight.bold 
                                        : FontWeight.normal,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (notification.priority == NotificationPriority.high ||
                                  notification.priority == NotificationPriority.urgent)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _getPriorityColor(notification.priority),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    _getPriorityText(notification.priority),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatTime(notification.createdAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withOpacity(0.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    // Unread indicator
                    if (notification.isUnread)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                
                const SizedBox(height: 12),
                
                // Body text
                Text(
                  notification.body,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.8),
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                
                // Image preview
                if (notification.imageUrl != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      notification.imageUrl!,
                      height: 120,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          height: 120,
                          color: theme.colorScheme.surfaceVariant,
                          child: const Icon(Icons.broken_image),
                        );
                      },
                    ),
                  ),
                ],
                
                // Actions
                if (notification.hasActions) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: notification.actions.map((action) {
                      return OutlinedButton(
                        onPressed: () {
                          controller.executeNotificationAction(notification, action);
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: action.isDestructive 
                              ? Colors.red 
                              : theme.colorScheme.primary,
                          side: BorderSide(
                            color: action.isDestructive 
                                ? Colors.red 
                                : theme.colorScheme.primary,
                          ),
                        ),
                        child: Text(action.title),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _getTypeIcon(NotificationType type) {
    switch (type) {
      case NotificationType.teamInvite:
        return Icons.group_add;
      case NotificationType.projectUpdate:
        return Icons.update;
      case NotificationType.messageReceived:
        return Icons.message;
      case NotificationType.callIncoming:
        return Icons.call;
      case NotificationType.callMissed:
        return Icons.call_missed;
      case NotificationType.drawingUpdate:
        return Icons.draw;
      case NotificationType.canvasFrozen:
        return Icons.lock;
      case NotificationType.canvasUnfrozen:
        return Icons.lock_open;
      case NotificationType.fileShared:
        return Icons.share;
      case NotificationType.taskAssigned:
        return Icons.assignment;
      case NotificationType.milestoneCompleted:
        return Icons.flag;
      case NotificationType.milestoneReached:
        return Icons.emoji_events;
      case NotificationType.userJoined:
        return Icons.person_add;
      case NotificationType.userLeft:
        return Icons.person_remove;
      case NotificationType.systemAlert:
        return Icons.warning;
    }
  }

  Color _getTypeColor(NotificationType type) {
    switch (type) {
      case NotificationType.teamInvite:
        return Colors.blue;
      case NotificationType.projectUpdate:
        return Colors.green;
      case NotificationType.messageReceived:
        return Colors.purple;
      case NotificationType.callIncoming:
        return Colors.orange;
      case NotificationType.callMissed:
        return Colors.red;
      case NotificationType.drawingUpdate:
        return Colors.teal;
      case NotificationType.canvasFrozen:
        return Colors.grey;
      case NotificationType.canvasUnfrozen:
        return Colors.lightGreen;
      case NotificationType.fileShared:
        return Colors.indigo;
      case NotificationType.taskAssigned:
        return Colors.amber;
      case NotificationType.milestoneCompleted:
        return Colors.deepPurple;
      case NotificationType.milestoneReached:
        return Colors.deepOrange;
      case NotificationType.userJoined:
        return Colors.cyan;
      case NotificationType.userLeft:
        return Colors.blueGrey;
      case NotificationType.systemAlert:
        return Colors.red;
    }
  }

  Color _getPriorityColor(NotificationPriority priority) {
    switch (priority) {
      case NotificationPriority.urgent:
        return Colors.red;
      case NotificationPriority.high:
        return Colors.orange;
      case NotificationPriority.normal:
        return Colors.blue;
      case NotificationPriority.low:
        return Colors.grey;
    }
  }

  String _getPriorityText(NotificationPriority priority) {
    switch (priority) {
      case NotificationPriority.urgent:
        return 'ACİL';
      case NotificationPriority.high:
        return 'YÜKSEK';
      case NotificationPriority.normal:
        return 'NORMAL';
      case NotificationPriority.low:
        return 'DÜŞÜK';
    }
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Şimdi';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} dk önce';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} sa önce';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} gün önce';
    } else {
      return DateFormat('dd/MM/yyyy').format(dateTime);
    }
  }
}

/// In-App Notification Overlay Widget
class InAppNotificationOverlay extends ConsumerStatefulWidget {
  final NotificationModel notification;
  final VoidCallback? onDismiss;
  final VoidCallback? onTap;

  const InAppNotificationOverlay({
    super.key,
    required this.notification,
    this.onDismiss,
    this.onTap,
  });

  @override
  ConsumerState<InAppNotificationOverlay> createState() => _InAppNotificationOverlayState();
}

class _InAppNotificationOverlayState extends ConsumerState<InAppNotificationOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutBack,
    ));

    _fadeAnimation = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    ));

    _animationController.forward();

    // Auto dismiss after 5 seconds
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted) {
        _dismiss();
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _dismiss() {
    _animationController.reverse().then((_) {
      widget.onDismiss?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Positioned(
      top: MediaQuery.of(context).padding.top + 8,
      left: 16,
      right: 16,
      child: SlideTransition(
        position: _slideAnimation,
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: GestureDetector(
            onTap: () {
              widget.onTap?.call();
              _dismiss();
            },
            onPanUpdate: (details) {
              if (details.delta.dy < -5) {
                _dismiss();
              }
            },
            child: Card(
              elevation: 8,
              shadowColor: Colors.black.withOpacity(0.3),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: LinearGradient(
                    colors: [
                      theme.colorScheme.surface,
                      theme.colorScheme.surface.withOpacity(0.95),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    // Icon
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _getTypeColor(widget.notification.type).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        _getTypeIcon(widget.notification.type),
                        color: _getTypeColor(widget.notification.type),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    
                    // Content
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.notification.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.notification.body,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface.withOpacity(0.8),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    
                    // Close button
                    IconButton(
                      onPressed: _dismiss,
                      icon: const Icon(Icons.close),
                      iconSize: 20,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  IconData _getTypeIcon(NotificationType type) {
    switch (type) {
      case NotificationType.teamInvite:
        return Icons.group_add;
      case NotificationType.projectUpdate:
        return Icons.update;
      case NotificationType.messageReceived:
        return Icons.message;
      case NotificationType.callIncoming:
        return Icons.call;
      case NotificationType.callMissed:
        return Icons.call_missed;
      case NotificationType.drawingUpdate:
        return Icons.draw;
      case NotificationType.canvasFrozen:
        return Icons.lock;
      case NotificationType.canvasUnfrozen:
        return Icons.lock_open;
      case NotificationType.fileShared:
        return Icons.share;
      case NotificationType.taskAssigned:
        return Icons.assignment;
      case NotificationType.milestoneCompleted:
        return Icons.flag;
      case NotificationType.milestoneReached:
        return Icons.emoji_events;
      case NotificationType.userJoined:
        return Icons.person_add;
      case NotificationType.userLeft:
        return Icons.person_remove;
      case NotificationType.systemAlert:
        return Icons.warning;
    }
  }

  Color _getTypeColor(NotificationType type) {
    switch (type) {
      case NotificationType.teamInvite:
        return Colors.blue;
      case NotificationType.projectUpdate:
        return Colors.green;
      case NotificationType.messageReceived:
        return Colors.purple;
      case NotificationType.callIncoming:
        return Colors.orange;
      case NotificationType.callMissed:
        return Colors.red;
      case NotificationType.drawingUpdate:
        return Colors.teal;
      case NotificationType.canvasFrozen:
        return Colors.grey;
      case NotificationType.canvasUnfrozen:
        return Colors.lightGreen;
      case NotificationType.fileShared:
        return Colors.indigo;
      case NotificationType.taskAssigned:
        return Colors.amber;
      case NotificationType.milestoneCompleted:
        return Colors.deepPurple;
      case NotificationType.milestoneReached:
        return Colors.deepOrange;
      case NotificationType.userJoined:
        return Colors.cyan;
      case NotificationType.userLeft:
        return Colors.blueGrey;
      case NotificationType.systemAlert:
        return Colors.red;
    }
  }
}

/// Notification Filter Chips Widget
class NotificationFilterChips extends ConsumerWidget {
  final List<NotificationType> selectedTypes;
  final List<NotificationPriority> selectedPriorities;
  final ValueChanged<List<NotificationType>>? onTypesChanged;
  final ValueChanged<List<NotificationPriority>>? onPrioritiesChanged;

  const NotificationFilterChips({
    super.key,
    this.selectedTypes = const [],
    this.selectedPriorities = const [],
    this.onTypesChanged,
    this.onPrioritiesChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Type filters
        const Text(
          'Bildirim Türleri',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: NotificationType.values.map((type) {
            final isSelected = selectedTypes.contains(type);
            return FilterChip(
              label: Text(_getTypeLabel(type)),
              selected: isSelected,
              onSelected: (selected) {
                final newTypes = List<NotificationType>.from(selectedTypes);
                if (selected) {
                  newTypes.add(type);
                } else {
                  newTypes.remove(type);
                }
                onTypesChanged?.call(newTypes);
              },
            );
          }).toList(),
        ),
        
        const SizedBox(height: 16),
        
        // Priority filters
        const Text(
          'Öncelik Seviyeleri',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: NotificationPriority.values.map((priority) {
            final isSelected = selectedPriorities.contains(priority);
            return FilterChip(
              label: Text(_getPriorityLabel(priority)),
              selected: isSelected,
              onSelected: (selected) {
                final newPriorities = List<NotificationPriority>.from(selectedPriorities);
                if (selected) {
                  newPriorities.add(priority);
                } else {
                  newPriorities.remove(priority);
                }
                onPrioritiesChanged?.call(newPriorities);
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  String _getTypeLabel(NotificationType type) {
    switch (type) {
      case NotificationType.teamInvite:
        return 'Takım Daveti';
      case NotificationType.projectUpdate:
        return 'Proje Güncellemesi';
      case NotificationType.messageReceived:
        return 'Mesaj';
      case NotificationType.callIncoming:
        return 'Gelen Arama';
      case NotificationType.callMissed:
        return 'Kaçırılan Arama';
      case NotificationType.drawingUpdate:
        return 'Çizim Güncellemesi';
      case NotificationType.canvasFrozen:
        return 'Canvas Donduruldu';
      case NotificationType.canvasUnfrozen:
        return 'Canvas Açıldı';
      case NotificationType.fileShared:
        return 'Dosya Paylaşımı';
      case NotificationType.taskAssigned:
        return 'Görev Atandı';
      case NotificationType.milestoneCompleted:
        return 'Kilometre Taşı';
      case NotificationType.milestoneReached:
        return 'Hedefe Ulaşıldı';
      case NotificationType.userJoined:
        return 'Kullanıcı Katıldı';
      case NotificationType.userLeft:
        return 'Kullanıcı Ayrıldı';
      case NotificationType.systemAlert:
        return 'Sistem Uyarısı';
    }
  }

  String _getPriorityLabel(NotificationPriority priority) {
    switch (priority) {
      case NotificationPriority.urgent:
        return 'Acil';
      case NotificationPriority.high:
        return 'Yüksek';
      case NotificationPriority.normal:
        return 'Normal';
      case NotificationPriority.low:
        return 'Düşük';
    }
  }
}

/// Empty Notifications Widget
class EmptyNotificationsWidget extends StatelessWidget {
  const EmptyNotificationsWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.notifications_none,
            size: 64,
            color: theme.colorScheme.onSurface.withOpacity(0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'Henüz bildirim yok',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Takım işbirliği bildirimleri burada görünecek',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withOpacity(0.5),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
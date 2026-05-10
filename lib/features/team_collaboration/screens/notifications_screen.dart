import 'package:flutter/material.dart' hide TimeOfDay;
import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/fcm_notification_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/notification_model.dart' as notif_model;
import 'package:sunshine_life_hub/features/team_collaboration/widgets/notification_widgets.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  List<notif_model.NotificationType> _selectedTypes = [];
  List<notif_model.NotificationPriority> _selectedPriorities = [];
  bool _showFilters = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notificationState = ref.watch(fcmNotificationControllerProvider);
    final controller = ref.read(fcmNotificationControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bildirimler'),
        elevation: 0,
        actions: [
          // Filter toggle
          IconButton(
            onPressed: () {
              setState(() {
                _showFilters = !_showFilters;
              });
            },
            icon: Icon(
              _showFilters ? Icons.filter_list_off : Icons.filter_list,
            ),
          ),
          
          // Mark all as read
          if (notificationState.unreadCount > 0)
            IconButton(
              onPressed: () {
                controller.markAllAsRead();
              },
              icon: const Icon(Icons.done_all),
              tooltip: 'Tümünü okundu işaretle',
            ),
          
          // Refresh
          IconButton(
            onPressed: () {
              controller.refreshNotifications();
            },
            icon: const Icon(Icons.refresh),
            tooltip: 'Yenile',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(
              text: 'Tümü',
              icon: Badge(
                label: Text(notificationState.notifications.length.toString()),
                child: const Icon(Icons.notifications),
              ),
            ),
            Tab(
              text: 'Okunmamış',
              icon: Badge(
                label: Text(notificationState.unreadCount.toString()),
                child: const Icon(Icons.notifications_active),
              ),
            ),
            const Tab(
              text: 'Ayarlar',
              icon: Icon(Icons.settings),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Filters
          if (_showFilters) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceVariant.withOpacity(0.3),
                border: Border(
                  bottom: BorderSide(
                    color: theme.colorScheme.outline.withOpacity(0.2),
                  ),
                ),
              ),
              child: NotificationFilterChips(
                selectedTypes: _selectedTypes,
                selectedPriorities: _selectedPriorities,
                onTypesChanged: (types) {
                  setState(() {
                    _selectedTypes = types;
                  });
                },
                onPrioritiesChanged: (priorities) {
                  setState(() {
                    _selectedPriorities = priorities;
                  });
                },
              ),
            ),
          ],
          
          // Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // All notifications
                _buildNotificationsList(
                  _getFilteredNotifications(notificationState.notifications),
                  controller,
                  notificationState,
                ),
                
                // Unread notifications
                _buildNotificationsList(
                  _getFilteredNotifications(notificationState.unreadNotifications),
                  controller,
                  notificationState,
                ),
                
                // Settings
                _buildSettingsTab(notificationState.settings, controller),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationsList(
    List<notif_model.NotificationModel> notifications,
    FCMNotificationController controller,
    FCMNotificationState notificationState,
  ) {
    if (notificationState.isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (notificationState.error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Hata oluştu',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              notificationState.error!,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                controller.clearError();
                controller.refreshNotifications();
              },
              child: const Text('Tekrar Dene'),
            ),
          ],
        ),
      );
    }

    if (notifications.isEmpty) {
      return const EmptyNotificationsWidget();
    }

    return RefreshIndicator(
      onRefresh: () async {
        await controller.refreshNotifications();
      },
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: notifications.length,
        itemBuilder: (context, index) {
          final notification = notifications[index];
          return NotificationListItem(
            notification: notification,
            onTap: () {
              _handleNotificationTap(notification);
            },
            onDismiss: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${notification.title} silindi'),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildSettingsTab(
    notif_model.NotificationSettings? settings,
    FCMNotificationController controller,
  ) {
    if (settings == null) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    final startText = settings.quietHoursStart != null 
        ? '${settings.quietHoursStart!.hour.toString().padLeft(2,'0')}:${settings.quietHoursStart!.minute.toString().padLeft(2,'0')}'
        : 'Ayarlanmadı';
    final endText = settings.quietHoursEnd != null 
        ? '${settings.quietHoursEnd!.hour.toString().padLeft(2,'0')}:${settings.quietHoursEnd!.minute.toString().padLeft(2,'0')}'
        : 'Ayarlanmadı';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // General settings
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Genel Ayarlar',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                
                SwitchListTile(
                  title: const Text('Push Bildirimleri'),
                  subtitle: const Text('Uygulama kapalıyken bildirim al'),
                  value: settings.enablePushNotifications,
                  onChanged: (value) {
                    final updatedSettings = settings.copyWith(
                      enablePushNotifications: value,
                      updatedAt: DateTime.now(),
                    );
                    controller.updateSettings(updatedSettings);
                  },
                ),
                
                SwitchListTile(
                  title: const Text('Uygulama İçi Bildirimler'),
                  subtitle: const Text('Uygulama açıkken bildirim göster'),
                  value: settings.enableInAppNotifications,
                  onChanged: (value) {
                    final updatedSettings = settings.copyWith(
                      enableInAppNotifications: value,
                      updatedAt: DateTime.now(),
                    );
                    controller.updateSettings(updatedSettings);
                  },
                ),
                
                SwitchListTile(
                  title: const Text('Ses Bildirimleri'),
                  subtitle: const Text('Bildirim sesi çal'),
                  value: settings.enableSoundNotifications,
                  onChanged: (value) {
                    final updatedSettings = settings.copyWith(
                      enableSoundNotifications: value,
                      updatedAt: DateTime.now(),
                    );
                    controller.updateSettings(updatedSettings);
                  },
                ),
                
                SwitchListTile(
                  title: const Text('Titreşim'),
                  subtitle: const Text('Bildirimde titreşim'),
                  value: settings.enableVibrationNotifications,
                  onChanged: (value) {
                    final updatedSettings = settings.copyWith(
                      enableVibrationNotifications: value,
                      updatedAt: DateTime.now(),
                    );
                    controller.updateSettings(updatedSettings);
                  },
                ),
              ],
            ),
          ),
        ),
        
        const SizedBox(height: 16),
        
        // Quiet hours
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sessiz Saatler',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Bu saatler arasında acil olmayan bildirimler gösterilmez',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 16),
                
                Row(
                  children: [
                    Expanded(
                      child: ListTile(
                        title: const Text('Başlangıç'),
                        subtitle: Text(startText),
                        trailing: const Icon(Icons.access_time),
                        onTap: () => _selectTime(
                          context,
                          settings.quietHoursStart,
                          (modelTime) {
                            final updatedSettings = settings.copyWith(
                              quietHoursStart: modelTime,
                              updatedAt: DateTime.now(),
                            );
                            controller.updateSettings(updatedSettings);
                          },
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListTile(
                        title: const Text('Bitiş'),
                        subtitle: Text(endText),
                        trailing: const Icon(Icons.access_time),
                        onTap: () => _selectTime(
                          context,
                          settings.quietHoursEnd,
                          (modelTime) {
                            final updatedSettings = settings.copyWith(
                              quietHoursEnd: modelTime,
                              updatedAt: DateTime.now(),
                            );
                            controller.updateSettings(updatedSettings);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        
        const SizedBox(height: 16),
        
        // Notification types
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bildirim Türleri',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                
                ...notif_model.NotificationType.values.map((type) {
                  return SwitchListTile(
                    title: Text(_getTypeLabel(type)),
                    value: settings.isTypeEnabled(type),
                    onChanged: (value) {
                      controller.toggleNotificationType(type, value);
                    },
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<notif_model.NotificationModel> _getFilteredNotifications(
      List<notif_model.NotificationModel> notifications) {
    var filtered = notifications;

    if (_selectedTypes.isNotEmpty) {
      filtered = filtered.where((n) => _selectedTypes.contains(n.type)).toList();
    }

    if (_selectedPriorities.isNotEmpty) {
      filtered = filtered.where((n) => _selectedPriorities.contains(n.priority)).toList();
    }

    return filtered;
  }

  void _handleNotificationTap(notif_model.NotificationModel notification) {
    switch (notification.type) {
      case notif_model.NotificationType.teamInvite:
        break;
      case notif_model.NotificationType.messageReceived:
        break;
      case notif_model.NotificationType.callIncoming:
        break;
      case notif_model.NotificationType.projectUpdate:
        break;
      default:
        break;
    }
  }

  /// Saati seçer — Material TimeOfDay kullanır, modelin TimeOfDay'ine çevirir
  Future<void> _selectTime(
    BuildContext context,
    notif_model.TimeOfDay? currentTime,
    ValueChanged<notif_model.TimeOfDay> onTimeSelected,
  ) async {
    // Material TimeOfDay ile picker göster
    final initial = currentTime != null
        ? TimeOfDay(hour: currentTime.hour, minute: currentTime.minute)
        : TimeOfDay.now();

    final pickedMaterial = await showTimePicker(
      context: context,
      initialTime: initial,
    );

    if (pickedMaterial != null) {
      onTimeSelected(notif_model.TimeOfDay(
        hour: pickedMaterial.hour,
        minute: pickedMaterial.minute,
      ));
    }
  }

  String _getTypeLabel(notif_model.NotificationType type) {
    switch (type) {
      case notif_model.NotificationType.teamInvite:
        return 'Takım Daveti';
      case notif_model.NotificationType.projectUpdate:
        return 'Proje Güncellemesi';
      case notif_model.NotificationType.messageReceived:
        return 'Mesaj';
      case notif_model.NotificationType.callIncoming:
        return 'Gelen Arama';
      case notif_model.NotificationType.callMissed:
        return 'Kaçırılan Arama';
      case notif_model.NotificationType.drawingUpdate:
        return 'Çizim Güncellemesi';
      case notif_model.NotificationType.canvasFrozen:
        return 'Canvas Donduruldu';
      case notif_model.NotificationType.canvasUnfrozen:
        return 'Canvas Açıldı';
      case notif_model.NotificationType.fileShared:
        return 'Dosya Paylaşımı';
      case notif_model.NotificationType.taskAssigned:
        return 'Görev Atandı';
      case notif_model.NotificationType.milestoneCompleted:
        return 'Kilometre Taşı';
      case notif_model.NotificationType.milestoneReached:
        return 'Hedefe Ulaşıldı';
      case notif_model.NotificationType.systemAlert:
        return 'Sistem Uyarısı';
      case notif_model.NotificationType.userJoined:
        return 'Kullanıcı Katıldı';
      case notif_model.NotificationType.userLeft:
        return 'Kullanıcı Ayrıldı';
    }
  }
}
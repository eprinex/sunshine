import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/user_activity_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/active_user.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/user_activity_widgets.dart';

class ActiveUsersWidget extends ConsumerWidget {
  final String projectId;
  final bool showDetails;
  final int maxUsersToShow;
  final bool showFileActivity;
  final bool showLayerActivity;

  const ActiveUsersWidget({
    super.key,
    required this.projectId,
    this.showDetails = true,
    this.maxUsersToShow = 5,
    this.showFileActivity = false,
    this.showLayerActivity = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activityState = ref.watch(userActivityControllerProvider);
    final theme = Theme.of(context);
    
    final activeUsers = activityState.projectActiveUsers;
    final onlineUsers = activityState.onlineProjectUsers;

    // Auto-join project if not already joined
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (activityState.currentProjectId != projectId) {
        ref.read(userActivityControllerProvider.notifier).joinProject(projectId);
      }
    });

    if (activeUsers.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: Colors.grey.withOpacity(0.2),
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.people_outline,
              color: Colors.grey[400],
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              'Henüz aktif kullanıcı yok',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.grey.withOpacity(0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with live indicator
          Row(
            children: [
              LiveUserActivityIndicator(
                projectId: projectId,
                showDetails: true,
              ),
              const SizedBox(width: 8),
              Text(
                'Aktif Kullanıcılar',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${onlineUsers.length}',
                  style: TextStyle(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 12),
          
          // User avatars
          if (activeUsers.isNotEmpty) ...[
            SizedBox(
              height: 40,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: activeUsers.take(maxUsersToShow).length + 
                          (activeUsers.length > maxUsersToShow ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index == maxUsersToShow && activeUsers.length > maxUsersToShow) {
                    // More users indicator
                    return Container(
                      margin: const EdgeInsets.only(left: 8),
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.grey[300],
                        child: Text(
                          '+${activeUsers.length - maxUsersToShow}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.black54,
                          ),
                        ),
                      ),
                    );
                  }
                  
                  final user = activeUsers[index];
                  return Container(
                    margin: EdgeInsets.only(left: index > 0 ? 8 : 0),
                    child: Tooltip(
                      message: '${user.displayName}\n${user.activityDescription}',
                      child: Stack(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundImage: user.photoUrl != null 
                                ? NetworkImage(user.photoUrl!)
                                : null,
                            child: user.photoUrl == null 
                                ? Text(
                                    user.displayName.substring(0, 1).toUpperCase(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  )
                                : null,
                          ),
                          
                          // Status indicator
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: _getStatusColor(user.status),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: theme.colorScheme.surface,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          
          // Details
          if (showDetails && onlineUsers.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...onlineUsers.take(3).map((user) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: _getStatusColor(user.status),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.displayName,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (user.currentFile != null)
                          Text(
                            user.currentFile!,
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.blue[600],
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  Text(
                    user.lastSeenDescription,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            )).toList(),
            
            if (onlineUsers.length > 3) ...[
              const SizedBox(height: 4),
              Text(
                've ${onlineUsers.length - 3} kişi daha...',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey[500],
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ],
          
          // File activity summary
          if (showFileActivity) ...[
            const SizedBox(height: 16),
            const FileActivitySummary(maxUsersToShow: 2),
          ],
          
          // Layer activity summary
          if (showLayerActivity) ...[
            const SizedBox(height: 16),
            const LayerActivitySummary(maxUsersToShow: 2),
          ],
        ],
      ),
    );
  }

  Color _getStatusColor(UserPresenceStatus status) {
    switch (status) {
      case UserPresenceStatus.online:
        return Colors.green;
      case UserPresenceStatus.away:
        return Colors.orange;
      case UserPresenceStatus.busy:
        return Colors.red;
      case UserPresenceStatus.offline:
        return Colors.grey;
    }
  }
}
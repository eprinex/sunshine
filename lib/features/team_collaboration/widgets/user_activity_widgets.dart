import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/user_activity_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/active_user.dart';

// ─── LIVE USER ACTIVITY INDICATOR ──────────────────────────────────────────

/// Gerçek zamanlı kullanıcı aktivitesi göstergesi
class LiveUserActivityIndicator extends ConsumerWidget {
  final String? projectId;
  final String? drawingId;
  final bool showDetails;
  final VoidCallback? onTap;

  const LiveUserActivityIndicator({
    super.key,
    this.projectId,
    this.drawingId,
    this.showDetails = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activityState = ref.watch(userActivityControllerProvider);
    final theme = Theme.of(context);

    final activeUsers = drawingId != null 
        ? activityState.onlineDrawingUsers
        : activityState.onlineProjectUsers;

    if (activeUsers.isEmpty) {
      return const SizedBox.shrink();
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: theme.colorScheme.primary.withOpacity(0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Animated pulse indicator
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: Colors.green,
                shape: BoxShape.circle,
              ),
              child: AnimatedContainer(
                duration: const Duration(seconds: 1),
                curve: Curves.easeInOut,
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            
            const SizedBox(width: 6),
            
            // User count
            Text(
              '${activeUsers.length}',
              style: TextStyle(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
            
            if (showDetails) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.people,
                size: 14,
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── USER ACTIVITY LIST ────────────────────────────────────────────────────

/// Kullanıcı aktivite listesi
class UserActivityList extends ConsumerWidget {
  final String? projectId;
  final String? drawingId;
  final bool showCursors;
  final bool showFileActivity;
  final bool showLayerActivity;

  const UserActivityList({
    super.key,
    this.projectId,
    this.drawingId,
    this.showCursors = false,
    this.showFileActivity = true,
    this.showLayerActivity = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activityState = ref.watch(userActivityControllerProvider);
    final theme = Theme.of(context);

    final activeUsers = drawingId != null 
        ? activityState.drawingActiveUsers
        : activityState.projectActiveUsers;

    if (activeUsers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.people_outline,
              size: 48,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 8),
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

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: activeUsers.length,
      itemBuilder: (context, index) {
        final user = activeUsers[index];
        return UserActivityTile(
          user: user,
          showCursor: showCursors,
          showFileActivity: showFileActivity,
          showLayerActivity: showLayerActivity,
        );
      },
    );
  }
}

// ─── USER ACTIVITY TILE ────────────────────────────────────────────────────

/// Tek kullanıcı aktivite tile'ı
class UserActivityTile extends StatelessWidget {
  final ActiveUser user;
  final bool showCursor;
  final bool showFileActivity;
  final bool showLayerActivity;
  final VoidCallback? onTap;

  const UserActivityTile({
    super.key,
    required this.user,
    this.showCursor = false,
    this.showFileActivity = true,
    this.showLayerActivity = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListTile(
      onTap: onTap,
      leading: Stack(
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
      
      title: Text(
        user.displayName,
        style: const TextStyle(
          fontWeight: FontWeight.w500,
        ),
      ),
      
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Status and last seen
          Text(
            user.lastSeenDescription,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
            ),
          ),
          
          // File activity
          if (showFileActivity && user.currentFile != null) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(
                  Icons.description,
                  size: 12,
                  color: Colors.blue[600],
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    user.currentFile!,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blue[600],
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          
          // Layer activity
          if (showLayerActivity && user.currentLayer != null) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(
                  Icons.layers,
                  size: 12,
                  color: Colors.purple[600],
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    user.currentLayer!,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.purple[600],
                      fontWeight: FontWeight.w500,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
          
          // Cursor position
          if (showCursor && user.cursorPosition != null) ...[
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(
                  Icons.mouse,
                  size: 12,
                  color: Colors.orange[600],
                ),
                const SizedBox(width: 4),
                Text(
                  'x: ${user.cursorPosition!['x']?.toStringAsFixed(0) ?? '?'}, '
                  'y: ${user.cursorPosition!['y']?.toStringAsFixed(0) ?? '?'}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.orange[600],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      
      trailing: user.isActive 
          ? Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: Colors.green,
                shape: BoxShape.circle,
              ),
            )
          : null,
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

// ─── FILE ACTIVITY SUMMARY ─────────────────────────────────────────────────

/// Dosya aktivite özeti
class FileActivitySummary extends ConsumerWidget {
  final bool showUserAvatars;
  final int maxUsersToShow;

  const FileActivitySummary({
    super.key,
    this.showUserAvatars = true,
    this.maxUsersToShow = 3,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersByFile = ref.watch(usersByFileProvider);
    final theme = Theme.of(context);

    if (usersByFile.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dosya Aktivitesi',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
        
        const SizedBox(height: 12),
        
        ...usersByFile.entries.map((entry) {
          final fileName = entry.key;
          final users = entry.value;
          
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceVariant.withOpacity(0.3),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: theme.colorScheme.outline.withOpacity(0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.description,
                    size: 16,
                    color: Colors.blue[600],
                  ),
                  
                  const SizedBox(width: 8),
                  
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fileName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        
                        Text(
                          '${users.length} kullanıcı çalışıyor',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  if (showUserAvatars) ...[
                    const SizedBox(width: 8),
                    
                    // User avatars
                    SizedBox(
                      width: maxUsersToShow * 24.0,
                      height: 24,
                      child: Stack(
                        children: [
                          ...users.take(maxUsersToShow).toList().asMap().entries.map((userEntry) {
                            final index = userEntry.key;
                            final user = userEntry.value;
                            
                            return Positioned(
                              left: index * 16.0,
                              child: CircleAvatar(
                                radius: 12,
                                backgroundImage: user.photoUrl != null 
                                    ? NetworkImage(user.photoUrl!)
                                    : null,
                                child: user.photoUrl == null 
                                    ? Text(
                                        user.displayName.substring(0, 1).toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      )
                                    : null,
                              ),
                            );
                          }),
                          
                          // More users indicator
                          if (users.length > maxUsersToShow)
                            Positioned(
                              left: maxUsersToShow * 16.0,
                              child: CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.grey[300],
                                child: Text(
                                  '+${users.length - maxUsersToShow}',
                                  style: const TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black54,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
      ],
    );
  }
}

// ─── LAYER ACTIVITY SUMMARY ────────────────────────────────────────────────

/// Katman aktivite özeti
class LayerActivitySummary extends ConsumerWidget {
  final bool showUserAvatars;
  final int maxUsersToShow;

  const LayerActivitySummary({
    super.key,
    this.showUserAvatars = true,
    this.maxUsersToShow = 3,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersByLayer = ref.watch(usersByLayerProvider);
    final theme = Theme.of(context);

    if (usersByLayer.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Katman Aktivitesi',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
          ),
        ),
        
        const SizedBox(height: 12),
        
        ...usersByLayer.entries.map((entry) {
          final layerId = entry.key;
          final users = entry.value;
          
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceVariant.withOpacity(0.3),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: theme.colorScheme.outline.withOpacity(0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.layers,
                    size: 16,
                    color: Colors.purple[600],
                  ),
                  
                  const SizedBox(width: 8),
                  
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          layerId,
                          style: const TextStyle(
                            fontWeight: FontWeight.w500,
                            fontSize: 14,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        
                        Text(
                          '${users.length} kullanıcı çalışıyor',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  if (showUserAvatars) ...[
                    const SizedBox(width: 8),
                    
                    // User avatars (same as FileActivitySummary)
                    SizedBox(
                      width: maxUsersToShow * 24.0,
                      height: 24,
                      child: Stack(
                        children: [
                          ...users.take(maxUsersToShow).toList().asMap().entries.map((userEntry) {
                            final index = userEntry.key;
                            final user = userEntry.value;
                            
                            return Positioned(
                              left: index * 16.0,
                              child: CircleAvatar(
                                radius: 12,
                                backgroundImage: user.photoUrl != null 
                                    ? NetworkImage(user.photoUrl!)
                                    : null,
                                child: user.photoUrl == null 
                                    ? Text(
                                        user.displayName.substring(0, 1).toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      )
                                    : null,
                              ),
                            );
                          }),
                          
                          if (users.length > maxUsersToShow)
                            Positioned(
                              left: maxUsersToShow * 16.0,
                              child: CircleAvatar(
                                radius: 12,
                                backgroundColor: Colors.grey[300],
                                child: Text(
                                  '+${users.length - maxUsersToShow}',
                                  style: const TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black54,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        }).toList(),
      ],
    );
  }
}

// ─── CURSOR OVERLAY WIDGET ─────────────────────────────────────────────────

/// Çizim canvas'ında diğer kullanıcıların cursor'larını gösteren overlay
class UserCursorsOverlay extends ConsumerWidget {
  final String drawingId;
  final Widget child;

  const UserCursorsOverlay({
    super.key,
    required this.drawingId,
    required this.child,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userCursors = ref.watch(userCursorsProvider);
    final cursorsForDrawing = userCursors[drawingId] ?? {};

    return Stack(
      children: [
        child,
        
        // Cursor overlays
        ...cursorsForDrawing.entries.map((entry) {
          final userId = entry.key;
          final cursorData = entry.value;
          final position = cursorData['position'] as Map<String, dynamic>?;
          
          if (position == null) return const SizedBox.shrink();
          
          final x = (position['x'] as num?)?.toDouble() ?? 0.0;
          final y = (position['y'] as num?)?.toDouble() ?? 0.0;
          final displayName = cursorData['displayName'] as String? ?? 'Bilinmeyen';
          
          return Positioned(
            left: x,
            top: y,
            child: UserCursorWidget(
              userId: userId,
              displayName: displayName,
            ),
          );
        }).toList(),
      ],
    );
  }
}

// ─── USER CURSOR WIDGET ────────────────────────────────────────────────────

/// Tek kullanıcı cursor widget'ı
class UserCursorWidget extends StatelessWidget {
  final String userId;
  final String displayName;

  const UserCursorWidget({
    super.key,
    required this.userId,
    required this.displayName,
  });

  @override
  Widget build(BuildContext context) {
    final color = _getUserColor(userId);
    
    return Container(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cursor pointer
          CustomPaint(
            size: const Size(16, 20),
            painter: CursorPainter(color: color),
          ),
          
          // User name label
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              displayName,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getUserColor(String userId) {
    // Generate consistent color for user based on userId
    final hash = userId.hashCode;
    final colors = [
      Colors.red,
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
      Colors.indigo,
    ];
    
    return colors[hash.abs() % colors.length];
  }
}

// ─── CURSOR PAINTER ────────────────────────────────────────────────────────

/// Cursor şeklini çizen custom painter
class CursorPainter extends CustomPainter {
  final Color color;

  CursorPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path();
    
    // Cursor arrow shape
    path.moveTo(0, 0);
    path.lineTo(0, size.height * 0.8);
    path.lineTo(size.width * 0.3, size.height * 0.6);
    path.lineTo(size.width * 0.5, size.height);
    path.lineTo(size.width * 0.7, size.height * 0.7);
    path.lineTo(size.width, size.height * 0.4);
    path.close();

    canvas.drawPath(path, paint);
    
    // White border
    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is CursorPainter && oldDelegate.color != color;
  }
}
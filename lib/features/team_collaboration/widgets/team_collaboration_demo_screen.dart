import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/workspace/project_dashboard.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/webrtc/video_call_screen.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/chat/chat_input_area.dart';

class TeamCollaborationDemoScreen extends ConsumerStatefulWidget {
  final String teamId;
  final String channelId;

  const TeamCollaborationDemoScreen({
    super.key,
    required this.teamId,
    required this.channelId,
  });

  @override
  ConsumerState<TeamCollaborationDemoScreen> createState() => _TeamCollaborationDemoScreenState();
}

class _TeamCollaborationDemoScreenState extends ConsumerState<TeamCollaborationDemoScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final screens = [
      // 1. Workspace / Project Dashboard
      ProjectDashboard(teamId: widget.teamId),
      
      // 2. Chat Interface Demo
      Scaffold(
        appBar: AppBar(title: const Text('İletişim & Dosya Paylaşımı')),
        body: Column(
          children: [
            Expanded(
              child: Center(
                child: Text(
                  'Sohbet geçmişi burada görünecek...\n(Dosya ataç butonuna tıklayarak yeni FileSharing sistemini test edebilirsiniz)',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            ),
            ChatInputArea(channelId: widget.channelId),
          ],
        ),
      ),

      // 3. Video Call Screen Demo
      const Scaffold(
        body: Stack(
          children: [
            Center(
              child: Text('WebRTC araması başlatıldığında\nburada görünecektir (PIP dahil)'),
            ),
            VideoCallScreen(),
          ],
        ),
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Ar-Ge Panosu',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Sohbet',
          ),
          NavigationDestination(
            icon: Icon(Icons.video_camera_front_outlined),
            selectedIcon: Icon(Icons.video_camera_front),
            label: 'Konferans',
          ),
        ],
      ),
    );
  }
}

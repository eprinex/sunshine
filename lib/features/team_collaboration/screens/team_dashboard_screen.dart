import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/team_management_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/realtime_sync_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/user_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_creation_data.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/team_creation_dialog.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/team_card.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/active_users_widget.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/webrtc/video_call_screen.dart';
import 'package:sunshine_life_hub/features/team_collaboration/widgets/team_collaboration_demo_screen.dart';
import 'package:sunshine_life_hub/features/team_collaboration/screens/template_store_screen.dart';

class TeamDashboardScreen extends ConsumerStatefulWidget {
  const TeamDashboardScreen({super.key});

  @override
  ConsumerState<TeamDashboardScreen> createState() => _TeamDashboardScreenState();
}

class _TeamDashboardScreenState extends ConsumerState<TeamDashboardScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    // Watch team management state
    final teamState = ref.watch(teamManagementControllerProvider);
    final syncState = ref.watch(realtimeSyncControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Takım İşbirliği',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          // Connection status indicator
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  syncState.isConnected ? Icons.wifi : Icons.wifi_off,
                  color: syncState.isConnected ? Colors.green : Colors.red,
                  size: 20,
                ),
                const SizedBox(width: 4),
                Text(
                  syncState.isConnected ? 'Bağlı' : 'Bağlantı Yok',
                  style: TextStyle(
                    fontSize: 12,
                    color: syncState.isConnected ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(
              icon: Icon(Icons.dashboard_rounded),
              text: 'Dashboard',
            ),
            Tab(
              icon: Icon(Icons.groups_rounded),
              text: 'Takımlar',
            ),
            Tab(
              icon: Icon(Icons.design_services_rounded),
              text: 'Çizim Merkezi',
            ),
            Tab(
              icon: Icon(Icons.chat_rounded),
              text: 'İletişim',
            ),
          ],
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor: theme.colorScheme.onSurface.withOpacity(0.6),
          indicatorColor: theme.colorScheme.primary,
        ),
      ),
      body: teamState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : teamState.error != null
              ? _buildErrorWidget(context, teamState.error!)
              : TabBarView(
                  controller: _tabController,
                  children: [
                    // Dashboard Tab
                    _buildDashboardTab(context, isDark, teamState, syncState),
                    
                    // Teams Tab
                    _buildTeamsTab(context, isDark, teamState),
                    
                    // Design Center Tab
                    _buildDesignCenterTab(context, isDark),
                    
                    // Communication Tab
                    _buildCommunicationTab(context, isDark),
                  ],
                ),
      floatingActionButton: _tabController.index < 2
          ? FloatingActionButton.extended(
              onPressed: () => _showCreateTeamDialog(context),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Takım Oluştur'),
              backgroundColor: theme.colorScheme.primary,
              foregroundColor: theme.colorScheme.onPrimary,
            )
          : null,
    );
  }

  Widget _buildDashboardTab(BuildContext context, bool isDark, TeamManagementState teamState, RealtimeSyncState syncState) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Welcome Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF06B6D4),
                  const Color(0xFF0891B2),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Takım İşbirliği Merkezi',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Gerçek zamanlı çizim, tasarım ve proje yönetimi',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _buildStatCard('Aktif Takımlar', '${teamState.teams.length}', Icons.groups_rounded),
                    const SizedBox(width: 16),
                    _buildStatCard('Projeler', '0', Icons.folder_rounded),
                  ],
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Active Users Section (if connected)
          if (syncState.isConnected && syncState.currentProjectId != null) ...[
            const Text(
              'Aktif Kullanıcılar',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            ActiveUsersWidget(projectId: syncState.currentProjectId!),
            const SizedBox(height: 24),
          ],
          
          // Recent Teams Section
          if (teamState.teams.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Son Takımlar',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton(
                  onPressed: () => _tabController.animateTo(1),
                  child: const Text('Tümünü Gör'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 120,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: teamState.teams.take(5).length,
                itemBuilder: (context, index) {
                  final team = teamState.teams[index];
                  return Container(
                    width: 200,
                    margin: const EdgeInsets.only(right: 12),
                    child: TeamCard(
                      team: team,
                      isCompact: true,
                      onTap: () => _selectTeam(team),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
          ],
          
          // Quick Actions
          const Text(
            'Hızlı İşlemler',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.2,
            children: [
              _buildQuickActionCard(
                'Yeni Takım',
                'Takım oluştur ve üye ekle',
                Icons.group_add_rounded,
                const Color(0xFF10B981),
                () => _showCreateTeamDialog(context),
              ),
              _buildQuickActionCard(
                'Çizim Başlat',
                '2D/3D çizim projesi',
                Icons.draw_rounded,
                const Color(0xFF6366F1),
                () => _navigateToDesignCenter(),
              ),
              _buildQuickActionCard(
                'Video Konferans',
                'Takım toplantısı başlat',
                Icons.video_call_rounded,
                const Color(0xFFF59E0B),
                () => _startVideoConference(),
              ),
              _buildQuickActionCard(
                'Şablon Mağazası',
                'Hazır tasarım şablonları',
                Icons.store_rounded,
                const Color(0xFF8B5CF6),
                () => _openTemplateStore(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTeamsTab(BuildContext context, bool isDark, TeamManagementState teamState) {
    if (teamState.teams.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.groups_rounded,
              size: 64,
              color: Colors.grey,
            ),
            SizedBox(height: 16),
            Text(
              'Henüz takım yok',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w500,
                color: Colors.grey,
              ),
            ),
            SizedBox(height: 8),
            Text(
              'Yeni bir takım oluşturmak için + butonuna tıklayın',
              style: TextStyle(
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(teamManagementControllerProvider.notifier).refresh();
      },
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: teamState.teams.length,
        itemBuilder: (context, index) {
          final team = teamState.teams[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TeamCard(
              team: team,
              onTap: () => _selectTeam(team),
              onEdit: () => _editTeam(team),
              onDelete: () => _deleteTeam(team),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDesignCenterTab(BuildContext context, bool isDark) {
    final teamState = ref.watch(teamManagementControllerProvider);
    final teamId = teamState.teams.isNotEmpty ? teamState.teams.first.id : 'test-team-id';
    
    // Yaptığımız asıl entegre sistemi buraya koyuyoruz.
    return TeamCollaborationDemoScreen(teamId: teamId, channelId: 'general-chat');
  }

  Widget _buildCommunicationTab(BuildContext context, bool isDark) {
    final teamState = ref.watch(teamManagementControllerProvider);
    final teamId = teamState.teams.isNotEmpty ? teamState.teams.first.id : 'test-team-id';
    
    // Çizim merkezi sekmesindeki Demo Hub her ikisini de (Chat & Workspace) içeriyor.
    // Yine de Communication için de aynı arayüzü verebiliriz.
    return TeamCollaborationDemoScreen(teamId: teamId, channelId: 'general-chat');
  }

  Widget _buildStatCard(String title, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionCard(
    String title,
    String subtitle,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.grey.withOpacity(0.2),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const Spacer(),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorWidget(BuildContext context, String error) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.error_outline,
            size: 64,
            color: Colors.red,
          ),
          const SizedBox(height: 16),
          Text(
            'Hata Oluştu',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Colors.red[700],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.grey,
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              ref.read(teamManagementControllerProvider.notifier).clearError();
              ref.read(teamManagementControllerProvider.notifier).refresh();
            },
            child: const Text('Yeniden Dene'),
          ),
        ],
      ),
    );
  }

  void _selectTeam(TeamModel team) {
    ref.read(teamManagementControllerProvider.notifier).selectTeam(team);
    
    // Show team details or navigate to team workspace
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        builder: (context, scrollController) => Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              // Team header
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    child: Text(
                      team.name.substring(0, 1).toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          team.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          team.department,
                          style: TextStyle(
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              
              const SizedBox(height: 24),
              
              // Team stats
              Row(
                children: [
                  Expanded(
                    child: _buildTeamStatCard(
                      'Toplam Üye',
                      '${team.totalMemberCount}',
                      Icons.people,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildTeamStatCard(
                      'Aktif Proje',
                      '0',
                      Icons.folder,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildTeamStatCard(
                      'Son Aktivite',
                      'Bugün',
                      Icons.access_time,
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 24),
              
              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _navigateToDesignCenter();
                      },
                      icon: const Icon(Icons.draw),
                      label: const Text('Çizim Başlat'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _startVideoConference();
                      },
                      icon: const Icon(Icons.video_call),
                      label: const Text('Toplantı'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeamStatCard(String title, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.grey.withOpacity(0.2),
        ),
      ),
      child: Column(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  void _editTeam(TeamModel team) {
    // TODO: Implement team editing
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Takım düzenleme özelliği yakında aktif olacak'),
      ),
    );
  }

  void _deleteTeam(TeamModel team) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Takımı Sil'),
        content: Text(
          '${team.name} takımını silmek istediğinizden emin misiniz?\n\n'
          'Bu işlem geri alınamaz ve tüm proje verileri silinecektir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await ref.read(teamManagementControllerProvider.notifier)
                  .deleteTeam(team.id);
            },
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
  }

  void _navigateToDesignCenter() {
    final teamState = ref.read(teamManagementControllerProvider);
    final teamId = teamState.teams.isNotEmpty ? teamState.teams.first.id : 'test-team-id';
    
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => TeamCollaborationDemoScreen(
          teamId: teamId,
          channelId: 'general-chat',
        ),
      ),
    );
  }

  void _startVideoConference() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const VideoCallScreen(),
      ),
    );
  }

  void _openTemplateStore() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const TemplateStoreScreen(),
      ),
    );
  }

  void _showCreateTeamDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => TeamCreationDialog(
        onTeamCreated: (teamData) async {
          await ref.read(teamManagementControllerProvider.notifier)
              .createTeam(teamData);
        },
      ),
    );
  }
}
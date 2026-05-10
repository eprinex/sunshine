import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/user_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_creation_data.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_action.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_member_info.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/team_management_service.dart';

// State classes
class TeamManagementState {
  final List<TeamModel> teams;
  final TeamModel? selectedTeam;
  final List<UserModel> availableUsers;
  final bool isLoading;
  final String? error;

  const TeamManagementState({
    this.teams = const [],
    this.selectedTeam,
    this.availableUsers = const [],
    this.isLoading = false,
    this.error,
  });

  TeamManagementState copyWith({
    List<TeamModel>? teams,
    TeamModel? selectedTeam,
    List<UserModel>? availableUsers,
    bool? isLoading,
    String? error,
  }) {
    return TeamManagementState(
      teams: teams ?? this.teams,
      selectedTeam: selectedTeam ?? this.selectedTeam,
      availableUsers: availableUsers ?? this.availableUsers,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

// Controller
class TeamManagementController extends Notifier<TeamManagementState> {
  late final TeamManagementService _teamService;
  late final FirebaseAuth _auth;

  @override
  TeamManagementState build() {
    _teamService = ref.watch(teamManagementServiceProvider);
    _auth = FirebaseAuth.instance;
    // Initialize data loading after build
    Future.microtask(() {
      _loadUserTeams();
      _loadAvailableUsers();
    });
    return const TeamManagementState();
  }

  // ─── TEAM OPERATIONS ────────────────────────────────────────────────────────

  /// Takım oluşturur
  Future<void> createTeam(TeamCreationData data) async {
    if (!data.isValid) {
      state = state.copyWith(error: data.validationError);
      return;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('Kullanıcı girişi yapılmamış');
      }

      // Team_Captain zorunlu kontrolü
      if (data.teamCaptainId.isEmpty) {
        throw Exception('Takım kaptanı seçilmelidir');
      }

      final team = TeamModel(
        id: '', // Firestore otomatik ID verecek
        name: data.name.trim(),
        department: data.department.trim(),
        teamCaptainId: data.teamCaptainId,
        adminIds: data.adminIds,
        memberIds: data.memberIds,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        metadata: data.settings,
      );

      final createdTeam = await _teamService.createTeam(team);
      
      // State'i güncelle
      final updatedTeams = [...state.teams, createdTeam];
      state = state.copyWith(
        teams: updatedTeams,
        selectedTeam: createdTeam,
        isLoading: false,
      );

      // Audit log
      await _teamService.logTeamAction(
        teamId: createdTeam.id,
        action: 'team_created',
        userId: currentUser.uid,
        details: {
          'teamName': createdTeam.name,
          'department': createdTeam.department,
          'memberCount': createdTeam.adminIds.length + createdTeam.memberIds.length + 1,
        },
      );

    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Takım oluşturulurken hata: ${e.toString()}',
      );
    }
  }

  /// Takım günceller
  Future<void> updateTeam(String teamId, Map<String, dynamic> updates) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('Kullanıcı girişi yapılmamış');
      }

      // Yetki kontrolü
      final team = state.teams.firstWhere((t) => t.id == teamId);
      if (!team.canUserPerformAction(currentUser.uid, TeamAction.manageTeam)) {
        throw Exception('Bu işlem için yetkiniz yok');
      }

      await _teamService.updateTeam(teamId, updates);
      
      // Local state güncelle
      final updatedTeams = state.teams.map((team) {
        if (team.id == teamId) {
          return team.copyWith(
            name: updates['name'] ?? team.name,
            department: updates['department'] ?? team.department,
            adminIds: updates['adminIds'] ?? team.adminIds,
            memberIds: updates['memberIds'] ?? team.memberIds,
          );
        }
        return team;
      }).toList();

      state = state.copyWith(teams: updatedTeams, isLoading: false);

      // Audit log
      await _teamService.logTeamAction(
        teamId: teamId,
        action: 'team_updated',
        userId: currentUser.uid,
        details: updates,
      );

    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Takım güncellenirken hata: ${e.toString()}',
      );
    }
  }

  /// Takım siler
  Future<void> deleteTeam(String teamId) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('Kullanıcı girişi yapılmamış');
      }

      // Sadece Team_Captain silebilir
      final team = state.teams.firstWhere((t) => t.id == teamId);
      if (team.teamCaptainId != currentUser.uid) {
        throw Exception('Sadece takım kaptanı takımı silebilir');
      }

      await _teamService.deleteTeam(teamId);
      
      // Local state güncelle
      final updatedTeams = state.teams.where((t) => t.id != teamId).toList();
      state = state.copyWith(
        teams: updatedTeams,
        selectedTeam: state.selectedTeam?.id == teamId ? null : state.selectedTeam,
        isLoading: false,
      );

      // Audit log
      await _teamService.logTeamAction(
        teamId: teamId,
        action: 'team_deleted',
        userId: currentUser.uid,
        details: {'teamName': team.name},
      );

    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Takım silinirken hata: ${e.toString()}',
      );
    }
  }

  // ─── ROLE MANAGEMENT ────────────────────────────────────────────────────────

  /// Kullanıcıya rol atar
  Future<void> assignRole(String teamId, String userId, UserRole role) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('Kullanıcı girişi yapılmamış');
      }

      // Yetki kontrolü
      final team = state.teams.firstWhere((t) => t.id == teamId);
      if (!team.canUserPerformAction(currentUser.uid, TeamAction.manageTeam)) {
        throw Exception('Bu işlem için yetkiniz yok');
      }

      // Team_Captain değiştirilemez (sadece transfer edilebilir)
      if (team.teamCaptainId == userId && role != UserRole.teamCaptain) {
        throw Exception('Takım kaptanı rolü değiştirilemez, sadece transfer edilebilir');
      }

      await _teamService.assignUserRole(teamId, userId, role);
      
      // Local state güncelle
      await _loadUserTeams();

      // Audit log
      await _teamService.logTeamAction(
        teamId: teamId,
        action: 'role_assigned',
        userId: currentUser.uid,
        details: {
          'targetUserId': userId,
          'newRole': role.name,
        },
      );

    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Rol atanırken hata: ${e.toString()}',
      );
    }
  }

  /// Team_Captain rolünü transfer eder
  Future<void> transferCaptainRole(String teamId, String newCaptainId) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('Kullanıcı girişi yapılmamış');
      }

      // Sadece mevcut Team_Captain transfer edebilir
      final team = state.teams.firstWhere((t) => t.id == teamId);
      if (team.teamCaptainId != currentUser.uid) {
        throw Exception('Sadece mevcut takım kaptanı rolü transfer edebilir');
      }

      await _teamService.transferCaptainRole(teamId, newCaptainId);
      
      // Local state güncelle
      await _loadUserTeams();

      // Audit log
      await _teamService.logTeamAction(
        teamId: teamId,
        action: 'captain_role_transferred',
        userId: currentUser.uid,
        details: {
          'previousCaptain': currentUser.uid,
          'newCaptain': newCaptainId,
        },
      );

    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Kaptan rolü transfer edilirken hata: ${e.toString()}',
      );
    }
  }

  /// Kullanıcıyı takımdan çıkarır
  Future<void> removeUserFromTeam(String teamId, String userId) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('Kullanıcı girişi yapılmamış');
      }

      // Yetki kontrolü
      final team = state.teams.firstWhere((t) => t.id == teamId);
      if (!team.canUserPerformAction(currentUser.uid, TeamAction.manageTeam)) {
        throw Exception('Bu işlem için yetkiniz yok');
      }

      // Team_Captain kendini çıkaramaz
      if (team.teamCaptainId == userId) {
        throw Exception('Takım kaptanı kendini takımdan çıkaramaz. Önce rolü transfer edin.');
      }

      await _teamService.removeUserFromTeam(teamId, userId);
      
      // Local state güncelle
      await _loadUserTeams();

      // Audit log
      await _teamService.logTeamAction(
        teamId: teamId,
        action: 'user_removed',
        userId: currentUser.uid,
        details: {'removedUserId': userId},
      );

    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Kullanıcı çıkarılırken hata: ${e.toString()}',
      );
    }
  }

  // ─── VALIDATION ─────────────────────────────────────────────────────────────

  /// Team_Captain seçimi validasyonu
  Future<void> validateTeamCaptainSelection(String teamId) async {
    try {
      final team = state.teams.firstWhere((t) => t.id == teamId);
      
      if (team.teamCaptainId.isEmpty) {
        throw Exception('Her takımın bir kaptanı olmalıdır');
      }

      // Team_Captain'ın takımda olup olmadığını kontrol et
      final isInTeam = team.teamCaptainId == team.teamCaptainId ||
                      team.adminIds.contains(team.teamCaptainId) ||
                      team.memberIds.contains(team.teamCaptainId);

      if (!isInTeam) {
        throw Exception('Takım kaptanı takım üyesi olmalıdır');
      }

    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  /// Kullanıcının belirli bir işlemi yapma yetkisi var mı kontrol eder
  bool canPerformAction(String teamId, TeamAction action) {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      final team = state.teams.firstWhere((t) => t.id == teamId);
      return team.canUserPerformAction(currentUser.uid, action);
    } catch (e) {
      return false;
    }
  }

  // ─── DATA LOADING ───────────────────────────────────────────────────────────

  /// Kullanıcının takımlarını yükler
  Future<void> _loadUserTeams() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return;

      final teams = await _teamService.getUserTeams(currentUser.uid);
      state = state.copyWith(teams: teams);
    } catch (e) {
      state = state.copyWith(error: 'Takımlar yüklenirken hata: ${e.toString()}');
    }
  }

  /// Mevcut kullanıcıları yükler
  Future<void> _loadAvailableUsers() async {
    try {
      final users = await _teamService.getAvailableUsers();
      state = state.copyWith(availableUsers: users);
    } catch (e) {
      state = state.copyWith(error: 'Kullanıcılar yüklenirken hata: ${e.toString()}');
    }
  }

  /// Takım seçer
  void selectTeam(TeamModel? team) {
    state = state.copyWith(selectedTeam: team);
  }

  /// Hata temizler
  void clearError() {
    state = state.copyWith(error: null);
  }

  /// Yenile
  Future<void> refresh() async {
    state = state.copyWith(isLoading: true);
    await _loadUserTeams();
    await _loadAvailableUsers();
    state = state.copyWith(isLoading: false);
  }
}

// Provider
final teamManagementControllerProvider = 
    NotifierProvider<TeamManagementController, TeamManagementState>(TeamManagementController.new);

// Helper providers
final selectedTeamProvider = Provider<TeamModel?>((ref) {
  return ref.watch(teamManagementControllerProvider).selectedTeam;
});

final userTeamsProvider = Provider<List<TeamModel>>((ref) {
  return ref.watch(teamManagementControllerProvider).teams;
});

final availableUsersProvider = Provider<List<UserModel>>((ref) {
  return ref.watch(teamManagementControllerProvider).availableUsers;
});
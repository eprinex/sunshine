import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_service.dart';

class TeamState {
  final List<Team> teams;
  final Team? activeTeam;
  final bool isLoading;
  final String? error;

  const TeamState({
    this.teams = const [],
    this.activeTeam,
    this.isLoading = false,
    this.error,
  });

  TeamState copyWith({
    List<Team>? teams,
    Team? activeTeam,
    bool? isLoading,
    String? error,
    bool clearActiveTeam = false,
    bool clearError = false,
  }) {
    return TeamState(
      teams: teams ?? this.teams,
      activeTeam: clearActiveTeam ? null : (activeTeam ?? this.activeTeam),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }

  TeamMember? get currentMember {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || activeTeam == null) return null;
    return activeTeam!.getMember(uid);
  }

  TeamRole? get currentRole => currentMember?.role;
}

class TeamController extends Notifier<TeamState> {
  final TeamService _service = TeamService();
  StreamSubscription? _teamsSub;
  StreamSubscription? _activeTeamSub;

  @override
  TeamState build() {
    ref.onDispose(() {
      _teamsSub?.cancel();
      _activeTeamSub?.cancel();
    });
    _watchTeams();
    return const TeamState(isLoading: true);
  }

  void _watchTeams() {
    _teamsSub?.cancel();
    _teamsSub = _service.watchMyTeams().listen(
      (teams) {
        state = state.copyWith(teams: teams, isLoading: false, clearError: true);
        if (state.activeTeam != null) {
          final updated = teams.where((t) => t.id == state.activeTeam!.id).firstOrNull;
          if (updated != null) {
            state = state.copyWith(activeTeam: updated);
          }
        }
      },
      onError: (e) {
        state = state.copyWith(error: e.toString(), isLoading: false);
      },
    );
  }

  void selectTeam(Team team) {
    _activeTeamSub?.cancel();
    state = state.copyWith(activeTeam: team);
    _activeTeamSub = _service.watchTeam(team.id).listen((updated) {
      if (updated != null) {
        state = state.copyWith(activeTeam: updated);
      }
    });
  }

  void clearActiveTeam() {
    _activeTeamSub?.cancel();
    state = state.copyWith(clearActiveTeam: true);
  }

  Future<Team> createTeam(String name) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Giriş yapılmamış');
    final team = await _service.createTeam(
      name: name,
      captainName: user.displayName ?? 'Bilinmeyen',
      captainPhotoUrl: user.photoURL,
    );
    return team;
  }

  Future<void> addMember({
    required String uid,
    required String displayName,
    String? photoUrl,
    TeamRole role = TeamRole.member,
  }) async {
    if (state.activeTeam == null) return;
    await _service.addMember(
      teamId: state.activeTeam!.id,
      uid: uid,
      displayName: displayName,
      photoUrl: photoUrl,
      role: role,
    );
  }

  Future<void> removeMember(String uid) async {
    if (state.activeTeam == null) return;
    await _service.removeMember(state.activeTeam!.id, uid);
  }

  Future<void> updateRole(String uid, TeamRole role) async {
    if (state.activeTeam == null) return;
    await _service.updateRole(state.activeTeam!.id, uid, role);
  }

  Future<void> deleteTeam() async {
    if (state.activeTeam == null) return;
    await _service.deleteTeam(state.activeTeam!.id);
    state = state.copyWith(clearActiveTeam: true);
  }

  Future<({List<Map<String, dynamic>> users, String? error})> searchUsers(
    String query,
  ) {
    return _service.searchUsers(query);
  }
}

final teamControllerProvider =
    NotifierProvider<TeamController, TeamState>(TeamController.new);

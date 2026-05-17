import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';

class TeamService {
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  CollectionReference get _teamsRef => _firestore.collection('teams');

  String? get _currentUid => _auth.currentUser?.uid;

  Future<Team> createTeam({
    required String name,
    required String captainName,
    String? captainPhotoUrl,
  }) async {
    final uid = _currentUid;
    if (uid == null) throw Exception('Giriş yapılmamış');

    final doc = _teamsRef.doc();
    final captain = TeamMember(
      uid: uid,
      displayName: captainName,
      photoUrl: captainPhotoUrl,
      role: TeamRole.captain,
    );

    final team = Team(
      id: doc.id,
      name: name,
      createdBy: uid,
      createdAt: DateTime.now(),
      members: {uid: captain},
    );

    await doc.set(team.toFirestore());
    return team;
  }

  Stream<List<Team>> watchMyTeams() {
    final uid = _currentUid;
    if (uid == null) return Stream.value([]);
    return _teamsRef
        .where('members.$uid.role', isNull: false)
        .snapshots()
        .map((snap) => snap.docs.map((d) => Team.fromFirestore(d)).toList());
  }

  Stream<Team?> watchTeam(String teamId) {
    return _teamsRef.doc(teamId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return Team.fromFirestore(doc);
    });
  }

  Future<void> addMember({
    required String teamId,
    required String uid,
    required String displayName,
    String? photoUrl,
    TeamRole role = TeamRole.member,
  }) async {
    final member = TeamMember(
      uid: uid,
      displayName: displayName,
      photoUrl: photoUrl,
      role: role,
    );
    await _teamsRef.doc(teamId).update({
      'members.$uid': member.toMap(),
    });
  }

  Future<void> removeMember(String teamId, String uid) async {
    await _teamsRef.doc(teamId).update({
      'members.$uid': FieldValue.delete(),
    });
  }

  Future<void> updateRole(String teamId, String uid, TeamRole role) async {
    await _teamsRef.doc(teamId).update({
      'members.$uid.role': role.name,
    });
  }

  Future<void> updateTeamName(String teamId, String name) async {
    await _teamsRef.doc(teamId).update({'name': name});
  }

  Future<void> deleteTeam(String teamId) async {
    final folders = await _firestore
        .collection('teams/$teamId/folders')
        .get();
    final batch = _firestore.batch();
    for (final doc in folders.docs) {
      batch.delete(doc.reference);
    }
    final projects = await _firestore
        .collection('teams/$teamId/projects')
        .get();
    for (final doc in projects.docs) {
      batch.delete(doc.reference);
    }
    final chat = await _firestore
        .collection('teams/$teamId/chat')
        .get();
    for (final doc in chat.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_teamsRef.doc(teamId));
    await batch.commit();
  }

  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    if (query.length < 2) return [];
    final snap = await _firestore
        .collection('users')
        .where('displayName', isGreaterThanOrEqualTo: query)
        .where('displayName', isLessThanOrEqualTo: '$query\uf8ff')
        .limit(10)
        .get();
    return snap.docs.map((d) {
      final data = d.data();
      return {
        'uid': d.id,
        'displayName': data['displayName'] ?? '',
        'email': data['email'] ?? '',
        'photoUrl': data['photoUrl'],
      };
    }).toList();
  }
}

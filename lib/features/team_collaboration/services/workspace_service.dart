import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/project_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/task_model.dart';

class WorkspaceService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<ProjectModel> createProject(ProjectModel project) async {
    await _firestore.collection('projects').doc(project.id).set(project.toFirestore());
    return project;
  }

  Future<void> updateProject(ProjectModel project) async {
    await _firestore.collection('projects').doc(project.id).update(project.toFirestore());
  }

  Future<TaskModel> createTask(TaskModel task) async {
    await _firestore.collection('tasks').doc(task.id).set(task.toFirestore());
    return task;
  }

  Future<void> updateTask(TaskModel task) async {
    await _firestore.collection('tasks').doc(task.id).update(task.toFirestore());
  }

  Stream<List<ProjectModel>> watchTeamProjects(String teamId) {
    return _firestore
        .collection('projects')
        .where('teamId', isEqualTo: teamId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => ProjectModel.fromFirestore(doc)).toList());
  }

  Stream<List<TaskModel>> watchProjectTasks(String projectId) {
    return _firestore
        .collection('tasks')
        .where('projectId', isEqualTo: projectId)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => TaskModel.fromFirestore(doc)).toList());
  }
}

final workspaceServiceProvider = Provider<WorkspaceService>((ref) {
  return WorkspaceService();
});

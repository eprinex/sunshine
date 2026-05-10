import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/project_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/task_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/services/workspace_service.dart';

class WorkspaceState {
  final List<ProjectModel> projects;
  final List<TaskModel> tasks;
  final ProjectModel? selectedProject;
  final bool isLoading;
  final String? error;

  WorkspaceState({
    this.projects = const [],
    this.tasks = const [],
    this.selectedProject,
    this.isLoading = false,
    this.error,
  });

  WorkspaceState copyWith({
    List<ProjectModel>? projects,
    List<TaskModel>? tasks,
    ProjectModel? selectedProject,
    bool? isLoading,
    String? error,
  }) {
    return WorkspaceState(
      projects: projects ?? this.projects,
      tasks: tasks ?? this.tasks,
      selectedProject: selectedProject ?? this.selectedProject,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class WorkspaceController extends Notifier<WorkspaceState> {
  late final WorkspaceService _service;
  late final FirebaseAuth _auth;
  final Uuid _uuid = const Uuid();
  StreamSubscription? _projectsSubscription;
  StreamSubscription? _tasksSubscription;

  @override
  WorkspaceState build() {
    _service = ref.watch(workspaceServiceProvider);
    _auth = FirebaseAuth.instance;
    
    ref.onDispose(() {
      _projectsSubscription?.cancel();
      _tasksSubscription?.cancel();
    });
    
    return WorkspaceState();
  }

  void listenToTeamProjects(String teamId) {
    _projectsSubscription?.cancel();
    state = state.copyWith(isLoading: true);
    
    _projectsSubscription = _service.watchTeamProjects(teamId).listen(
      (projects) {
        state = state.copyWith(projects: projects, isLoading: false);
      },
      onError: (e) {
        state = state.copyWith(error: e.toString(), isLoading: false);
      },
    );
  }

  Future<void> createProject({
    required String teamId,
    required String name,
    required String description,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception("Kullanıcı girişi yapılmamış");

      state = state.copyWith(isLoading: true, error: null);

      final project = ProjectModel(
        id: _uuid.v4(),
        teamId: teamId,
        name: name,
        description: description,
        createdAt: DateTime.now(),
        lastModified: DateTime.now(),
        createdBy: user.uid,
      );

      await _service.createProject(project);
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void selectProject(ProjectModel project) {
    state = state.copyWith(selectedProject: project);
    _tasksSubscription?.cancel();
    
    _tasksSubscription = _service.watchProjectTasks(project.id).listen(
      (tasks) {
        state = state.copyWith(tasks: tasks);
      },
      onError: (e) {
        state = state.copyWith(error: e.toString());
      },
    );
  }

  Future<void> createTask({
    required String projectId,
    required String title,
    String description = '',
    String? milestoneId,
    String? assignedTo,
    TaskPriority priority = TaskPriority.medium,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception("Kullanıcı girişi yapılmamış");

      state = state.copyWith(isLoading: true, error: null);

      final task = TaskModel(
        id: _uuid.v4(),
        projectId: projectId,
        title: title,
        description: description,
        milestoneId: milestoneId,
        assignedTo: assignedTo,
        priority: priority,
        createdBy: user.uid,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await _service.createTask(task);
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> updateTaskStatus(String taskId, TaskStatus newStatus) async {
    try {
      final task = state.tasks.firstWhere((t) => t.id == taskId);
      final updatedTask = task.copyWith(
        status: newStatus,
        updatedAt: DateTime.now(),
      );
      await _service.updateTask(updatedTask);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }
}

final workspaceControllerProvider = NotifierProvider<WorkspaceController, WorkspaceState>(WorkspaceController.new);

import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/task_item.dart';
import '../../auth/auth_controller.dart';
import '../../../services/backup/backup_service.dart';
import '../../../services/backup/delta_sync_manager.dart';
import '../../../models/backup/backup_enums.dart';

class TaskState {
  final List<TaskItem> tasks;
  final Set<String> selectedIds;
  final String? activeFolder;
  final List<String> folders;

  const TaskState({
    this.tasks = const [],
    this.selectedIds = const {},
    this.activeFolder,
    this.folders = const [],
  });

  TaskState copyWith({
    List<TaskItem>? tasks,
    Set<String>? selectedIds,
    String? activeFolder,
    List<String>? folders,
  }) {
    return TaskState(
      tasks: tasks ?? this.tasks,
      selectedIds: selectedIds ?? this.selectedIds,
      activeFolder: activeFolder ?? this.activeFolder,
      folders: folders ?? this.folders,
    );
  }

  List<TaskItem> get filteredTasks {
    if (activeFolder == null) return tasks;
    return tasks.where((t) => t.folder == activeFolder).toList();
  }

  List<TaskItem> get todos => filteredTasks.where((t) => t.type == TaskType.todo).toList();
  List<TaskItem> get notes => filteredTasks.where((t) => t.type == TaskType.note).toList();
}

final taskControllerProvider = NotifierProvider<TaskController, TaskState>(TaskController.new);

class TaskController extends Notifier<TaskState> {
  static const _kTasksKeyPrefix = 'tasks_storage_';
  static const _kFoldersKeyPrefix = 'folders_storage_';
  final _uuid = const Uuid();

  String get _userId => ref.read(authControllerProvider).user?.id.toString() ?? 'guest';
  String get _tasksKey => '$_kTasksKeyPrefix$_userId';
  String get _foldersKey => '$_kFoldersKeyPrefix$_userId';

  @override
  TaskState build() {
    final userId = ref.watch(authControllerProvider.select((s) => s.user?.id));
    
    // Kullanıcı değiştiğinde verileri yükle
    Future.microtask(() async {
      final sp = await SharedPreferences.getInstance();
      final currentUserId = userId?.toString() ?? 'guest';
      final tasksKey = '$_kTasksKeyPrefix$currentUserId';
      final foldersKey = '$_kFoldersKeyPrefix$currentUserId';
      
      final tasksJson = sp.getString(tasksKey);
      final foldersJson = sp.getString(foldersKey);

      List<TaskItem> tasks = [];
      List<String> folders = [];

      if (tasksJson != null) {
        final List<dynamic> decoded = jsonDecode(tasksJson);
        tasks = decoded.map((e) => TaskItem.fromJson(e as Map<String, dynamic>)).toList();
      }

      if (foldersJson != null) {
        final List<dynamic> decoded = jsonDecode(foldersJson);
        folders = decoded.cast<String>();
      }

      state = TaskState(tasks: tasks, folders: folders);
    });

    return const TaskState();
  }

  Future<void> _save() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_tasksKey, jsonEncode(state.tasks.map((e) => e.toJson()).toList()));
    await sp.setString(_foldersKey, jsonEncode(state.folders));

    try {
      final deltaSyncManager = DeltaSyncManager(sp);
      await deltaSyncManager.markChanged(
        dataType: DataType.task,
        itemId: '__tasks__',
        changeType: ChangeType.updated,
      );
    } catch (_) {}

    _scheduleBackup();
  }
  
  void _scheduleBackup() {
    // Schedule backup asynchronously without blocking the save operation
    BackupService.getInstance().then((backupService) {
      backupService.scheduleBackup(type: BackupType.delta);
    }).catchError((error) {
      // Silently fail - backup is not critical for task operations
      if (error is! UnimplementedError) {
        // Log error in production
      }
    });
  }

  Future<void> addTask(TaskItem task) async {
    final newTask = TaskItem(
      id: _uuid.v4(),
      title: task.title,
      description: task.description,
      type: task.type,
      priority: task.priority,
      color: task.color,
      folder: task.folder,
      fontSize: task.fontSize,
      fontWeight: task.fontWeight,
      createdAt: DateTime.now(),
      dueDate: task.dueDate,
      tags: task.tags,
    );
    state = state.copyWith(tasks: [...state.tasks, newTask]);
    await _save();
  }

  Future<void> updateTask(String id, TaskItem updated) async {
    final index = state.tasks.indexWhere((t) => t.id == id);
    if (index == -1) return;
    final tasks = [...state.tasks];
    tasks[index] = updated;
    state = state.copyWith(tasks: tasks);
    await _save();
  }

  Future<void> toggleTask(String id) async {
    final index = state.tasks.indexWhere((t) => t.id == id);
    if (index == -1) return;
    final task = state.tasks[index];
    final updated = task.copyWith(isCompleted: !task.isCompleted);
    await updateTask(id, updated);
  }

  Future<void> deleteTask(String id) async {
    state = state.copyWith(tasks: state.tasks.where((t) => t.id != id).toList());
    await _save();
  }

  Future<void> deleteSelected() async {
    state = state.copyWith(
      tasks: state.tasks.where((t) => !state.selectedIds.contains(t.id)).toList(),
      selectedIds: {},
    );
    await _save();
  }

  void toggleSelection(String id) {
    final selected = Set<String>.from(state.selectedIds);
    if (selected.contains(id)) {
      selected.remove(id);
    } else {
      selected.add(id);
    }
    state = state.copyWith(selectedIds: selected);
  }

  void clearSelection() {
    state = state.copyWith(selectedIds: {});
  }

  void setActiveFolder(String? folder) {
    state = state.copyWith(activeFolder: folder);
  }

  Future<void> addFolder(String name) async {
    if (state.folders.contains(name)) return;
    state = state.copyWith(folders: [...state.folders, name]);
    await _save();
  }

  Future<void> deleteFolder(String name) async {
    // Also remove folder from tasks
    final updated = state.tasks.map((t) => t.folder == name ? t.copyWith(folder: null) : t).toList();
    state = state.copyWith(
      folders: state.folders.where((f) => f != name).toList(),
      tasks: updated,
      activeFolder: state.activeFolder == name ? null : state.activeFolder,
    );
    await _save();
  }
}

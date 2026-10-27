import 'dart:convert';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/task_item.dart';
import '../../../core/auth/backup_user_id.dart';
import '../../../services/backup/backup_service.dart';
import '../../../services/backup/delta_sync_manager.dart';
import '../../../services/backup/restore_signal.dart';
import '../../../services/diagnostics/app_error_reporter.dart';
import '../../../models/backup/backup_enums.dart';

class TaskState {
  final List<TaskItem> tasks;
  final Set<String> selectedIds;
  final String? activeFolder;
  final List<String> folders;

  static const Object _unset = Object();

  const TaskState({
    this.tasks = const [],
    this.selectedIds = const {},
    this.activeFolder,
    this.folders = const [],
  });

  TaskState copyWith({
    List<TaskItem>? tasks,
    Set<String>? selectedIds,
    Object? activeFolder = _unset,
    List<String>? folders,
  }) {
    return TaskState(
      tasks: tasks ?? this.tasks,
      selectedIds: selectedIds ?? this.selectedIds,
      activeFolder: identical(activeFolder, _unset)
          ? this.activeFolder
          : activeFolder as String?,
      folders: folders ?? this.folders,
    );
  }

  List<TaskItem> get filteredTasks {
    if (activeFolder == null) return tasks;
    return tasks.where((t) => t.folder == activeFolder).toList();
  }

  List<TaskItem> get todos =>
      filteredTasks.where((t) => t.type == TaskType.todo).toList();
  List<TaskItem> get notes =>
      filteredTasks.where((t) => t.type == TaskType.note).toList();
}

final taskControllerProvider = NotifierProvider<TaskController, TaskState>(
  TaskController.new,
);

class TaskController extends Notifier<TaskState> {
  static const _kTasksKeyPrefix = 'tasks_storage_';
  static const _kFoldersKeyPrefix = 'folders_storage_';
  final _uuid = const Uuid();

  String? get _userId => getBackupUserId();

  @override
  TaskState build() {
    final authAsync = ref.watch(taskAuthUserIdProvider);
    final uid = authAsync.value;

    ref.listen(taskAuthUserIdProvider, (previous, next) {
      final prevUid = previous?.value;
      final nextUid = next.value;
      if (nextUid != null && nextUid != prevUid) {
        unawaited(reloadFromStorage(userId: nextUid));
      }
    });

    ref.listen(restoreGenerationProvider, (previous, next) {
      final prevGen = previous?.value;
      final nextGen = next.value;
      if (nextGen != null && nextGen != prevGen) {
        unawaited(reloadFromStorage());
      }
    });

    if (uid != null) {
      Future.microtask(() => reloadFromStorage(userId: uid));
    }

    return const TaskState();
  }

  /// Reload tasks from SharedPreferences (e.g. after cloud restore).
  Future<void> reloadFromStorage({String? userId}) async {
    final uid = userId ?? _userId ?? 'guest';
    await _migrateGuestDataIfNeeded(uid);

    final sp = await SharedPreferences.getInstance();
    await sp.reload();
    final tasksKey = '$_kTasksKeyPrefix$uid';
    final foldersKey = '$_kFoldersKeyPrefix$uid';

    final tasksJson = sp.getString(tasksKey);
    final foldersJson = sp.getString(foldersKey);

    List<TaskItem> tasks = [];
    List<String> folders = [];
    var failed = 0;

    if (tasksJson != null && tasksJson.isNotEmpty) {
      try {
        final List<dynamic> decoded = jsonDecode(tasksJson);
        for (final e in decoded) {
          try {
            tasks.add(TaskItem.fromJson(e as Map<String, dynamic>));
          } catch (err) {
            failed++;
          }
        }
      } catch (e, st) {
        AppErrorReporter.record(
          source: 'restore_tasks',
          message:
              'Görevler yerel depodan okunamadı (uid=$uid). JSON bozuk olabilir.',
          error: e,
          stackTrace: st,
          fatal: false,
        );
      }
    } else if (_userId != null) {
      // Only report after auth — guest empty is normal
      // Soft note when explicitly reloading after restore signal
    }

    if (foldersJson != null && foldersJson.isNotEmpty) {
      try {
        final List<dynamic> decoded = jsonDecode(foldersJson);
        folders = decoded.map((e) => e.toString()).toList();
      } catch (_) {}
    }

    if (failed > 0) {
      AppErrorReporter.record(
        source: 'restore_tasks',
        message:
            '$failed görev/not yerel okumada atlandı (bozuk kayıt). ${tasks.length} görev yüklendi.',
        fatal: false,
      );
    }

    state = TaskState(tasks: tasks, folders: folders);
  }

  Future<void> _migrateGuestDataIfNeeded(String uid) async {
    if (uid == 'guest') return;
    final sp = await SharedPreferences.getInstance();
    final guestTasksKey = '${_kTasksKeyPrefix}guest';
    final guestFoldersKey = '${_kFoldersKeyPrefix}guest';
    final uidTasksKey = '$_kTasksKeyPrefix$uid';
    final uidFoldersKey = '$_kFoldersKeyPrefix$uid';

    if (!sp.containsKey(uidTasksKey) && sp.containsKey(guestTasksKey)) {
      await sp.setString(uidTasksKey, sp.getString(guestTasksKey)!);
    }
    if (!sp.containsKey(uidFoldersKey) && sp.containsKey(guestFoldersKey)) {
      await sp.setString(uidFoldersKey, sp.getString(guestFoldersKey)!);
    }
  }

  Future<void> _save({
    Set<String>? touchedTaskIds,
    bool foldersChanged = false,
  }) async {
    final uid = _userId;
    if (uid == null) return;

    if (touchedTaskIds != null && touchedTaskIds.isNotEmpty) {
      final now = DateTime.now();
      state = state.copyWith(
        tasks: [
          for (final task in state.tasks)
            if (touchedTaskIds.contains(task.id))
              task.copyWith(updatedAt: now)
            else
              task,
        ],
      );
    }

    final sp = await SharedPreferences.getInstance();
    final tasksKey = '$_kTasksKeyPrefix$uid';
    final foldersKey = '$_kFoldersKeyPrefix$uid';
    await sp.setString(
      tasksKey,
      jsonEncode(state.tasks.map((e) => e.toJson()).toList()),
    );
    await sp.setString(foldersKey, jsonEncode(state.folders));
    if (foldersChanged) {
      await sp.setString(
        'folders_storage_updated_at_$uid',
        DateTime.now().toIso8601String(),
      );
    }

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
    BackupService.getInstance()
        .then((backupService) {
          backupService.scheduleBackup(type: BackupType.delta);
        })
        .catchError((error) {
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
      // Klasör filtresi açıksa yeni öğe o klasöre yazılsın (görünür kalsın)
      folder: task.folder ?? state.activeFolder,
      fontSize: task.fontSize,
      fontWeight: task.fontWeight,
      createdAt: DateTime.now(),
      dueDate: task.dueDate,
      tags: task.tags,
      attachments: task.attachments,
    );
    state = state.copyWith(tasks: [...state.tasks, newTask]);
    await _save(touchedTaskIds: {newTask.id});
  }

  Future<void> updateTask(String id, TaskItem updated) async {
    final index = state.tasks.indexWhere((t) => t.id == id);
    if (index == -1) return;
    final tasks = [...state.tasks];
    tasks[index] = updated;
    state = state.copyWith(tasks: tasks);
    await _save(touchedTaskIds: {id});
  }

  Future<void> toggleTask(String id) async {
    final index = state.tasks.indexWhere((t) => t.id == id);
    if (index == -1) return;
    final task = state.tasks[index];
    final updated = task.copyWith(isCompleted: !task.isCompleted);
    await updateTask(id, updated);
  }

  Future<void> deleteTask(String id) async {
    state = state.copyWith(
      tasks: state.tasks.where((t) => t.id != id).toList(),
    );
    await _save();
  }

  Future<void> deleteSelected() async {
    state = state.copyWith(
      tasks: state.tasks
          .where((t) => !state.selectedIds.contains(t.id))
          .toList(),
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
    // Yeni klasör otomatik seçilmesin — Tümü görünümü kalsın
    state = state.copyWith(
      folders: [...state.folders, name],
      activeFolder: state.activeFolder,
    );
    await _save(foldersChanged: true);
  }

  Future<void> deleteFolder(String name) async {
    final touched = state.tasks.where((t) => t.folder == name).map((t) => t.id).toSet();
    final updated = state.tasks
        .map((t) => t.folder == name ? t.copyWith(folder: null) : t)
        .toList();
    state = state.copyWith(
      folders: state.folders.where((f) => f != name).toList(),
      tasks: updated,
      activeFolder: state.activeFolder == name ? null : state.activeFolder,
    );
    await _save(touchedTaskIds: touched, foldersChanged: true);
  }
}

/// Firebase auth UID for task storage — keeps backup/restore keys aligned.
final taskAuthUserIdProvider = StreamProvider<String?>((ref) {
  return FirebaseAuth.instance.authStateChanges().map((user) => user?.uid);
});

final restoreGenerationProvider = StreamProvider<int>((ref) {
  return RestoreSignal.events;
});

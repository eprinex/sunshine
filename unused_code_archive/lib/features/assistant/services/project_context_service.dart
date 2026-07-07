import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/features/work/models/task_item.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class ProjectContextService {
  static ProjectContextService? _instance;
  static ProjectContextService get instance =>
      _instance ??= ProjectContextService._();
  ProjectContextService._();

  /// Get project summary for AI context
  Future<String> getProjectSummary() async {
    final folderService = FolderStorageService();
    final items = await folderService.loadAll();

    final projects = items.values
        .where((item) => item.projectId != null)
        .toList();
    final folders = items.values
        .where((item) => item.projectId == null)
        .toList();

    final buffer = StringBuffer();
    buffer.writeln('=== PROJE DURUMU ===');
    buffer.writeln('Toplam Proje: ${projects.length}');
    buffer.writeln('Toplam Klasör: ${folders.length}');
    buffer.writeln();

    if (projects.isNotEmpty) {
      buffer.writeln('Son Projeler:');
      final recentProjects = projects.take(5);
      for (final project in recentProjects) {
        buffer.writeln('- ${project.name} (${project.type.name})');
      }
    }

    return buffer.toString();
  }

  /// Get tasks summary for AI context
  Future<String> getTasksSummary(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final tasksKey = 'tasks_storage_$userId';
    final tasksJson = prefs.getString(tasksKey);

    if (tasksJson == null) {
      return '=== GÖREVLER ===\nHenüz görev yok.';
    }

    final List<dynamic> decoded = json.decode(tasksJson);
    final tasks = decoded
        .map((e) => TaskItem.fromJson(e as Map<String, dynamic>))
        .toList();

    final todos = tasks.where((t) => t.type == TaskType.todo).toList();
    final completedTodos = todos.where((t) => t.isCompleted).length;
    final notes = tasks.where((t) => t.type == TaskType.note).toList();

    final buffer = StringBuffer();
    buffer.writeln('=== GÖREVLER ===');
    buffer.writeln(
      'Toplam Görev: ${todos.length} ($completedTodos tamamlandı)',
    );
    buffer.writeln('Toplam Not: ${notes.length}');
    buffer.writeln();

    if (todos.isNotEmpty) {
      buffer.writeln('Aktif Görevler:');
      final activeTodos = todos.where((t) => !t.isCompleted).take(5);
      for (final todo in activeTodos) {
        final priority = todo.priority == TaskPriority.high
            ? '🔴'
            : todo.priority == TaskPriority.medium
            ? '🟡'
            : '🟢';
        buffer.writeln('$priority ${todo.title}');
      }
    }

    return buffer.toString();
  }

  /// Get app statistics
  Future<String> getAppStats(String userId) async {
    final projectSummary = await getProjectSummary();
    final tasksSummary = await getTasksSummary(userId);

    return '$projectSummary\n$tasksSummary';
  }

  /// List all projects
  Future<List<Map<String, dynamic>>> listProjects() async {
    final folderService = FolderStorageService();
    final items = await folderService.loadAll();

    final projects = items.values
        .where((item) => item.projectId != null)
        .toList();

    return projects
        .map(
          (p) => {
            'id': p.id,
            'name': p.name,
            'type': p.type.name,
            'projectId': p.projectId,
            'createdAt': p.createdAt.toIso8601String(),
          },
        )
        .toList();
  }

  /// List all tasks
  Future<List<Map<String, dynamic>>> listTasks(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final tasksKey = 'tasks_storage_$userId';
    final tasksJson = prefs.getString(tasksKey);

    if (tasksJson == null) return [];

    final List<dynamic> decoded = json.decode(tasksJson);
    final tasks = decoded
        .map((e) => TaskItem.fromJson(e as Map<String, dynamic>))
        .toList();

    return tasks
        .map(
          (t) => {
            'id': t.id,
            'title': t.title,
            'type': t.type.name,
            'isCompleted': t.isCompleted,
            'priority': t.priority.name,
            'createdAt': t.createdAt.toIso8601String(),
          },
        )
        .toList();
  }
}

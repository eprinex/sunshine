import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

enum ProjectStatus {
  active,
  completed,
  archived,
  onHold,
}

class ProjectModel {
  final String id;
  final String teamId;
  final String name;
  final String description;
  final ProjectStatus status;
  final DateTime? startDate;
  final DateTime? endDate;
  final List<String> tags;
  final Map<String, dynamic> settings;
  final List<Milestone> milestones;
  final DateTime createdAt;
  final DateTime lastModified;
  final String createdBy;
  final Map<String, dynamic> metadata;

  const ProjectModel({
    required this.id,
    required this.teamId,
    required this.name,
    required this.description,
    this.status = ProjectStatus.active,
    this.startDate,
    this.endDate,
    this.tags = const [],
    this.settings = const {},
    this.milestones = const [],
    required this.createdAt,
    required this.lastModified,
    required this.createdBy,
    this.metadata = const {},
  });

  factory ProjectModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ProjectModel(
      id: doc.id,
      teamId: data['teamId'] ?? '',
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      status: ProjectStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => ProjectStatus.active,
      ),
      startDate: data['startDate'] != null 
          ? (data['startDate'] as Timestamp).toDate() 
          : null,
      endDate: data['endDate'] != null 
          ? (data['endDate'] as Timestamp).toDate() 
          : null,
      tags: List<String>.from(data['tags'] ?? []),
      settings: Map<String, dynamic>.from(data['settings'] ?? {}),
      milestones: (data['milestones'] as List<dynamic>?)
          ?.map((milestone) => Milestone.fromMap(milestone))
          .toList() ?? [],
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      lastModified: data['lastModified'] != null ? (data['lastModified'] as Timestamp).toDate() : DateTime.now(),
      createdBy: data['createdBy'] ?? '',
      metadata: Map<String, dynamic>.from(data['metadata'] ?? {}),
    );
  }

  factory ProjectModel.fromFirestoreMap(String id, Map<String, dynamic> data) {
    return ProjectModel(
      id: id,
      teamId: data['teamId'] ?? '',
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      status: ProjectStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => ProjectStatus.active,
      ),
      startDate: data['startDate'] != null 
          ? (data['startDate'] as Timestamp).toDate() 
          : null,
      endDate: data['endDate'] != null 
          ? (data['endDate'] as Timestamp).toDate() 
          : null,
      tags: List<String>.from(data['tags'] ?? []),
      settings: Map<String, dynamic>.from(data['settings'] ?? {}),
      milestones: (data['milestones'] as List<dynamic>?)
          ?.map((milestone) => Milestone.fromMap(milestone))
          .toList() ?? [],
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : DateTime.now(),
      lastModified: data['lastModified'] != null ? (data['lastModified'] as Timestamp).toDate() : DateTime.now(),
      createdBy: data['createdBy'] ?? '',
      metadata: Map<String, dynamic>.from(data['metadata'] ?? {}),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'teamId': teamId,
      'name': name,
      'description': description,
      'status': status.name,
      'startDate': startDate != null ? Timestamp.fromDate(startDate!) : null,
      'endDate': endDate != null ? Timestamp.fromDate(endDate!) : null,
      'tags': tags,
      'settings': settings,
      'milestones': milestones.map((milestone) => milestone.toMap()).toList(),
      'createdAt': Timestamp.fromDate(createdAt),
      'lastModified': Timestamp.fromDate(lastModified),
      'createdBy': createdBy,
      'metadata': metadata,
    };
  }

  ProjectModel copyWith({
    String? id,
    String? teamId,
    String? name,
    String? description,
    ProjectStatus? status,
    DateTime? startDate,
    DateTime? endDate,
    List<String>? tags,
    Map<String, dynamic>? settings,
    List<Milestone>? milestones,
    DateTime? createdAt,
    DateTime? lastModified,
    String? createdBy,
    Map<String, dynamic>? metadata,
  }) {
    return ProjectModel(
      id: id ?? this.id,
      teamId: teamId ?? this.teamId,
      name: name ?? this.name,
      description: description ?? this.description,
      status: status ?? this.status,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      tags: tags ?? this.tags,
      settings: settings ?? this.settings,
      milestones: milestones ?? this.milestones,
      createdAt: createdAt ?? this.createdAt,
      lastModified: lastModified ?? this.lastModified,
      createdBy: createdBy ?? this.createdBy,
      metadata: metadata ?? this.metadata,
    );
  }

  // Progress calculation
  double get completionPercentage {
    if (milestones.isEmpty) return 0.0;
    final completedCount = milestones.where((m) => m.completed).length;
    return completedCount / milestones.length;
  }

  // Active milestones
  List<Milestone> get activeMilestones {
    return milestones.where((m) => !m.completed).toList();
  }

  // Overdue milestones
  List<Milestone> get overdueMilestones {
    final now = DateTime.now();
    return milestones
        .where((m) => !m.completed && m.dueDate != null && m.dueDate!.isBefore(now))
        .toList();
  }
}

class Milestone {
  final String id;
  final String name;
  final String? description;
  final DateTime? dueDate;
  final bool completed;
  final DateTime? completedAt;
  final String? completedBy;
  final int priority; // 1 = High, 2 = Medium, 3 = Low

  const Milestone({
    required this.id,
    required this.name,
    this.description,
    this.dueDate,
    this.completed = false,
    this.completedAt,
    this.completedBy,
    this.priority = 2,
  });

  factory Milestone.fromMap(Map<String, dynamic> map) {
    return Milestone(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      description: map['description'],
      dueDate: map['dueDate'] != null 
          ? (map['dueDate'] as Timestamp).toDate() 
          : null,
      completed: map['completed'] ?? false,
      completedAt: map['completedAt'] != null 
          ? (map['completedAt'] as Timestamp).toDate() 
          : null,
      completedBy: map['completedBy'],
      priority: map['priority'] ?? 2,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'dueDate': dueDate != null ? Timestamp.fromDate(dueDate!) : null,
      'completed': completed,
      'completedAt': completedAt != null ? Timestamp.fromDate(completedAt!) : null,
      'completedBy': completedBy,
      'priority': priority,
    };
  }

  Milestone copyWith({
    String? id,
    String? name,
    String? description,
    DateTime? dueDate,
    bool? completed,
    DateTime? completedAt,
    String? completedBy,
    int? priority,
  }) {
    return Milestone(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      dueDate: dueDate ?? this.dueDate,
      completed: completed ?? this.completed,
      completedAt: completedAt ?? this.completedAt,
      completedBy: completedBy ?? this.completedBy,
      priority: priority ?? this.priority,
    );
  }

  // Priority helpers
  String get priorityText {
    switch (priority) {
      case 1: return 'Yüksek';
      case 2: return 'Orta';
      case 3: return 'Düşük';
      default: return 'Orta';
    }
  }

  Color get priorityColor {
    switch (priority) {
      case 1: return const Color(0xFFEF4444); // Red
      case 2: return const Color(0xFFF59E0B); // Yellow
      case 3: return const Color(0xFF10B981); // Green
      default: return const Color(0xFFF59E0B);
    }
  }

  // Status helpers
  bool get isOverdue {
    return !completed && dueDate != null && dueDate!.isBefore(DateTime.now());
  }

  bool get isDueSoon {
    if (completed || dueDate == null) return false;
    final now = DateTime.now();
    final daysDiff = dueDate!.difference(now).inDays;
    return daysDiff <= 3 && daysDiff >= 0;
  }
}

class ProjectAnalytics {
  final String projectId;
  final int totalDrawings;
  final int activeUsers;
  final int totalChanges;
  final double avgSessionDuration;
  final Map<String, int> userContributions;
  final List<ActivityData> recentActivity;
  final DateTime generatedAt;

  const ProjectAnalytics({
    required this.projectId,
    required this.totalDrawings,
    required this.activeUsers,
    required this.totalChanges,
    required this.avgSessionDuration,
    required this.userContributions,
    required this.recentActivity,
    required this.generatedAt,
  });

  factory ProjectAnalytics.fromMap(Map<String, dynamic> map) {
    return ProjectAnalytics(
      projectId: map['projectId'] ?? '',
      totalDrawings: map['totalDrawings'] ?? 0,
      activeUsers: map['activeUsers'] ?? 0,
      totalChanges: map['totalChanges'] ?? 0,
      avgSessionDuration: (map['avgSessionDuration'] ?? 0.0).toDouble(),
      userContributions: Map<String, int>.from(map['userContributions'] ?? {}),
      recentActivity: (map['recentActivity'] as List<dynamic>?)
          ?.map((activity) => ActivityData.fromMap(activity))
          .toList() ?? [],
      generatedAt: DateTime.fromMillisecondsSinceEpoch(map['generatedAt'] ?? 0),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'projectId': projectId,
      'totalDrawings': totalDrawings,
      'activeUsers': activeUsers,
      'totalChanges': totalChanges,
      'avgSessionDuration': avgSessionDuration,
      'userContributions': userContributions,
      'recentActivity': recentActivity.map((activity) => activity.toMap()).toList(),
      'generatedAt': generatedAt.millisecondsSinceEpoch,
    };
  }
}

class ActivityData {
  final String userId;
  final String userName;
  final String action;
  final DateTime timestamp;
  final Map<String, dynamic> details;

  const ActivityData({
    required this.userId,
    required this.userName,
    required this.action,
    required this.timestamp,
    this.details = const {},
  });

  factory ActivityData.fromMap(Map<String, dynamic> map) {
    return ActivityData(
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      action: map['action'] ?? '',
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
      details: map['details'] ?? {},
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'action': action,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'details': details,
    };
  }
}
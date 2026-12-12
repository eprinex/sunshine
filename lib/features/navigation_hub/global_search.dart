import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';
import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';
import 'package:sunshine_life_hub/features/friends/models/friend_models.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_folder_item.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/services/support_ticket_service.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_folder_service.dart';
import 'package:sunshine_life_hub/features/work/models/task_item.dart';

enum GlobalSearchGroup {
  projects,
  folders,
  annotations,
  teams,
  friends,
  tasks,
  notes,
  games,
  settings,
  support,
  shares,
}

extension GlobalSearchGroupLabel on GlobalSearchGroup {
  String get label {
    switch (this) {
      case GlobalSearchGroup.projects:
        return 'Projeler';
      case GlobalSearchGroup.folders:
        return 'Klasörler';
      case GlobalSearchGroup.annotations:
        return 'Ölçüm / not başlıkları';
      case GlobalSearchGroup.teams:
        return 'Takımlar';
      case GlobalSearchGroup.friends:
        return 'Arkadaşlar';
      case GlobalSearchGroup.tasks:
        return 'Görevler';
      case GlobalSearchGroup.notes:
        return 'Notlar';
      case GlobalSearchGroup.games:
        return 'Oyunlar';
      case GlobalSearchGroup.settings:
        return 'Ayarlar';
      case GlobalSearchGroup.support:
        return 'Destek';
      case GlobalSearchGroup.shares:
        return 'Paylaşımlar';
    }
  }

  IconData get icon {
    switch (this) {
      case GlobalSearchGroup.projects:
        return Icons.photo_library_rounded;
      case GlobalSearchGroup.folders:
        return Icons.folder_rounded;
      case GlobalSearchGroup.annotations:
        return Icons.straighten_rounded;
      case GlobalSearchGroup.teams:
        return Icons.groups_rounded;
      case GlobalSearchGroup.friends:
        return Icons.people_alt_rounded;
      case GlobalSearchGroup.tasks:
        return Icons.task_alt_rounded;
      case GlobalSearchGroup.notes:
        return Icons.sticky_note_2_rounded;
      case GlobalSearchGroup.games:
        return Icons.sports_esports_rounded;
      case GlobalSearchGroup.settings:
        return Icons.settings_rounded;
      case GlobalSearchGroup.support:
        return Icons.support_agent_rounded;
      case GlobalSearchGroup.shares:
        return Icons.share_rounded;
    }
  }
}

class GlobalSearchHit {
  final GlobalSearchGroup group;
  final String title;
  final String? subtitle;
  final String route;
  final Object? extra;

  const GlobalSearchHit({
    required this.group,
    required this.title,
    this.subtitle,
    required this.route,
    this.extra,
  });
}

class GlobalSearchQuery {
  final String query;
  final List<Team> teams;
  final List<FriendEntry> friends;
  final List<TaskItem> tasks;
  final List<SupportTicket> tickets;

  const GlobalSearchQuery({
    required this.query,
    this.teams = const [],
    this.friends = const [],
    this.tasks = const [],
    this.tickets = const [],
  });
}

/// Hub global search — local + in-memory provider data, debounced by caller.
class GlobalSearchService {
  GlobalSearchService({
    FolderStorageService? folderService,
    AnnotationStorageService? annotationStorage,
  })  : _folders = folderService ?? FolderStorageService(),
        _annotations = annotationStorage ?? AnnotationStorageService();

  final FolderStorageService _folders;
  final AnnotationStorageService _annotations;
  final TeamFolderService _teamFolders = TeamFolderService();

  /// Takım öğeleri kısa süreli cache — her tuşta Firestore okumasın.
  final Map<String, (DateTime, List<TeamFolderItem>)> _teamItemsCache = {};
  static const _teamCacheTtl = Duration(seconds: 30);

  static const _settingsEntries = <(String, String, String)>[
    ('Yemek Listesi', 'Günün menüsü ve dışarı sipariş', '/meal-menu'),
    ('Ayarlar', 'Profil, tema, hesap', '/settings'),
    ('Yedekleme', 'Yedekleme ve senkronizasyon', '/backup'),
    ('Destek talebi', 'Yardım ve destek sohbeti', '/support'),
    ('Bildirimler', 'Uygulama bildirimleri', '/notifications'),
    ('Güncelleme kontrolü', 'Uygulama sürümü', '/update-check'),
    ('Hata bildir', 'Hata raporu gönder', '/error-report'),
    ('Profil', 'Hesap bilgileri', '/profile'),
  ];

  static const _gameEntries = <(String, String, String?)>[
    ('Çiz & Tahmin', 'Canlı çok oyunculu çizim', '/games/draw-guess'),
    ('Sayı Bulmacası', '15-puzzle klasiği', null),
    ('Hafıza Oyunu', 'Kartları eşleştir', null),
    ('Oyunlar', 'Tüm akıl oyunları', '/games'),
  ];

  Future<List<GlobalSearchHit>> search(GlobalSearchQuery input) async {
    final q = input.query.trim().toLowerCase();
    if (q.isEmpty) return const [];

    final hits = <GlobalSearchHit>[];

    // Folders + projects from folder tree
    try {
      final items = await _folders.loadAll();
      for (final item in items.values) {
        if (item.deletedAt != null) continue;
        if (!item.name.toLowerCase().contains(q)) continue;
        if (item.type == FolderItemType.folder) {
          hits.add(
            GlobalSearchHit(
              group: GlobalSearchGroup.folders,
              title: item.name,
              subtitle: 'Kişisel · Klasör',
              route: '/annotate',
              extra: {'folderId': item.id},
            ),
          );
        } else if (item.projectId != null) {
          hits.add(
            GlobalSearchHit(
              group: GlobalSearchGroup.projects,
              title: item.name,
              subtitle: 'Kişisel · ${_projectTypeLabel(item.type)}',
              route: '/annotate',
              extra: {'projectId': item.projectId, 'folderItemId': item.id},
            ),
          );
        }
      }
    } catch (_) {}

    // Annotation titles / labels (practical sample: recent projects)
    try {
      final projects = await _annotations.listProjects();
      for (final project in projects.take(40)) {
        final loaded = await _annotations.loadProject(project.id);
        if (loaded == null) continue;
        for (final a in loaded.annotations) {
          final name = (a.name ?? '').trim();
          final label = (a.label ?? '').trim();
          final desc = (a.description ?? '').trim();
          final blob = '$name $label $desc'.toLowerCase();
          if (blob.trim().isEmpty || !blob.contains(q)) continue;
          if (name == 'click to enter text' && !label.toLowerCase().contains(q)) {
            continue;
          }
          final title = name.isNotEmpty && name != 'click to enter text'
              ? name
              : (label.isNotEmpty ? label : desc);
          if (title.isEmpty) continue;
          hits.add(
            GlobalSearchHit(
              group: GlobalSearchGroup.annotations,
              title: title,
              subtitle: 'Kişisel · ${project.name}',
              route: '/annotate',
              extra: {'projectId': project.id},
            ),
          );
        }
      }
    } catch (_) {}

    // Takım klasörleri / projeleri — üyelik Firestore kurallarıyla zaten
    // sınırlı; isim + not + proje notu içinde ara.
    for (final team in input.teams) {
      List<TeamFolderItem> items;
      try {
        final cached = _teamItemsCache[team.id];
        if (cached != null &&
            DateTime.now().difference(cached.$1) < _teamCacheTtl) {
          items = cached.$2;
        } else {
          items = await _teamFolders.watchFolders(team.id).first;
          _teamItemsCache[team.id] = (DateTime.now(), items);
        }
      } catch (_) {
        continue;
      }
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final isCaptain = uid != null &&
          team.getRole(uid) == TeamRole.captain;
      for (final item in items) {
        if (item.isTrashed) continue;
        if (uid != null &&
            !item.canAccess(uid, isCaptain: isCaptain)) {
          continue;
        }
        final hay = '${item.name} ${item.note ?? ''} ${item.projectNote ?? ''}'
            .toLowerCase();
        if (!hay.contains(q)) continue;
        final isFolder = item.type == TeamFolderItemType.folder;
        hits.add(
          GlobalSearchHit(
            group: isFolder
                ? GlobalSearchGroup.folders
                : GlobalSearchGroup.projects,
            title: item.name,
            subtitle: 'Takım: ${team.name} · ${_teamItemTypeLabel(item.type)}',
            route: '/team-collaboration',
            extra: {'teamId': team.id, 'teamItemId': item.id},
          ),
        );
      }
    }

    for (final team in input.teams) {
      if (!team.name.toLowerCase().contains(q)) continue;
      hits.add(
        GlobalSearchHit(
          group: GlobalSearchGroup.teams,
          title: team.name,
          subtitle: '${team.members.length} üye',
          route: '/team-collaboration',
          extra: {'teamId': team.id},
        ),
      );
    }

    for (final f in input.friends) {
      final uname = f.username ?? '';
      if (!f.displayName.toLowerCase().contains(q) &&
          !uname.toLowerCase().contains(q)) {
        continue;
      }
      hits.add(
        GlobalSearchHit(
          group: GlobalSearchGroup.friends,
          title: f.displayName,
          subtitle: uname.isNotEmpty ? '@$uname' : 'Arkadaş',
          route: '/friends',
        ),
      );
    }

    for (final t in input.tasks) {
      final hay = '${t.title} ${t.description ?? ''} ${t.tags.join(' ')}'
          .toLowerCase();
      if (!hay.contains(q)) continue;
      hits.add(
        GlobalSearchHit(
          group: t.type == TaskType.todo
              ? GlobalSearchGroup.tasks
              : GlobalSearchGroup.notes,
          title: t.title,
          subtitle: t.description,
          route: '/work',
        ),
      );
    }

    for (final g in _gameEntries) {
      if (!g.$1.toLowerCase().contains(q) &&
          !g.$2.toLowerCase().contains(q)) {
        continue;
      }
      hits.add(
        GlobalSearchHit(
          group: GlobalSearchGroup.games,
          title: g.$1,
          subtitle: g.$2,
          route: g.$3 ?? '/games',
        ),
      );
    }

    for (final s in _settingsEntries) {
      if (!s.$1.toLowerCase().contains(q) &&
          !s.$2.toLowerCase().contains(q)) {
        continue;
      }
      hits.add(
        GlobalSearchHit(
          group: GlobalSearchGroup.settings,
          title: s.$1,
          subtitle: s.$2,
          route: s.$3,
        ),
      );
    }

    for (final ticket in input.tickets) {
      final hay =
          '${ticket.subject} ${ticket.message}'.toLowerCase();
      if (!hay.contains(q)) continue;
      hits.add(
        GlobalSearchHit(
          group: GlobalSearchGroup.support,
          title: ticket.subject,
          subtitle: ticket.statusLabel,
          route: '/support/ticket/${ticket.id}',
        ),
      );
    }

    try {
      final shares = await ProjectShareService.getIncomingShares().first;
      for (final share in shares) {
        if (!share.projectName.toLowerCase().contains(q) &&
            !share.fromUserName.toLowerCase().contains(q)) {
          continue;
        }
        hits.add(
          GlobalSearchHit(
            group: GlobalSearchGroup.shares,
            title: share.projectName,
            subtitle: 'Gönderen: ${share.fromUserName}',
            route: '/incoming-shares',
          ),
        );
      }
    } catch (_) {}

    // Cap per group to keep UI light
    final byGroup = <GlobalSearchGroup, List<GlobalSearchHit>>{};
    for (final h in hits) {
      final list = byGroup.putIfAbsent(h.group, () => []);
      if (list.length < 12) list.add(h);
    }

    final ordered = <GlobalSearchHit>[];
    for (final g in GlobalSearchGroup.values) {
      ordered.addAll(byGroup[g] ?? const []);
    }
    return ordered;
  }

  String _teamItemTypeLabel(TeamFolderItemType type) {
    switch (type) {
      case TeamFolderItemType.folder:
        return 'Klasör';
      case TeamFolderItemType.image:
        return 'Görsel';
      case TeamFolderItemType.canvas:
        return 'Tuval';
      case TeamFolderItemType.canvas3d:
        return '3D Tuval';
      case TeamFolderItemType.pdf:
        return 'PDF';
    }
  }

  String _projectTypeLabel(FolderItemType type) {
    switch (type) {
      case FolderItemType.folder:
        return 'Klasör';
      case FolderItemType.canvas:
        return 'Tuval';
      case FolderItemType.pdf:
        return 'PDF';
      case FolderItemType.image:
        return 'Görsel';
    }
  }
}

import 'dart:math';

enum DrawGuessRoomStatus { lobby, playing, roundEnd, finished }

class DrawGuessSettings {
  final int maxPlayers;
  final int roundSeconds;
  final String category;
  final bool isPublic;
  /// How many times each player draws during one game (1–4).
  final int roundsPerPlayer;

  const DrawGuessSettings({
    this.maxPlayers = 5,
    this.roundSeconds = 90,
    this.category = 'genel',
    this.isPublic = true,
    this.roundsPerPlayer = 1,
  });

  Map<String, dynamic> toMap() => {
        'maxPlayers': maxPlayers,
        'roundSeconds': roundSeconds,
        'category': category,
        'isPublic': isPublic,
        'roundsPerPlayer': roundsPerPlayer,
      };

  factory DrawGuessSettings.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const DrawGuessSettings();
    return DrawGuessSettings(
      maxPlayers: (m['maxPlayers'] as num?)?.toInt() ?? 5,
      roundSeconds: (m['roundSeconds'] as num?)?.toInt() ?? 90,
      category: m['category'] as String? ?? 'genel',
      isPublic: m['isPublic'] as bool? ?? true,
      roundsPerPlayer: ((m['roundsPerPlayer'] as num?)?.toInt() ?? 1).clamp(1, 4),
    );
  }

  DrawGuessSettings copyWith({
    int? maxPlayers,
    int? roundSeconds,
    String? category,
    bool? isPublic,
    int? roundsPerPlayer,
  }) {
    return DrawGuessSettings(
      maxPlayers: maxPlayers ?? this.maxPlayers,
      roundSeconds: roundSeconds ?? this.roundSeconds,
      category: category ?? this.category,
      isPublic: isPublic ?? this.isPublic,
      roundsPerPlayer: roundsPerPlayer ?? this.roundsPerPlayer,
    );
  }
}

class DrawGuessPlayer {
  final String uid;
  final String displayName;
  final String? photoUrl;
  final int score;
  final int drawOrder;
  final bool ready;
  final int joinedAt;

  const DrawGuessPlayer({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    this.score = 0,
    this.drawOrder = 0,
    this.ready = false,
    this.joinedAt = 0,
  });

  factory DrawGuessPlayer.fromMap(String uid, Map<dynamic, dynamic> m) {
    return DrawGuessPlayer(
      uid: uid,
      displayName: m['displayName'] as String? ?? '',
      photoUrl: m['photoUrl'] as String?,
      score: (m['score'] as num?)?.toInt() ?? 0,
      drawOrder: (m['drawOrder'] as num?)?.toInt() ?? 0,
      ready: m['ready'] as bool? ?? false,
      joinedAt: (m['joinedAt'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'displayName': displayName,
        'photoUrl': photoUrl,
        'score': score,
        'drawOrder': drawOrder,
        'ready': ready,
        'joinedAt': joinedAt,
      };
}

class DrawGuessRound {
  final int index;
  final String drawerUid;
  final String? word;
  final int endsAt;
  final String phase; // drawing | revealing

  const DrawGuessRound({
    required this.index,
    required this.drawerUid,
    this.word,
    required this.endsAt,
    this.phase = 'drawing',
  });

  factory DrawGuessRound.fromMap(Map<dynamic, dynamic>? m) {
    if (m == null) {
      return const DrawGuessRound(index: 0, drawerUid: '', endsAt: 0);
    }
    return DrawGuessRound(
      index: (m['index'] as num?)?.toInt() ?? 0,
      drawerUid: m['drawerUid'] as String? ?? '',
      word: m['word'] as String?,
      endsAt: (m['endsAt'] as num?)?.toInt() ?? 0,
      phase: m['phase'] as String? ?? 'drawing',
    );
  }
}

class DrawGuessStroke {
  final String id;
  final String uid;
  final List<OffsetPoint> points;
  final int color;
  final double width;
  final bool erase;
  /// solid, marker, ink, highlighter, pencil, dashed
  final String style;

  const DrawGuessStroke({
    required this.id,
    required this.uid,
    required this.points,
    required this.color,
    required this.width,
    this.erase = false,
    this.style = 'solid',
  });

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'points': points.map((p) => {'x': p.x, 'y': p.y}).toList(),
        'color': color,
        'width': width,
        'erase': erase,
        'style': style,
      };

  factory DrawGuessStroke.fromMap(String id, Map<dynamic, dynamic> m) {
    final raw = m['points'];
    final pts = <OffsetPoint>[];
    if (raw is List) {
      for (final p in raw) {
        if (p is Map) {
          pts.add(OffsetPoint(
            (p['x'] as num?)?.toDouble() ?? 0,
            (p['y'] as num?)?.toDouble() ?? 0,
          ));
        }
      }
    }
    return DrawGuessStroke(
      id: id,
      uid: m['uid'] as String? ?? '',
      points: pts,
      color: (m['color'] as num?)?.toInt() ?? 0xFF000000,
      width: (m['width'] as num?)?.toDouble() ?? 4,
      erase: m['erase'] as bool? ?? false,
      style: m['style'] as String? ?? 'solid',
    );
  }
}

class OffsetPoint {
  final double x;
  final double y;
  const OffsetPoint(this.x, this.y);
}

class DrawGuessChatMessage {
  final String id;
  final String uid;
  final String displayName;
  final String text;
  final String type; // chat | system | correct
  final int at;

  const DrawGuessChatMessage({
    required this.id,
    required this.uid,
    required this.displayName,
    required this.text,
    required this.type,
    required this.at,
  });

  factory DrawGuessChatMessage.fromMap(String id, Map<dynamic, dynamic> m) {
    return DrawGuessChatMessage(
      id: id,
      uid: m['uid'] as String? ?? '',
      displayName: m['displayName'] as String? ?? '',
      text: m['text'] as String? ?? '',
      type: m['type'] as String? ?? 'chat',
      at: (m['at'] as num?)?.toInt() ?? 0,
    );
  }
}

class DrawGuessRoom {
  final String roomId;
  final String hostUid;
  final DrawGuessRoomStatus status;
  final DrawGuessSettings settings;
  final Map<String, DrawGuessPlayer> players;
  final DrawGuessRound? round;
  final List<String> drawOrder;
  final List<String> guessedThisRound;

  const DrawGuessRoom({
    required this.roomId,
    required this.hostUid,
    required this.status,
    required this.settings,
    required this.players,
    this.round,
    this.drawOrder = const [],
    this.guessedThisRound = const [],
  });

  int get playerCount => players.length;

  bool get canStart =>
      status == DrawGuessRoomStatus.lobby && playerCount >= 2;

  List<DrawGuessPlayer> get sortedByDrawOrder {
    final list = players.values.toList()
      ..sort((a, b) => a.drawOrder.compareTo(b.drawOrder));
    return list;
  }

  List<DrawGuessPlayer> get sortedByScore {
    final list = players.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    return list;
  }

  factory DrawGuessRoom.fromRtdb(String roomId, Map<dynamic, dynamic> data) {
    final meta = data['meta'] as Map<dynamic, dynamic>? ?? {};
    final settings = DrawGuessSettings.fromMap(
      Map<String, dynamic>.from(
        (meta['settings'] as Map?)?.map((k, v) => MapEntry('$k', v)) ?? {},
      ),
    );
    final statusRaw = meta['status'] as String? ?? 'lobby';
    final status = DrawGuessRoomStatus.values.firstWhere(
      (e) => e.name == statusRaw,
      orElse: () => DrawGuessRoomStatus.lobby,
    );

    final playersRaw = data['players'] as Map<dynamic, dynamic>? ?? {};
    final players = <String, DrawGuessPlayer>{};
    playersRaw.forEach((k, v) {
      if (v is Map) {
        players['$k'] = DrawGuessPlayer.fromMap('$k', v);
      }
    });

    final orderRaw = data['drawOrder'];
    final drawOrder = <String>[];
    if (orderRaw is List) {
      for (final o in orderRaw) {
        drawOrder.add('$o');
      }
    }

    final guessedRaw = data['guessedThisRound'];
    final guessed = <String>[];
    if (guessedRaw is List) {
      for (final g in guessedRaw) {
        guessed.add('$g');
      }
    }

    return DrawGuessRoom(
      roomId: roomId,
      hostUid: meta['hostUid'] as String? ?? '',
      status: status,
      settings: settings,
      players: players,
      round: DrawGuessRound.fromMap(data['round'] as Map<dynamic, dynamic>?),
      drawOrder: drawOrder,
      guessedThisRound: guessed,
    );
  }
}

String generateRoomCode({int length = 6}) {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = Random.secure();
  return List.generate(length, (_) => chars[r.nextInt(chars.length)]).join();
}

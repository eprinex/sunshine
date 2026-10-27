import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart' hide Transaction;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:sunshine_life_hub/features/annotate/config/firebase_schema.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/models/draw_guess_models.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/services/draw_guess_score_service.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/services/draw_guess_word_bank.dart';

class DrawGuessRoomService {
  final FirebaseFirestore _fs = FirebaseFirestore.instance;
  final FirebaseDatabase _rtdb = firebaseRtdb;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  DatabaseReference _roomRef(String roomId) =>
      _rtdb.ref('gameRooms/$roomId');

  CollectionReference<Map<String, dynamic>> get _roomsFs =>
      _fs.collection('game_rooms');

  User get _requireUser {
    final u = _auth.currentUser;
    if (u == null) throw StateError('Giriş yapılmamış');
    return u;
  }

  Stream<DrawGuessRoom?> watchRoom(String roomId) {
    return _roomRef(roomId).onValue.map((event) {
      final raw = event.snapshot.value;
      if (raw == null || raw is! Map) return null;
      return DrawGuessRoom.fromRtdb(roomId, raw);
    });
  }

  Stream<List<DrawGuessStroke>> watchStrokes(String roomId) {
    return _roomRef(roomId).child('strokes').onValue.map((event) {
      final raw = event.snapshot.value;
      if (raw == null || raw is! Map) return <DrawGuessStroke>[];
      final list = <DrawGuessStroke>[];
      raw.forEach((k, v) {
        if (v is Map) list.add(DrawGuessStroke.fromMap('$k', v));
      });
      list.sort((a, b) => a.id.compareTo(b.id));
      return list;
    });
  }

  Stream<List<DrawGuessChatMessage>> watchChat(String roomId) {
    return _roomRef(roomId).child('chat').onValue.map((event) {
      final raw = event.snapshot.value;
      if (raw == null || raw is! Map) return <DrawGuessChatMessage>[];
      final list = <DrawGuessChatMessage>[];
      raw.forEach((k, v) {
        if (v is Map) list.add(DrawGuessChatMessage.fromMap('$k', v));
      });
      list.sort((a, b) => a.at.compareTo(b.at));
      return list;
    });
  }

  Future<String> createRoom(DrawGuessSettings settings) async {
    final user = _requireUser;
    final roomId = generateRoomCode();
    final now = DateTime.now().millisecondsSinceEpoch;
    final player = DrawGuessPlayer(
      uid: user.uid,
      displayName: user.displayName ?? 'Oyuncu',
      photoUrl: user.photoURL,
      joinedAt: now,
      drawOrder: 0,
    );

    await _roomRef(roomId).set({
      'meta': {
        'hostUid': user.uid,
        'status': DrawGuessRoomStatus.lobby.name,
        'settings': settings.toMap(),
        'createdAt': now,
      },
      'players': {user.uid: player.toMap()},
      'drawOrder': [user.uid],
      'guessedThisRound': [],
      'strokes': {},
      'chat': {},
    });

    await _roomsFs.doc(roomId).set({
      'roomId': roomId,
      'hostUid': user.uid,
      'status': DrawGuessRoomStatus.lobby.name,
      'isPublic': settings.isPublic,
      'maxPlayers': settings.maxPlayers,
      'playerCount': 1,
      'playerIds': [user.uid],
      'category': settings.category,
      'roundSeconds': settings.roundSeconds,
      'roundsPerPlayer': settings.roundsPerPlayer,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return roomId;
  }

  Future<void> joinRoom(String roomId) async {
    final user = _requireUser;
    final ref = _roomRef(roomId);
    final snap = await ref.get();
    if (!snap.exists || snap.value is! Map) {
      throw StateError('Oda bulunamadı');
    }
    final room = DrawGuessRoom.fromRtdb(roomId, snap.value as Map);
    if (room.status != DrawGuessRoomStatus.lobby) {
      throw StateError('Oyun zaten başlamış');
    }
    if (room.players.containsKey(user.uid)) return;
    if (room.playerCount >= room.settings.maxPlayers) {
      throw StateError('Oda dolu');
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    final player = DrawGuessPlayer(
      uid: user.uid,
      displayName: user.displayName ?? 'Oyuncu',
      photoUrl: user.photoURL,
      joinedAt: now,
      drawOrder: room.playerCount,
    );

    await ref.child('players/${user.uid}').set(player.toMap());
    final newOrder = [...room.drawOrder, user.uid];
    await ref.child('drawOrder').set(newOrder);

    await _roomsFs.doc(roomId).update({
      'playerCount': FieldValue.increment(1),
      'playerIds': FieldValue.arrayUnion([user.uid]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Rastgele açık lobby: kapasite eşleşmesi zorunlu değil.
  Future<String> findRandomOpenRoom() async {
    final user = _requireUser;
    final snap = await _roomsFs
        .where('status', isEqualTo: DrawGuessRoomStatus.lobby.name)
        .where('isPublic', isEqualTo: true)
        .limit(40)
        .get();

    final candidates = snap.docs.where((d) {
      final data = d.data();
      final count = (data['playerCount'] as num?)?.toInt() ?? 0;
      final max = (data['maxPlayers'] as num?)?.toInt() ?? 10;
      final ids = (data['playerIds'] as List?)?.map((e) => '$e').toSet() ?? {};
      if (ids.contains(user.uid)) return false;
      return count < max;
    }).toList();

    if (candidates.isEmpty) {
      throw StateError('Açık oda bulunamadı. Kendin bir oda kurabilirsin.');
    }

    candidates.shuffle(Random());
    final roomId = candidates.first.id;
    await joinRoom(roomId);
    return roomId;
  }

  Future<void> leaveRoom(String roomId) async {
    final user = _requireUser;
    final ref = _roomRef(roomId);
    final snap = await ref.get();
    if (!snap.exists || snap.value is! Map) return;
    final room = DrawGuessRoom.fromRtdb(roomId, snap.value as Map);
    if (!room.players.containsKey(user.uid)) return;

    await ref.child('players/${user.uid}').remove();
    final newOrder = room.drawOrder.where((id) => id != user.uid).toList();
    await ref.child('drawOrder').set(newOrder);

    final remaining = room.playerCount - 1;
    if (remaining <= 0) {
      await ref.remove();
      await _roomsFs.doc(roomId).delete();
      return;
    }

    String hostUid = room.hostUid;
    if (hostUid == user.uid && newOrder.isNotEmpty) {
      hostUid = newOrder.first;
      await ref.child('meta/hostUid').set(hostUid);
    }

    await _roomsFs.doc(roomId).update({
      'playerCount': remaining,
      'playerIds': FieldValue.arrayRemove([user.uid]),
      'hostUid': hostUid,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateSettings(String roomId, DrawGuessSettings settings) async {
    final user = _requireUser;
    final ref = _roomRef(roomId);
    final snap = await ref.get();
    if (!snap.exists || snap.value is! Map) return;
    final room = DrawGuessRoom.fromRtdb(roomId, snap.value as Map);
    if (room.hostUid != user.uid) {
      throw StateError('Sadece oda kurucusu ayarları değiştirebilir');
    }
    if (room.status != DrawGuessRoomStatus.lobby) {
      throw StateError('Oyun başladıktan sonra kapasite değiştirilemez');
    }
    await ref.child('meta/settings').set(settings.toMap());
    await _roomsFs.doc(roomId).update({
      'maxPlayers': settings.maxPlayers,
      'isPublic': settings.isPublic,
      'category': settings.category,
      'roundSeconds': settings.roundSeconds,
      'roundsPerPlayer': settings.roundsPerPlayer,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Host dolmadan başlatabilir (min 2 oyuncu).
  Future<void> startGame(String roomId) async {
    final user = _requireUser;
    final ref = _roomRef(roomId);
    final snap = await ref.get();
    if (!snap.exists || snap.value is! Map) {
      throw StateError('Oda bulunamadı');
    }
    final room = DrawGuessRoom.fromRtdb(roomId, snap.value as Map);
    if (room.hostUid != user.uid) {
      throw StateError('Sadece oda kurucusu başlatabilir');
    }
    if (room.playerCount < 2) {
      throw StateError('En az 2 oyuncu gerekli');
    }

    final baseOrder = List<String>.from(room.drawOrder);
    if (baseOrder.isEmpty) {
      baseOrder.addAll(room.players.keys);
    }
    // Expand so each player draws `roundsPerPlayer` times.
    final rounds = room.settings.roundsPerPlayer.clamp(1, 4);
    final order = <String>[
      for (var r = 0; r < rounds; r++) ...baseOrder,
    ];
    // drawOrder indekslerini sabitle
    final updates = <String, dynamic>{};
    for (var i = 0; i < baseOrder.length; i++) {
      updates['players/${baseOrder[i]}/drawOrder'] = i;
    }
    updates['drawOrder'] = order;
    updates['meta/status'] = DrawGuessRoomStatus.playing.name;
    await ref.update(updates);

    await _roomsFs.doc(roomId).update({
      'status': DrawGuessRoomStatus.playing.name,
      'playerCount': baseOrder.length,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await _beginRound(roomId, roundIndex: 0, drawOrder: order, settings: room.settings);
  }

  Future<void> _beginRound(
    String roomId, {
    required int roundIndex,
    required List<String> drawOrder,
    required DrawGuessSettings settings,
  }) async {
    if (roundIndex >= drawOrder.length) {
      await _finishGame(roomId);
      return;
    }
    final drawerUid = drawOrder[roundIndex];
    final usedSnap = await _roomRef(roomId).child('usedWords').get();
    final exclude = <String>{};
    final rawUsed = usedSnap.value;
    if (rawUsed is List) {
      for (final w in rawUsed) {
        exclude.add('$w');
      }
    } else if (rawUsed is Map) {
      for (final w in rawUsed.values) {
        exclude.add('$w');
      }
    }
    final word = DrawGuessWordBank.pick(settings.category, exclude: exclude);
    final endsAt = DateTime.now().millisecondsSinceEpoch +
        settings.roundSeconds * 1000;

    await _roomRef(roomId).update({
      'meta/status': DrawGuessRoomStatus.playing.name,
      'round': {
        'index': roundIndex,
        'drawerUid': drawerUid,
        'word': word,
        'endsAt': endsAt,
        'phase': 'drawing',
      },
      'usedWords': [...exclude, word],
      'guessedThisRound': [],
      'strokes': {},
    });
  }

  Future<void> _finishGame(String roomId) async {
    await _roomRef(roomId).update({
      'meta/status': DrawGuessRoomStatus.finished.name,
      'round/phase': 'revealing',
    });
    await _roomsFs.doc(roomId).update({
      'status': DrawGuessRoomStatus.finished.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await _persistScores(roomId);
  }

  Future<void> _persistScores(String roomId) async {
    final snap = await _roomRef(roomId).get();
    if (!snap.exists || snap.value is! Map) return;
    final room = DrawGuessRoom.fromRtdb(roomId, snap.value as Map);
    final monthKey = DrawGuessScoreService.currentMonthKey();
    final batch = _fs.batch();
    for (final p in room.players.values) {
      if (p.score <= 0) continue;
      // Aylık global sıralama
      final monthlyRef = _fs
          .collection('game_scores')
          .doc('draw_guess')
          .collection('months')
          .doc(monthKey)
          .collection('entries')
          .doc(p.uid);
      batch.set(
        monthlyRef,
        {
          'uid': p.uid,
          'displayName': p.displayName,
          'photoUrl': p.photoUrl,
          'score': FieldValue.increment(p.score),
          'gamesPlayed': FieldValue.increment(1),
          'lastScore': p.score,
          'monthKey': monthKey,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      // Ömür boyu arşiv (opsiyonel)
      final lifetimeRef = _fs
          .collection('game_scores')
          .doc('draw_guess')
          .collection('entries')
          .doc(p.uid);
      batch.set(
        lifetimeRef,
        {
          'uid': p.uid,
          'displayName': p.displayName,
          'photoUrl': p.photoUrl,
          'totalScore': FieldValue.increment(p.score),
          'gamesPlayed': FieldValue.increment(1),
          'lastScore': p.score,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }

  Future<void> clearStrokes(String roomId) async {
    await _roomRef(roomId).child('strokes').remove();
  }

  Future<void> undoLastStroke(String roomId, String drawerUid) async {
    final snap = await _roomRef(roomId).child('strokes').get();
    if (!snap.exists || snap.value is! Map) return;
    final map = Map<dynamic, dynamic>.from(snap.value as Map);
    String? lastKey;
    for (final e in map.entries) {
      final v = e.value;
      if (v is Map && '${v['uid']}' == drawerUid) {
        lastKey = '${e.key}';
      }
    }
    if (lastKey != null) {
      await _roomRef(roomId).child('strokes/$lastKey').remove();
    }
  }

  /// Sadece bir istemci tur bitişini sahiplenir (race önleme).
  Future<bool> tryClaimRoundEnd(String roomId) async {
    final statusRef = _roomRef(roomId).child('meta/status');
    final result = await statusRef.runTransaction((current) {
      if (current == null || current == DrawGuessRoomStatus.playing.name) {
        return Transaction.success(DrawGuessRoomStatus.roundEnd.name);
      }
      return Transaction.abort();
    });
    return result.committed;
  }

  Future<void> endRoundAndAdvance(String roomId) async {
    final claimed = await tryClaimRoundEnd(roomId);
    if (!claimed) return;

    final snap = await _roomRef(roomId).get();
    if (!snap.exists || snap.value is! Map) return;
    final room = DrawGuessRoom.fromRtdb(roomId, snap.value as Map);

    final word = room.round?.word;
    if (word != null) {
      await _roomRef(roomId).child('chat').push().set({
        'uid': 'system',
        'displayName': 'Sistem',
        'text': 'Tur bitti! Kelime: $word',
        'type': 'system',
        'at': DateTime.now().millisecondsSinceEpoch,
      });
      await _roomRef(roomId).child('round/phase').set('revealing');
    }

    // Ara ekran süresi (tüm istemciler roundEnd görür)
    await Future<void>.delayed(const Duration(milliseconds: 2800));

    final next = (room.round?.index ?? 0) + 1;
    if (next >= room.drawOrder.length) {
      await _finishGame(roomId);
      return;
    }
    await _beginRound(
      roomId,
      roundIndex: next,
      drawOrder: room.drawOrder,
      settings: room.settings,
    );
  }

  Future<void> inviteFriendsToRoom({
    required String roomId,
    required List<String> friendUids,
  }) async {
    final user = _requireUser;
    if (friendUids.isEmpty) return;
    final batch = _fs.batch();
    for (final toUid in friendUids) {
      final ref = _fs.collection('game_invites').doc();
      batch.set(ref, {
        'fromUid': user.uid,
        'toUid': toUid,
        'roomId': roomId,
        'gameId': 'draw_guess',
        'fromDisplayName': user.displayName ?? 'Birisi',
        'fromPhotoUrl': user.photoURL,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<void> addStroke(String roomId, DrawGuessStroke stroke) async {
    await _roomRef(roomId).child('strokes').push().set(stroke.toMap());
  }

  Future<String?> sendChat({
    required String roomId,
    required String text,
  }) async {
    final user = _requireUser;
    final snap = await _roomRef(roomId).get();
    if (!snap.exists || snap.value is! Map) return 'Oda yok';
    final room = DrawGuessRoom.fromRtdb(roomId, snap.value as Map);
    final round = room.round;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 'Boş mesaj';

    final isDrawer = round != null && round.drawerUid == user.uid;
    final word = round?.word;

    if (isDrawer && word != null) {
      if (DrawGuessWordBank.containsSecretWord(trimmed, word)) {
        return 'Çizen kişi kelimeyi yazamaz';
      }
    }

    // Doğru tahmin (çizen hariç)
    if (!isDrawer &&
        word != null &&
        room.status == DrawGuessRoomStatus.playing &&
        DrawGuessWordBank.matchesGuess(trimmed, word)) {
      if (room.guessedThisRound.contains(user.uid)) {
        return null;
      }
      await _registerCorrectGuess(roomId, room, user.uid);
      return null;
    }

    final player = room.players[user.uid];
    await _roomRef(roomId).child('chat').push().set({
      'uid': user.uid,
      'displayName': player?.displayName ?? user.displayName ?? '',
      'text': trimmed,
      'type': 'chat',
      'at': DateTime.now().millisecondsSinceEpoch,
    });
    return null;
  }

  Future<void> _registerCorrectGuess(
    String roomId,
    DrawGuessRoom room,
    String guesserUid,
  ) async {
    final round = room.round!;
    final now = DateTime.now().millisecondsSinceEpoch;
    final remainingMs = (round.endsAt - now).clamp(0, 1 << 30);
    final totalMs = room.settings.roundSeconds * 1000;
    final earlyBonus = ((remainingMs / totalMs) * 50).round();
    final guessPoints = 100 + earlyBonus;
    const drawerPoints = 50;

    final guesser = room.players[guesserUid];
    final drawer = room.players[round.drawerUid];
    final ref = _roomRef(roomId);

    await ref.child('chat').push().set({
      'uid': 'system',
      'displayName': 'Sistem',
      'text': '${guesser?.displayName ?? 'Birisi'} doğru bildi!',
      'type': 'correct',
      'at': now,
    });

    final guessed = [...room.guessedThisRound, guesserUid];
    await ref.child('guessedThisRound').set(guessed);

    if (guesser != null) {
      await ref.child('players/$guesserUid/score').set(guesser.score + guessPoints);
    }
    if (drawer != null && drawer.uid != guesserUid) {
      await ref
          .child('players/${drawer.uid}/score')
          .set(drawer.score + drawerPoints);
    }

    // Herkes bildiyse (çizen hariç) tur bitsin
    final guessersNeeded = room.playerCount - 1;
    if (guessed.length >= guessersNeeded) {
      await endRoundAndAdvance(roomId);
    }
  }

  Future<void> tickRoundIfExpired(String roomId) async {
    final snap = await _roomRef(roomId).get();
    if (!snap.exists || snap.value is! Map) return;
    final room = DrawGuessRoom.fromRtdb(roomId, snap.value as Map);
    if (room.status != DrawGuessRoomStatus.playing) return;
    final endsAt = room.round?.endsAt ?? 0;
    if (endsAt <= 0) return;
    if (DateTime.now().millisecondsSinceEpoch >= endsAt) {
      await endRoundAndAdvance(roomId);
    }
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';

class GameScoreEntry {
  final String uid;
  final String displayName;
  final String? photoUrl;
  final int score;

  const GameScoreEntry({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    required this.score,
  });

  factory GameScoreEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return GameScoreEntry(
      uid: doc.id,
      displayName: d['displayName'] as String? ?? '',
      photoUrl: d['photoUrl'] as String?,
      score: (d['score'] as num?)?.toInt() ?? 0,
    );
  }
}

class DrawGuessScoreService {
  final FirebaseFirestore _fs = FirebaseFirestore.instance;

  /// Örn. 2026-07 — aylık skor anahtarı
  static String currentMonthKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    final m = d.month.toString().padLeft(2, '0');
    return '${d.year}-$m';
  }

  CollectionReference<Map<String, dynamic>> monthlyEntries([String? monthKey]) {
    final key = monthKey ?? currentMonthKey();
    return _fs
        .collection('game_scores')
        .doc('draw_guess')
        .collection('months')
        .doc(key)
        .collection('entries');
  }

  /// Uygulamadaki herkes — bu ayın global Top 3
  Future<List<GameScoreEntry>> loadGlobalMonthlyTop({int limit = 3}) async {
    try {
      final snap = await monthlyEntries()
          .orderBy('score', descending: true)
          .limit(limit)
          .get();
      return snap.docs
          .map(GameScoreEntry.fromDoc)
          .where((e) => e.score > 0)
          .toList();
    } catch (_) {
      // Index henüz yoksa veya boş: güvenli fallback
      final snap = await monthlyEntries().limit(50).get();
      final list = snap.docs
          .map(GameScoreEntry.fromDoc)
          .where((e) => e.score > 0)
          .toList()
        ..sort((a, b) => b.score.compareTo(a.score));
      return list.take(limit).toList();
    }
  }

  static Future<void> addMonthlyScore({
    required FirebaseFirestore fs,
    required String uid,
    required String displayName,
    String? photoUrl,
    required int delta,
  }) async {
    if (delta <= 0) return;
    final key = currentMonthKey();
    final ref = fs
        .collection('game_scores')
        .doc('draw_guess')
        .collection('months')
        .doc(key)
        .collection('entries')
        .doc(uid);
    await ref.set(
      {
        'uid': uid,
        'displayName': displayName,
        'photoUrl': photoUrl,
        'score': FieldValue.increment(delta),
        'gamesPlayed': FieldValue.increment(1),
        'lastScore': delta,
        'monthKey': key,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }
}

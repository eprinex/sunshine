import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/services/draw_guess_score_service.dart';

class DrawGuessLeaderboardCard extends StatefulWidget {
  const DrawGuessLeaderboardCard({super.key});

  @override
  State<DrawGuessLeaderboardCard> createState() =>
      _DrawGuessLeaderboardCardState();
}

class _DrawGuessLeaderboardCardState extends State<DrawGuessLeaderboardCard> {
  final _service = DrawGuessScoreService();
  late Future<List<GameScoreEntry>> _future;

  @override
  void initState() {
    super.initState();
    _future = _service.loadGlobalMonthlyTop();
  }

  @override
  Widget build(BuildContext context) {
    final month = DrawGuessScoreService.currentMonthKey();
    return FutureBuilder<List<GameScoreEntry>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        final list = snap.data ?? [];
        if (list.isEmpty) {
          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withValues(alpha: 0.55),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Çiz & Tahmin — Aylık Top 3 ($month)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Henüz bu ay skor yok. Oyna, global sıralamaya gir!',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
              ],
            ),
          );
        }
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.55),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Çiz & Tahmin — Aylık Top 3 ($month)',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tüm oyuncular · her ay sıfırlanır',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < list.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${i + 1}.',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: i == 0
                                ? const Color(0xFFD97706)
                                : i == 1
                                    ? const Color(0xFF64748B)
                                    : const Color(0xFFB45309),
                          ),
                        ),
                      ),
                      if (list[i].photoUrl != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: CircleAvatar(
                            radius: 12,
                            backgroundImage: NetworkImage(list[i].photoUrl!),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          list[i].displayName.isEmpty
                              ? 'Oyuncu'
                              : list[i].displayName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        '${list[i].score}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

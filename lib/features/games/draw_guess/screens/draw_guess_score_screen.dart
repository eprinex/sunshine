import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/draw_guess_nav.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/models/draw_guess_models.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/services/draw_guess_room_service.dart';

class DrawGuessScoreScreen extends StatelessWidget {
  final String roomId;

  const DrawGuessScoreScreen({super.key, required this.roomId});

  @override
  Widget build(BuildContext context) {
    final service = DrawGuessRoomService();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        DrawGuessNav.toEntry(context);
      },
      child: StreamBuilder<DrawGuessRoom?>(
        stream: service.watchRoom(roomId),
        builder: (context, snap) {
          final room = snap.data;
          final players = room?.sortedByScore ?? [];
          final winner = players.isNotEmpty ? players.first : null;

          return Scaffold(
            body: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF312E81), Color(0xFF0F172A)],
                ),
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: IconButton(
                          onPressed: () => DrawGuessNav.toEntry(context),
                          icon: const Icon(Icons.arrow_back,
                              color: Colors.white),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Oyun bitti!',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        winner == null
                            ? 'Skorlar yükleniyor…'
                            : 'Kazanan: ${winner.displayName}',
                        style: const TextStyle(
                          color: Color(0xFFFDE68A),
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Expanded(
                        child: ListView.builder(
                          itemCount: players.length,
                          itemBuilder: (_, i) {
                            final p = players[i];
                            final medal = '${i + 1}';
                            return Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(14),
                                border: i < 3
                                    ? Border.all(
                                        color: const Color(0xFFFBBF24)
                                            .withValues(alpha: 0.5),
                                      )
                                    : null,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 36,
                                    child: Text(
                                      medal,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 18,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      p.displayName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${p.score} puan',
                                    style: const TextStyle(
                                      color: Color(0xFFA5B4FC),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      FilledButton(
                        onPressed: () => DrawGuessNav.toEntry(context),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          backgroundColor: const Color(0xFFFBBF24),
                          foregroundColor: const Color(0xFF1E1B4B),
                        ),
                        child: const Text('Devam et'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => DrawGuessNav.toGames(context),
                        child: const Text(
                          'Oyunlara dön',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

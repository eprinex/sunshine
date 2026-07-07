import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/games/game_2048.dart';
import 'package:sunshine_life_hub/features/games/memory_game.dart';
import 'package:sunshine_life_hub/features/games/number_puzzle_game.dart';

class GamesPlaceholderScreen extends StatelessWidget {
  const GamesPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final games = [
      (
        name: 'Sayı Bulmacası',
        icon: Icons.grid_on,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NumberPuzzleGame()),
        ),
      ),
      (
        name: '2048',
        icon: Icons.apps,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const Game2048()),
        ),
      ),
      (
        name: 'Hafıza',
        icon: Icons.psychology,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MemoryGame()),
        ),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Oyunlar')),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 1.1,
        ),
        itemCount: games.length,
        itemBuilder: (context, i) {
          final g = games[i];
          final name = g.name;
          final icon = g.icon;
          final onTap = g.onTap;
          return Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 36),
                    const SizedBox(height: 12),
                    Text(
                      name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

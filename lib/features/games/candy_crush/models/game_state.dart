import 'cell.dart';
import 'special_item.dart';

enum GameStatus {
  idle,
  swapping,
  matching,
  falling,
  won,
  lost,
}

class GameState {
  final List<List<Cell>> grid;
  final int rows;
  final int cols;
  final int moves;
  final int movesLeft;
  final int score;
  final int targetScore;
  final GameStatus status;
  final int comboCount;
  final List<SpecialItem> specialItems; // Özel itemler
  final SpecialItem? activeSpecialItem; // Aktif özel item
  final int scoreMultiplier; // Puan çarpanı

  GameState({
    required this.grid,
    required this.rows,
    required this.cols,
    required this.moves,
    required this.movesLeft,
    this.score = 0,
    required this.targetScore,
    this.status = GameStatus.idle,
    this.comboCount = 0,
    this.specialItems = const [],
    this.activeSpecialItem,
    this.scoreMultiplier = 1,
  });

  GameState copyWith({
    List<List<Cell>>? grid,
    int? rows,
    int? cols,
    int? moves,
    int? movesLeft,
    int? score,
    int? targetScore,
    GameStatus? status,
    int? comboCount,
    List<SpecialItem>? specialItems,
    SpecialItem? activeSpecialItem,
    bool clearActiveItem = false,
    int? scoreMultiplier,
  }) {
    return GameState(
      grid: grid ?? this.grid,
      rows: rows ?? this.rows,
      cols: cols ?? this.cols,
      moves: moves ?? this.moves,
      movesLeft: movesLeft ?? this.movesLeft,
      score: score ?? this.score,
      targetScore: targetScore ?? this.targetScore,
      status: status ?? this.status,
      comboCount: comboCount ?? this.comboCount,
      specialItems: specialItems ?? this.specialItems,
      activeSpecialItem: clearActiveItem ? null : (activeSpecialItem ?? this.activeSpecialItem),
      scoreMultiplier: scoreMultiplier ?? this.scoreMultiplier,
    );
  }

  int get stars {
    final percentage = (score / targetScore * 100).round();
    if (percentage >= 150) return 3;
    if (percentage >= 100) return 2;
    if (percentage >= 70) return 1;
    return 0;
  }

  bool get isGameOver => movesLeft <= 0 || status == GameStatus.won || status == GameStatus.lost;
}

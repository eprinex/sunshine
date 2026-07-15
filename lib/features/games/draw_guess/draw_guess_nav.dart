import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Çiz & Tahmin: `go('/')` ile ana menüye atlamayı önle; bir önceki katmana dön.
class DrawGuessNav {
  DrawGuessNav._();

  static void toEntry(BuildContext context) {
    context.go('/games/draw-guess');
  }

  static void toGames(BuildContext context) {
    context.go('/games');
  }

  static void toPlay(BuildContext context, String roomId) {
    context.go('/games/draw-guess/room/$roomId/play');
  }

  static void toScore(BuildContext context, String roomId) {
    context.go('/games/draw-guess/room/$roomId/score');
  }
}

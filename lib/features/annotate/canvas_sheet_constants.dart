import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Takım işbirliği kanvası: tüm cihazlarda aynı koordinat düzlemi.
const double kTeamCanvasSheetSize = 30000;

const Rect teamCanvasSheetRect = Rect.fromLTWH(
  0,
  0,
  kTeamCanvasSheetSize,
  kTeamCanvasSheetSize,
);

Rect teamCanvasSheetRectFitted(Size viewport, {double margin = 16}) {
  final side = math.min(viewport.width, viewport.height) - margin * 2;
  return Rect.fromLTWH(
    (viewport.width - side) / 2,
    (viewport.height - side) / 2,
    side,
    side,
  );
}
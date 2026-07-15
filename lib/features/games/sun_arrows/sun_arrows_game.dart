import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/features/games/sun_arrows/sun_arrows_logic.dart';
import 'package:sunshine_life_hub/features/games/sun_arrows/sun_arrows_sfx.dart';

/// Güneş Okları — animasyonlu kaydırma + ses efektli ok bulmaca.
class SunArrowsGame extends StatefulWidget {
  const SunArrowsGame({super.key});

  @override
  State<SunArrowsGame> createState() => _SunArrowsGameState();
}

class _FlyingArrow {
  final int id;
  final ArrowDir dir;
  final Offset from;
  final Offset to;
  final List<Offset> trail;
  final Duration duration;

  const _FlyingArrow({
    required this.id,
    required this.dir,
    required this.from,
    required this.to,
    required this.trail,
    required this.duration,
  });
}

class _SunArrowsGameState extends State<SunArrowsGame>
    with TickerProviderStateMixin {
  static const _prefMax = 'sun_arrows_max_level';

  int _levelNo = 1;
  int _maxUnlocked = 1;
  late SunArrowsBoard _board;
  late int _hearts;
  late int _maxHearts;
  (int, int)? _hintCell;
  List<(int, int)> _previewPath = const [];
  bool _showLevels = false;
  bool _busy = false;
  int _flyId = 0;
  final List<_FlyingArrow> _flying = [];

  late final AnimationController _shakeCtrl;
  late final AnimationController _pulseCtrl;

  static const _bg = Color(0xFFF3E4CF);
  static const _ink = Color(0xFF4A3428);
  static const _sun = Color(0xFFE8A838);
  static const _sunDeep = Color(0xFFC45C26);
  static const _trail = Color(0xFFE85D4C);

  @override
  void initState() {
    super.initState();
    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    SunArrowsSfx.instance.init();
    _loadProgress();
  }

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final max = prefs.getInt(_prefMax) ?? 1;
    if (!mounted) return;
    setState(() {
      _maxUnlocked = max.clamp(1, SunArrowsLevelBank.totalLevels);
      _levelNo = _maxUnlocked;
      _startLevel(_levelNo);
    });
  }

  Future<void> _saveProgress() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefMax, _maxUnlocked);
  }

  void _startLevel(int n) {
    final level = SunArrowsLevelBank.level(n);
    _levelNo = n;
    _board = level.toBoard();
    _maxHearts = level.hearts;
    _hearts = level.hearts;
    _hintCell = null;
    _previewPath = const [];
    _showLevels = false;
    _busy = false;
    _flying.clear();
  }

  Future<void> _onTapCell(int r, int c, Size boardSize) async {
    if (_busy || _board.at(r, c) == null) return;
    final cell = _board.at(r, c)!;
    final path = _board.exitPath(r, c);

    if (path.isEmpty) {
      await SunArrowsSfx.instance.playFail();
      HapticFeedback.heavyImpact();
      setState(() {
        _hearts = (_hearts - 1).clamp(0, _maxHearts);
        _hintCell = null;
        _previewPath = const [];
      });
      _shakeCtrl.forward(from: 0);
      if (_hearts <= 0) _showFail();
      return;
    }

    _busy = true;
    final cellW = boardSize.width / _board.cols;
    final cellH = boardSize.height / _board.rows;
    Offset centerOf(int rr, int cc) =>
        Offset((cc + 0.5) * cellW, (rr + 0.5) * cellH);

    final from = centerOf(r, c);
    final target = _board.exitTarget(r, c);
    final to = centerOf(target.$1, target.$2);
    final trail = path.map((p) => centerOf(p.$1, p.$2)).toList();
    final dist = (to - from).distance;
    final duration = Duration(
      milliseconds: (220 + dist * 0.55).round().clamp(280, 900),
    );
    final flyId = ++_flyId;

    setState(() {
      _previewPath = path;
      _hintCell = null;
      _flying.add(
        _FlyingArrow(
          id: flyId,
          dir: cell.dir,
          from: from,
          to: to,
          trail: trail,
          duration: duration,
        ),
      );
      _board.setAt(r, c, null);
    });

    await SunArrowsSfx.instance.playWhoosh(
      speed: (1.35 - duration.inMilliseconds / 1200).clamp(0.75, 1.35),
    );
    HapticFeedback.mediumImpact();

    await Future<void>.delayed(duration);

    if (!mounted) return;
    setState(() {
      _flying.removeWhere((f) => f.id == flyId);
      _previewPath = const [];
      _busy = false;
    });

    if (_board.isCleared && _flying.isEmpty) {
      await _onLevelCleared();
    }
  }

  Future<void> _onLevelCleared() async {
    _busy = true;
    await SunArrowsSfx.instance.playWin();
    HapticFeedback.heavyImpact();
    final next = _levelNo + 1;
    if (next > _maxUnlocked && next <= SunArrowsLevelBank.totalLevels) {
      _maxUnlocked = next;
      await _saveProgress();
    }
    if (!mounted) return;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      pageBuilder: (ctx, a1, a2) {
        return ScaleTransition(
          scale: CurvedAnimation(parent: a1, curve: Curves.easeOutBack),
          child: Center(
            child: Material(
              color: _bg,
              borderRadius: BorderRadius.circular(24),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 28, 28, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wb_sunny_rounded,
                        color: _sun, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      'Seviye $_levelNo tamam!',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Oklar ışığa karıştı ☀️',
                      style: TextStyle(color: _ink),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _sunDeep,
                        minimumSize: const Size(180, 48),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        setState(() {
                          if (_levelNo < SunArrowsLevelBank.totalLevels) {
                            _startLevel(_levelNo + 1);
                          } else {
                            _startLevel(1);
                          }
                        });
                      },
                      child: Text(
                        _levelNo < SunArrowsLevelBank.totalLevels
                            ? 'Sonraki seviye'
                            : 'Başa dön',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionDuration: const Duration(milliseconds: 380),
    );
  }

  void _showFail() {
    SunArrowsSfx.instance.playFail();
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _bg,
        title: const Text('Kalpler bitti'),
        content: const Text('Seviyeyi yeniden dene.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _startLevel(_levelNo));
            },
            child: const Text('Yeniden'),
          ),
        ],
      ),
    );
  }

  void _useHint() {
    final moves = _board.validMoves();
    if (moves.isEmpty) return;
    SunArrowsSfx.instance.playTap();
    final m = moves.first;
    setState(() {
      _hintCell = m;
      _previewPath = _board.exitPath(m.$1, m.$2);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_showLevels,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_showLevels) {
          setState(() => _showLevels = false);
        } else if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: _showLevels ? _buildLevelSelect() : _buildPlay(),
        ),
      ),
    );
  }

  Widget _buildPlay() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _ink),
              ),
              Expanded(
                child: Text(
                  'SEVİYE $_levelNo',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _sunDeep,
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Seviyeler',
                onPressed: () => setState(() => _showLevels = true),
                icon: const Icon(Icons.grid_view_rounded, color: _ink),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              for (var i = 0; i < _maxHearts; i++)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.8, end: i < _hearts ? 1 : 0.85),
                  duration: const Duration(milliseconds: 250),
                  builder: (_, v, child) =>
                      Transform.scale(scale: v, child: child),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(
                      Icons.water_drop,
                      size: 22,
                      color: i < _hearts
                          ? const Color(0xFF3B82F6)
                          : _ink.withValues(alpha: 0.22),
                    ),
                  ),
                ),
              const Spacer(),
              const Text(
                'Güneş Okları',
                style: TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: AnimatedBuilder(
                  animation: _shakeCtrl,
                  builder: (context, child) {
                    final t = _shakeCtrl.value;
                    final dx = t == 0 || t == 1
                        ? 0.0
                        : math.sin(t * math.pi * 8) * 10 * (1 - t);
                    return Transform.translate(
                      offset: Offset(dx, 0),
                      child: child,
                    );
                  },
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size =
                          Size(constraints.maxWidth, constraints.maxHeight);
                      return AnimatedBuilder(
                        animation: _pulseCtrl,
                        builder: (context, _) {
                          return _AnimatedBoard(
                            board: _board,
                            hint: _hintCell,
                            previewPath: _previewPath,
                            flying: _flying,
                            pulse: _pulseCtrl,
                            ink: _ink,
                            sun: _sun,
                            trail: _trail,
                            onTap: (r, c) => _onTapCell(r, c, size),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _RoundBtn(
                icon: Icons.grid_view_rounded,
                onTap: () {
                  SunArrowsSfx.instance.playTap();
                  setState(() => _showLevels = true);
                },
              ),
              _RoundBtn(
                icon: Icons.lightbulb_outline_rounded,
                onTap: _useHint,
              ),
              _RoundBtn(
                icon: Icons.refresh_rounded,
                onTap: () {
                  SunArrowsSfx.instance.playTap();
                  setState(() => _startLevel(_levelNo));
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                colors: [Color(0xFFD4A574), Color(0xFFB8895C)],
              ),
              boxShadow: [
                BoxShadow(
                  color: _ink.withValues(alpha: 0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Text(
              'OKLARI BIRAK',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF3D2A1F),
                fontWeight: FontWeight.w900,
                fontSize: 16,
                letterSpacing: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLevelSelect() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() => _showLevels = false),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: _ink),
              ),
              const Expanded(
                child: Text(
                  'Seviyeler',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _sunDeep,
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                  ),
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: SunArrowsLevelBank.totalLevels,
            itemBuilder: (_, i) {
              final n = i + 1;
              final locked = n > _maxUnlocked;
              final current = n == _levelNo;
              return Material(
                color: locked
                    ? _ink.withValues(alpha: 0.12)
                    : current
                        ? _sun
                        : Colors.white,
                borderRadius: BorderRadius.circular(12),
                elevation: locked ? 0 : 1,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: locked
                      ? null
                      : () {
                          SunArrowsSfx.instance.playTap();
                          setState(() => _startLevel(n));
                        },
                  child: Center(
                    child: locked
                        ? Icon(Icons.lock_outline,
                            size: 18, color: _ink.withValues(alpha: 0.4))
                        : Text(
                            '$n',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: current ? Colors.white : _ink,
                            ),
                          ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _RoundBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _RoundBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black26,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 58,
          height: 58,
          child: Icon(icon, color: const Color(0xFF5C4033), size: 26),
        ),
      ),
    );
  }
}

class _AnimatedBoard extends StatelessWidget {
  final SunArrowsBoard board;
  final (int, int)? hint;
  final List<(int, int)> previewPath;
  final List<_FlyingArrow> flying;
  final Animation<double> pulse;
  final Color ink;
  final Color sun;
  final Color trail;
  final void Function(int r, int c) onTap;

  const _AnimatedBoard({
    required this.board,
    required this.hint,
    required this.previewPath,
    required this.flying,
    required this.pulse,
    required this.ink,
    required this.sun,
    required this.trail,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cellW = constraints.maxWidth / board.cols;
        final cellH = constraints.maxHeight / board.rows;
        final pathSet = previewPath.toSet();

        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8EF),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: ink.withValues(alpha: 0.12), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: ink.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(
              children: [
                // Preview trail
                if (previewPath.isNotEmpty)
                  CustomPaint(
                    size: Size(constraints.maxWidth, constraints.maxHeight),
                    painter: _TrailPainter(
                      path: previewPath,
                      cellW: cellW,
                      cellH: cellH,
                      color: trail,
                      pulse: pulse.value,
                    ),
                  ),
                // Static arrows
                for (var r = 0; r < board.rows; r++)
                  for (var c = 0; c < board.cols; c++)
                    if (board.at(r, c) != null)
                      Positioned(
                        left: c * cellW,
                        top: r * cellH,
                        width: cellW,
                        height: cellH,
                        child: _ArrowTile(
                          dir: board.at(r, c)!.dir,
                          ink: ink,
                          highlighted: hint?.$1 == r && hint?.$2 == c ||
                              pathSet.contains((r, c)),
                          sun: sun,
                          trail: trail,
                          pulse: pulse,
                          onTap: () => onTap(r, c),
                        ),
                      ),
                // Flying arrows
                for (final f in flying)
                  _FlyingArrowWidget(
                    key: ValueKey(f.id),
                    arrow: f,
                    ink: ink,
                    trail: trail,
                    cellW: cellW,
                    cellH: cellH,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ArrowTile extends StatelessWidget {
  final ArrowDir dir;
  final Color ink;
  final Color sun;
  final Color trail;
  final bool highlighted;
  final Animation<double> pulse;
  final VoidCallback onTap;

  const _ArrowTile({
    required this.dir,
    required this.ink,
    required this.sun,
    required this.trail,
    required this.highlighted,
    required this.pulse,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulse,
      builder: (context, _) {
        final glow = highlighted ? 0.25 + pulse.value * 0.2 : 0.0;
        return GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            margin: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: highlighted
                  ? trail.withValues(alpha: 0.18 + glow)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: CustomPaint(
              painter: _ChevronPainter(
                dir: dir,
                color: highlighted ? trail : ink,
                stroke: highlighted ? 3.2 : 2.6,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FlyingArrowWidget extends StatefulWidget {
  final _FlyingArrow arrow;
  final Color ink;
  final Color trail;
  final double cellW;
  final double cellH;

  const _FlyingArrowWidget({
    super.key,
    required this.arrow,
    required this.ink,
    required this.trail,
    required this.cellW,
    required this.cellH,
  });

  @override
  State<_FlyingArrowWidget> createState() => _FlyingArrowWidgetState();
}

class _FlyingArrowWidgetState extends State<_FlyingArrowWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.arrow.duration)
      ..forward();
    _t = CurvedAnimation(parent: _ctrl, curve: Curves.easeInCubic);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = math.max(widget.cellW, widget.cellH);
    return AnimatedBuilder(
      animation: _t,
      builder: (context, _) {
        final pos = Offset.lerp(widget.arrow.from, widget.arrow.to, _t.value)!;
        final opacity = (1.05 - _t.value * 0.35).clamp(0.0, 1.0);
        return Stack(
          children: [
            CustomPaint(
              size: Size.infinite,
              painter: _FlightTrailPainter(
                points: widget.arrow.trail,
                progress: _t.value,
                color: widget.trail,
              ),
            ),
            Positioned(
              left: pos.dx - size / 2,
              top: pos.dy - size / 2,
              width: size,
              height: size,
              child: Opacity(
                opacity: opacity,
                child: Transform.scale(
                  scale: 1.0 + _t.value * 0.15,
                  child: CustomPaint(
                    painter: _ChevronPainter(
                      dir: widget.arrow.dir,
                      color: widget.trail,
                      stroke: 3.4,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ChevronPainter extends CustomPainter {
  final ArrowDir dir;
  final Color color;
  final double stroke;

  _ChevronPainter({
    required this.dir,
    required this.color,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final arm = size.shortestSide * 0.28;
    final shaft = size.shortestSide * 0.22;

    final path = Path();
    switch (dir) {
      case ArrowDir.up:
        path.moveTo(cx - arm, cy + arm * 0.35);
        path.lineTo(cx, cy - arm * 0.55);
        path.lineTo(cx + arm, cy + arm * 0.35);
        path.moveTo(cx, cy - arm * 0.2);
        path.lineTo(cx, cy + shaft);
      case ArrowDir.down:
        path.moveTo(cx - arm, cy - arm * 0.35);
        path.lineTo(cx, cy + arm * 0.55);
        path.lineTo(cx + arm, cy - arm * 0.35);
        path.moveTo(cx, cy + arm * 0.2);
        path.lineTo(cx, cy - shaft);
      case ArrowDir.left:
        path.moveTo(cx + arm * 0.35, cy - arm);
        path.lineTo(cx - arm * 0.55, cy);
        path.lineTo(cx + arm * 0.35, cy + arm);
        path.moveTo(cx - arm * 0.2, cy);
        path.lineTo(cx + shaft, cy);
      case ArrowDir.right:
        path.moveTo(cx - arm * 0.35, cy - arm);
        path.lineTo(cx + arm * 0.55, cy);
        path.lineTo(cx - arm * 0.35, cy + arm);
        path.moveTo(cx + arm * 0.2, cy);
        path.lineTo(cx - shaft, cy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ChevronPainter oldDelegate) =>
      oldDelegate.dir != dir ||
      oldDelegate.color != color ||
      oldDelegate.stroke != stroke;
}

class _TrailPainter extends CustomPainter {
  final List<(int, int)> path;
  final double cellW;
  final double cellH;
  final Color color;
  final double pulse;

  _TrailPainter({
    required this.path,
    required this.cellW,
    required this.cellH,
    required this.color,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (path.length < 2) return;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.35 + pulse * 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.min(cellW, cellH) * 0.18
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final p = Path()
      ..moveTo((path.first.$2 + 0.5) * cellW, (path.first.$1 + 0.5) * cellH);
    for (var i = 1; i < path.length; i++) {
      p.lineTo((path[i].$2 + 0.5) * cellW, (path[i].$1 + 0.5) * cellH);
    }
    // Extend a bit past last cell toward exit
    if (path.length >= 2) {
      final a = path[path.length - 2];
      final b = path.last;
      final dx = b.$2 - a.$2;
      final dy = b.$1 - a.$1;
      p.lineTo(
        (b.$2 + 0.5 + dx * 0.6) * cellW,
        (b.$1 + 0.5 + dy * 0.6) * cellH,
      );
    }
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(covariant _TrailPainter oldDelegate) =>
      oldDelegate.path != path || oldDelegate.pulse != pulse;
}

class _FlightTrailPainter extends CustomPainter {
  final List<Offset> points;
  final double progress;
  final Color color;

  _FlightTrailPainter({
    required this.points,
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.55 * (1 - progress * 0.4))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    final p = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      p.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(covariant _FlightTrailPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

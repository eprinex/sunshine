import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/draw_guess_nav.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/models/draw_guess_models.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/services/draw_guess_room_service.dart';

class DrawGuessPlayScreen extends StatefulWidget {
  final String roomId;

  const DrawGuessPlayScreen({super.key, required this.roomId});

  @override
  State<DrawGuessPlayScreen> createState() => _DrawGuessPlayScreenState();
}

class _DrawGuessPlayScreenState extends State<DrawGuessPlayScreen> {
  final _service = DrawGuessRoomService();
  final _chatCtrl = TextEditingController();
  final _localPoints = <Offset>[];

  Color _color = const Color(0xFF111827);
  double _width = 8;
  bool _erase = false;
  String _style = 'solid';
  Offset? _fingerPos;
  Timer? _ticker;
  DrawGuessRoom? _room;
  List<DrawGuessStroke> _strokes = [];
  List<DrawGuessChatMessage> _chat = [];
  StreamSubscription? _roomSub;
  StreamSubscription? _strokeSub;
  StreamSubscription? _chatSub;
  bool _advancing = false;

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  static const _palette = [
    Color(0xFF111827),
    Color(0xFFEF4444),
    Color(0xFFF59E0B),
    Color(0xFF22C55E),
    Color(0xFF3B82F6),
    Color(0xFFA855F7),
    Color(0xFFEC4899),
    Color(0xFFFFFFFF),
  ];

  @override
  void initState() {
    super.initState();
    _roomSub = _service.watchRoom(widget.roomId).listen((room) {
      if (!mounted) return;
      setState(() => _room = room);
      if (room?.status == DrawGuessRoomStatus.finished) {
        DrawGuessNav.toScore(context, widget.roomId);
      }
    });
    _strokeSub = _service.watchStrokes(widget.roomId).listen((list) {
      if (!mounted) return;
      setState(() => _strokes = list);
    });
    _chatSub = _service.watchChat(widget.roomId).listen((list) {
      if (!mounted) return;
      setState(() => _chat = list);
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!mounted || _advancing) return;
      setState(() {});
      final room = _room;
      if (room == null) return;
      if (room.status == DrawGuessRoomStatus.playing &&
          room.round != null &&
          DateTime.now().millisecondsSinceEpoch >= room.round!.endsAt) {
        _advancing = true;
        try {
          await _service.tickRoundIfExpired(widget.roomId);
        } finally {
          _advancing = false;
        }
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _roomSub?.cancel();
    _strokeSub?.cancel();
    _chatSub?.cancel();
    _chatCtrl.dispose();
    super.dispose();
  }

  bool get _isDrawer => _room?.round?.drawerUid == _uid;

  int get _secondsLeft {
    final ends = _room?.round?.endsAt ?? 0;
    if (ends <= 0) return 0;
    final left =
        ((ends - DateTime.now().millisecondsSinceEpoch) / 1000).ceil();
    return left.clamp(0, 999);
  }

  Future<void> _flushStroke() async {
    if (!_isDrawer || _localPoints.length < 2) {
      _localPoints.clear();
      return;
    }
    final pts = _localPoints
        .map((o) => OffsetPoint(o.dx, o.dy))
        .toList(growable: false);
    _localPoints.clear();
    await _service.addStroke(
      widget.roomId,
      DrawGuessStroke(
        id: '',
        uid: _uid,
        points: pts,
        color: _erase ? 0x00000000 : _color.toARGB32(),
        width: _width,
        erase: _erase,
        style: _erase ? 'solid' : _style,
      ),
    );
  }

  Future<void> _sendChat() async {
    final text = _chatCtrl.text;
    _chatCtrl.clear();
    final err = await _service.sendChat(roomId: widget.roomId, text: text);
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    if (room == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final word = room.round?.word;
    final drawer = room.players[room.round?.drawerUid ?? ''];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        DrawGuessNav.toEntry(context);
      },
      child: Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            _PlayStage(
              landscape:
                  MediaQuery.orientationOf(context) == Orientation.landscape,
              top: _TopBar(
                  secondsLeft: _secondsLeft,
                  roundLabel:
                      'Tur ${(room.round?.index ?? 0) + 1}/${room.drawOrder.length}',
                  drawerName: drawer?.displayName ?? '…',
                  scores: room.sortedByScore
                      .take(3)
                      .map((p) => '${p.displayName}: ${p.score}')
                      .join(' · '),
                  secretWord: _isDrawer ? word : null,
                  onLeave: () => DrawGuessNav.toEntry(context),
                ),
                board: LayoutBuilder(
                    builder: (context, constraints) {
                      final canDraw = _isDrawer &&
                          room.status == DrawGuessRoomStatus.playing;
                      return Container(
                        margin: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBF3),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: canDraw
                                ? const Color(0xFFE7B15A)
                                : const Color(0xFFE4D8C4),
                            width: canDraw ? 2 : 1,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x14000000),
                              blurRadius: 16,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: canDraw
                                ? (e) {
                                    _localPoints
                                      ..clear()
                                      ..add(e.localPosition);
                                    _fingerPos = e.localPosition;
                                    setState(() {});
                                  }
                                : null,
                            onPointerMove: canDraw
                                ? (e) {
                                    final last = _localPoints.isEmpty
                                        ? null
                                        : _localPoints.last;
                                    // Skip micro-jitter; keep enough samples for smooth lines.
                                    if (last == null ||
                                        (last - e.localPosition).distance >=
                                            1.5) {
                                      _localPoints.add(e.localPosition);
                                    }
                                    _fingerPos = e.localPosition;
                                    setState(() {});
                                  }
                                : null,
                            onPointerUp: canDraw
                                ? (_) async {
                                    _fingerPos = null;
                                    await _flushStroke();
                                    if (mounted) setState(() {});
                                  }
                                : null,
                            onPointerCancel: canDraw
                                ? (_) {
                                    _fingerPos = null;
                                    _localPoints.clear();
                                    setState(() {});
                                  }
                                : null,
                            child: Stack(
                              children: [
                                SizedBox(
                                  width: constraints.maxWidth,
                                  height: constraints.maxHeight,
                                  child: CustomPaint(
                                    painter: _BoardPainter(
                                      strokes: _strokes,
                                      live: List.of(_localPoints),
                                      liveColor:
                                          _erase ? Colors.white : _color,
                                      liveWidth: _width,
                                      erase: _erase,
                                      style: _erase ? 'solid' : _style,
                                    ),
                                    child: const SizedBox.expand(),
                                  ),
                                ),
                                if (canDraw && _fingerPos != null)
                                  _StrokeLoupe(
                                    finger: _fingerPos!,
                                    board: Size(
                                      constraints.maxWidth,
                                      constraints.maxHeight,
                                    ),
                                    strokes: _strokes,
                                    live: List.of(_localPoints),
                                    liveColor:
                                        _erase ? Colors.white : _color,
                                    liveWidth: _width,
                                    erase: _erase,
                                    style: _erase ? 'solid' : _style,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              tools: (_isDrawer &&
                      room.status == DrawGuessRoomStatus.playing)
                  ? _ToolBar(
                      color: _color,
                      width: _width,
                      erase: _erase,
                      style: _style,
                      onColor: (c) => setState(() {
                        _color = c;
                        _erase = false;
                      }),
                      onStyle: (s) => setState(() {
                        _style = s;
                        _erase = false;
                      }),
                      onWidth: (w) => setState(() => _width = w),
                      onErase: (w) => setState(() {
                        _erase = true;
                        _width = w;
                      }),
                      onClear: () => _service.clearStrokes(widget.roomId),
                      onUndo: () =>
                          _service.undoLastStroke(widget.roomId, _uid),
                    )
                  : const SizedBox.shrink(),
              chat: _ChatPanel(
                messages: _chat,
                controller: _chatCtrl,
                onSend: _sendChat,
                hint: _isDrawer
                    ? 'Sohbet et (kelimeyi yazma)'
                    : 'Tahminini yaz…',
              ),
            ),
            if (room.status == DrawGuessRoomStatus.roundEnd)
              _RoundEndOverlay(
                word: word ?? '???',
                nextLabel: ((room.round?.index ?? 0) + 1) >=
                        room.drawOrder.length
                    ? 'Skor ekranına geçiliyor…'
                    : 'Sıradaki çizen hazırlanıyor…',
              ),
          ],
        ),
      ),
    ),
    );
  }
}

class _PlayStage extends StatelessWidget {
  final bool landscape;
  final Widget top;
  final Widget board;
  final Widget tools;
  final Widget chat;

  const _PlayStage({
    required this.landscape,
    required this.top,
    required this.board,
    required this.tools,
    required this.chat,
  });

  @override
  Widget build(BuildContext context) {
    if (landscape) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 3,
            child: Column(
              children: [
                top,
                Expanded(child: board),
                tools,
              ],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(flex: 2, child: chat),
        ],
      );
    }
    return Column(
      children: [
        top,
        Expanded(flex: 8, child: board),
        tools,
        Expanded(flex: 3, child: chat),
      ],
    );
  }
}

class _TopBar extends StatelessWidget {
  final int secondsLeft;
  final String roundLabel;
  final String drawerName;
  final String scores;
  final String? secretWord;
  final VoidCallback onLeave;

  const _TopBar({
    required this.secondsLeft,
    required this.roundLabel,
    required this.drawerName,
    required this.scores,
    required this.secretWord,
    required this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    final urgent = secondsLeft <= 10;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(onPressed: onLeave, icon: const Icon(Icons.close)),
              Expanded(
                child: Text(
                  '$roundLabel · Çizen: $drawerName',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: urgent
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${secondsLeft}s',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: urgent
                        ? const Color(0xFFB91C1C)
                        : const Color(0xFF047857),
                  ),
                ),
              ),
            ],
          ),
          if (secretWord != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Kelimen: $secretWord',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: Color(0xFF3730A3),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                scores,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }
}

class _ToolBar extends StatelessWidget {
  final Color color;
  final double width;
  final bool erase;
  final String style;
  final ValueChanged<Color> onColor;
  final ValueChanged<String> onStyle;
  final ValueChanged<double> onWidth;
  final ValueChanged<double> onErase;
  final VoidCallback onClear;
  final VoidCallback onUndo;

  const _ToolBar({
    required this.color,
    required this.width,
    required this.erase,
    required this.style,
    required this.onColor,
    required this.onStyle,
    required this.onWidth,
    required this.onErase,
    required this.onClear,
    required this.onUndo,
  });

  static const _pens = <(String, String)>[
    ('solid', 'Düz'),
    ('marker', 'Markör'),
    ('ink', 'İnce'),
    ('highlighter', 'Fosforlu'),
    ('pencil', 'Kurşun'),
    ('dashed', 'Kesik'),
  ];

  static const _erasers = <(double, String)>[
    (12, 'İnce silgi'),
    (28, 'Orta silgi'),
    (52, 'Kalın silgi'),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 2),
      child: Column(
        children: [
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final c in _DrawGuessPlayScreenState._palette)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => onColor(c),
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: (!erase && color == c)
                                ? const Color(0xFFE7B15A)
                                : Colors.black26,
                            width: (!erase && color == c) ? 2.5 : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'Geri al',
                  visualDensity: VisualDensity.compact,
                  onPressed: onUndo,
                  icon: const Icon(Icons.undo_rounded),
                ),
                IconButton(
                  tooltip: 'Tahtayı temizle',
                  visualDensity: VisualDensity.compact,
                  onPressed: onClear,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final pen in _pens)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(pen.$2),
                      selected: !erase && style == pen.$1,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => onStyle(pen.$1),
                    ),
                  ),
                for (final eraser in _erasers)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(eraser.$2),
                      selected: erase && (width - eraser.$1).abs() < 1,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => onErase(eraser.$1),
                    ),
                  ),
              ],
            ),
          ),
          Row(
            children: [
              Text(erase ? 'Silgi' : 'Kalınlık', style: const TextStyle(fontSize: 12)),
              Expanded(
                child: Slider(
                  value: width.clamp(2, 56),
                  min: 2,
                  max: erase ? 56 : 22,
                  onChanged: onWidth,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundEndOverlay extends StatelessWidget {
  final String word;
  final String nextLabel;

  const _RoundEndOverlay({required this.word, required this.nextLabel});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.55),
        child: Center(
          child: Container(
            margin: const EdgeInsets.all(28),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Tur bitti',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Kelime: $word',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4F46E5),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  nextLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade700),
                ),
                const SizedBox(height: 16),
                const CircularProgressIndicator(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatPanel extends StatelessWidget {
  final List<DrawGuessChatMessage> messages;
  final TextEditingController controller;
  final VoidCallback onSend;
  final String hint;

  const _ChatPanel({
    required this.messages,
    required this.controller,
    required this.onSend,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
      ),
      child: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: messages.length,
              itemBuilder: (_, i) {
                final m = messages[i];
                if (m.type == 'correct' || m.type == 'system') {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      m.text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: m.type == 'correct'
                            ? const Color(0xFF15803D)
                            : Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: RichText(
                    text: TextSpan(
                      style: DefaultTextStyle.of(context).style,
                      children: [
                        TextSpan(
                          text: '${m.displayName}: ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: m.text),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => onSend(),
                    decoration: InputDecoration(
                      hintText: hint,
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: onSend,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StrokeLoupe extends StatelessWidget {
  final Offset finger;
  final Size board;
  final List<DrawGuessStroke> strokes;
  final List<Offset> live;
  final Color liveColor;
  final double liveWidth;
  final bool erase;
  final String style;

  const _StrokeLoupe({
    required this.finger,
    required this.board,
    required this.strokes,
    required this.live,
    required this.liveColor,
    required this.liveWidth,
    required this.erase,
    required this.style,
  });

  static const _size = 132.0;
  static const _scale = 2.6;

  @override
  Widget build(BuildContext context) {
    if (board.width < 8 || board.height < 8) return const SizedBox.shrink();
    final ring = (liveWidth * _scale).clamp(10.0, _size - 12);
    var left = finger.dx - _size / 2;
    var top = finger.dy - _size - 36;
    if (top < 4) top = finger.dy + 36;
    left = left.clamp(4.0, max(4.0, board.width - _size - 4));
    top = top.clamp(4.0, max(4.0, board.height - _size - 4));
    final dx = _size / 2 - finger.dx * _scale;
    final dy = _size / 2 - finger.dy * _scale;

    return Positioned(
      left: left,
      top: top,
      width: _size,
      height: _size,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFE7B15A), width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 4)),
            ],
          ),
          child: ClipOval(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Transform(
                  transform: Matrix4.identity()
                    ..translateByDouble(dx, dy, 0, 1)
                    ..scaleByDouble(_scale, _scale, 1, 1),
                  alignment: Alignment.topLeft,
                  child: OverflowBox(
                    alignment: Alignment.topLeft,
                    minWidth: board.width,
                    maxWidth: board.width,
                    minHeight: board.height,
                    maxHeight: board.height,
                    child: CustomPaint(
                      painter: _BoardPainter(
                        strokes: strokes,
                        live: live,
                        liveColor: liveColor,
                        liveWidth: liveWidth,
                        erase: erase,
                        style: style,
                      ),
                      size: board,
                    ),
                  ),
                ),
                Center(
                  child: Container(
                    width: ring,
                    height: ring,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: erase
                            ? const Color(0xFFE11D48)
                            : const Color(0xFF111827),
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  final List<DrawGuessStroke> strokes;
  final List<Offset> live;
  final Color liveColor;
  final double liveWidth;
  final bool erase;
  final String style;

  _BoardPainter({
    required this.strokes,
    required this.live,
    required this.liveColor,
    required this.liveWidth,
    required this.erase,
    this.style = 'solid',
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFFFBF3),
    );

    for (final s in strokes) {
      _drawStyled(
        canvas,
        s.points.map((p) => Offset(p.x, p.y)).toList(),
        s.erase ? Colors.white : Color(s.color),
        s.width,
        s.erase ? 'solid' : s.style,
        s.erase,
      );
    }

    if (live.isNotEmpty) {
      _drawStyled(
        canvas,
        live,
        erase ? Colors.white : liveColor,
        liveWidth,
        erase ? 'solid' : style,
        erase,
      );
    }
  }

  void _drawStyled(
    Canvas canvas,
    List<Offset> pts,
    Color color,
    double width,
    String strokeStyle,
    bool erasing,
  ) {
    if (pts.isEmpty) return;
    var paintColor = erasing ? const Color(0xFFFFFBF3) : color;
    var strokeWidth = width;
    var cap = StrokeCap.round;
    switch (strokeStyle) {
      case 'marker':
        paintColor = paintColor.withValues(alpha: 0.45);
        strokeWidth = width * 1.7;
      case 'ink':
        strokeWidth = max(1.2, width * 0.45);
      case 'highlighter':
        paintColor = paintColor.withValues(alpha: 0.35);
        strokeWidth = width * 2.4;
        cap = StrokeCap.square;
      case 'pencil':
        paintColor = paintColor.withValues(alpha: 0.72);
        strokeWidth = max(1.0, width * 0.65);
      default:
        break;
    }
    final paint = Paint()
      ..color = paintColor
      ..strokeWidth = strokeWidth
      ..strokeCap = cap
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke
      ..isAntiAlias = true;
    if (pts.length == 1) {
      canvas.drawCircle(pts.first, strokeWidth / 2, paint..style = PaintingStyle.fill);
      return;
    }
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final p0 = pts[i - 1];
      final p1 = pts[i];
      final mid = Offset((p0.dx + p1.dx) / 2, (p0.dy + p1.dy) / 2);
      path.quadraticBezierTo(p0.dx, p0.dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    if (strokeStyle == 'dashed' && !erasing) {
      for (final metric in path.computeMetrics()) {
        var dist = 0.0;
        while (dist < metric.length) {
          final next = min(dist + 10, metric.length);
          canvas.drawPath(metric.extractPath(dist, next), paint);
          dist += 16;
        }
      }
      return;
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => true;
}

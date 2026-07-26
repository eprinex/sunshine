import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/draw_guess_nav.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/models/draw_guess_models.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/services/draw_guess_room_service.dart';

class DrawGuessLobbyScreen extends StatefulWidget {
  final String roomId;

  const DrawGuessLobbyScreen({super.key, required this.roomId});

  @override
  State<DrawGuessLobbyScreen> createState() => _DrawGuessLobbyScreenState();
}

class _DrawGuessLobbyScreenState extends State<DrawGuessLobbyScreen> {
  final _service = DrawGuessRoomService();
  var _busy = false;
  var _navigating = false;

  String get _uid => FirebaseAuth.instance.currentUser?.uid ?? '';

  Future<void> _start(DrawGuessRoom room) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _service.startGame(widget.roomId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'.replaceFirst('Bad state: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    await _service.leaveRoom(widget.roomId);
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      DrawGuessNav.toEntry(context);
    }
  }

  void _goPlay() {
    if (_navigating) return;
    _navigating = true;
    DrawGuessNav.toPlay(context, widget.roomId);
  }

  void _goScore() {
    if (_navigating) return;
    _navigating = true;
    DrawGuessNav.toScore(context, widget.roomId);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _leave();
      },
      child: StreamBuilder<DrawGuessRoom?>(
        stream: _service.watchRoom(widget.roomId),
        builder: (context, snap) {
          final room = snap.data;
          if (room == null) {
            return Scaffold(
              appBar: AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _leave,
                ),
                title: Text('Oda ${widget.roomId}'),
              ),
              body: const Center(child: CircularProgressIndicator()),
            );
          }

          if (room.status == DrawGuessRoomStatus.playing ||
              room.status == DrawGuessRoomStatus.roundEnd) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _goPlay();
            });
          }
          if (room.status == DrawGuessRoomStatus.finished) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _goScore();
            });
          }

          final isHost = room.hostUid == _uid;
          final players = room.sortedByDrawOrder;

          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: _leave,
              ),
              title: Text('Oda ${widget.roomId}'),
              actions: [
                IconButton(
                  tooltip: 'Kodu kopyala',
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: widget.roomId));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Oda kodu kopyalandı')),
                    );
                  },
                ),
              ],
            ),
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest
                          .withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kapasite: ${room.playerCount} / ${room.settings.maxPlayers}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tur: ${room.settings.roundSeconds} sn · '
                          'Kişi başı ${room.settings.roundsPerPlayer} · '
                          '${room.settings.isPublic ? 'Herkese açık' : 'Özel'}',
                        ),
                        if (isHost) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Dolmadan başlatabilirsin (en az 2 kişi).',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Oyuncular',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: players.length,
                      itemBuilder: (_, i) {
                        final p = players[i];
                        final host = p.uid == room.hostUid;
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundImage: p.photoUrl != null
                                ? NetworkImage(p.photoUrl!)
                                : null,
                            child: p.photoUrl == null
                                ? Text(
                                    p.displayName.isNotEmpty
                                        ? p.displayName[0].toUpperCase()
                                        : '?',
                                  )
                                : null,
                          ),
                          title: Text(p.displayName),
                          trailing: host
                              ? const Chip(
                                  label: Text('Kurucu'),
                                  visualDensity: VisualDensity.compact,
                                )
                              : Text('#${i + 1}'),
                        );
                      },
                    ),
                  ),
                  if (isHost)
                    FilledButton(
                      onPressed: room.canStart && !_busy
                          ? () => _start(room)
                          : null,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      child: Text(
                        room.playerCount < 2
                            ? 'En az 2 oyuncu gerekli'
                            : 'Oyunu başlat (${room.playerCount} kişi)',
                      ),
                    ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _leave,
                    child: const Text('Lobiden ayrıl'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

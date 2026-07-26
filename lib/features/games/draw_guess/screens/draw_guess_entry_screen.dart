import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/features/friends/controllers/friends_controller.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/draw_guess_nav.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/models/draw_guess_models.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/services/draw_guess_room_service.dart';
import 'package:sunshine_life_hub/features/games/draw_guess/services/draw_guess_word_bank.dart';

class DrawGuessEntryScreen extends ConsumerStatefulWidget {
  const DrawGuessEntryScreen({super.key});

  @override
  ConsumerState<DrawGuessEntryScreen> createState() =>
      _DrawGuessEntryScreenState();
}

class _DrawGuessEntryScreenState extends ConsumerState<DrawGuessEntryScreen> {
  final _service = DrawGuessRoomService();
  final _codeCtrl = TextEditingController();
  var _settings = const DrawGuessSettings();
  var _busy = false;

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
      return;
    }
    DrawGuessNav.toGames(context);
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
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

  Future<void> _create() async {
    await _run(() async {
      final id = await _service.createRoom(_settings);
      if (mounted) context.push('/games/draw-guess/room/$id');
    });
  }

  Future<void> _find() async {
    await _run(() async {
      final id = await _service.findRandomOpenRoom();
      if (mounted) context.push('/games/draw-guess/room/$id');
    });
  }

  Future<void> _joinCode() async {
    final code = _codeCtrl.text.trim().toUpperCase();
    if (code.length < 4) return;
    await _run(() async {
      await _service.joinRoom(code);
      if (mounted) context.push('/games/draw-guess/room/$code');
    });
  }

  Future<void> _inviteFriends() async {
    final friends = ref.read(friendsControllerProvider).friends;
    if (friends.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Önce arkadaş ekleyin veya oda kurup kod paylaşın'),
        ),
      );
      return;
    }
    final selected = <String>{};
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Arkadaş seç',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
      Text(
                      'Seçilen arkadaşlara bildirim gider; odaya katılabilirler.',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 280,
                      child: ListView.builder(
                        itemCount: friends.length,
                        itemBuilder: (_, i) {
                          final f = friends[i];
                          final checked = selected.contains(f.uid);
                          return CheckboxListTile(
                            value: checked,
                            title: Text(f.displayName),
                            subtitle: f.username != null
                                ? Text('@${f.username}')
                                : null,
                            onChanged: (v) {
                              setModal(() {
                                if (v == true) {
                                  selected.add(f.uid);
                                } else {
                                  selected.remove(f.uid);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Oda kur'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      final id = await _service.createRoom(_settings);
      if (selected.isNotEmpty) {
        await _service.inviteFriendsToRoom(
          roomId: id,
          friendUids: selected.toList(),
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              selected.isEmpty
                  ? 'Oda kuruldu'
                  : '${selected.length} arkadaşa davet gönderildi',
            ),
          ),
        );
        context.push('/games/draw-guess/room/$id');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _back,
          ),
          title: const Text('Çiz & Tahmin'),
        ),
        body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                colors: [Color(0xFF0EA5E9), Color(0xFF6366F1)],
              ),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Canlı çizim oyunu',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'Herkes sırayla çizer, diğerleri tahmin eder. '
                  '2–10 kişi, takım yok.',
                  style: TextStyle(color: Colors.white70, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Oda ayarları',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('Maks. oyuncu'),
              const Spacer(),
              DropdownButton<int>(
                value: _settings.maxPlayers,
                items: [
                  for (var i = 2; i <= 10; i++)
                    DropdownMenuItem(value: i, child: Text('$i')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _settings = _settings.copyWith(maxPlayers: v));
                },
              ),
            ],
          ),
          Row(
            children: [
              const Text('Tur süresi'),
              const Spacer(),
              DropdownButton<int>(
                value: _settings.roundSeconds,
                items: const [
                  DropdownMenuItem(value: 60, child: Text('60 sn')),
                  DropdownMenuItem(value: 90, child: Text('90 sn')),
                  DropdownMenuItem(value: 120, child: Text('120 sn')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(
                    () => _settings = _settings.copyWith(roundSeconds: v),
                  );
                },
              ),
            ],
          ),
          Row(
            children: [
              const Expanded(child: Text('Kişi başı çizim turu')),
              DropdownButton<int>(
                value: _settings.roundsPerPlayer,
                items: [
                  for (var i = 1; i <= 4; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(i == 1 ? '1 tur' : '$i tur'),
                    ),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(
                    () => _settings = _settings.copyWith(roundsPerPlayer: v),
                  );
                },
              ),
            ],
          ),
          Row(
            children: [
              const Text('Kategori'),
              const Spacer(),
              DropdownButton<String>(
                value: _settings.category,
                items: [
                  for (final e in DrawGuessWordBank.categoryLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _settings = _settings.copyWith(category: v));
                },
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Herkese açık oda'),
            subtitle: const Text('Oyun ara ile bulunabilir'),
            value: _settings.isPublic,
            onChanged: (v) =>
                setState(() => _settings = _settings.copyWith(isPublic: v)),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.add_home_rounded),
            label: const Text('Oda kur'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _find,
            icon: const Icon(Icons.travel_explore_rounded),
            label: const Text('Oyun ara'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _inviteFriends,
            icon: const Icon(Icons.group_add_rounded),
            label: const Text('Arkadaş seç'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
          ),
          const SizedBox(height: 28),
          const Text('Oda kodu ile katıl'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeCtrl,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    hintText: 'Örn. AB12CD',
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _busy ? null : _joinCode,
                child: const Text('Katıl'),
              ),
            ],
          ),
          if (_busy) ...[
            const SizedBox(height: 24),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    ),
    );
  }
}

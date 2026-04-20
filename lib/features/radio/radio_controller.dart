import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

class RadioStation {
  final String name;
  final String url;
  final String? description;
  const RadioStation({required this.name, required this.url, this.description});
}

const kRadioStations = [
  RadioStation(name: 'Radyo Viva', url: 'https://stream.radyoviva.com.tr:8050/stream'),
  RadioStation(name: 'Kral Pop', url: 'https://kral.radyotvonline.com/kralpop'),
  RadioStation(name: 'Kral FM', url: 'https://kral.radyotvonline.com/kralfm'),
  RadioStation(name: 'Best FM', url: 'https://bestfm.turkhosted.com/;'),
  RadioStation(name: 'Radyo D', url: 'https://radyo.duhnet.tv/radyod'),
  RadioStation(name: 'Power FM', url: 'https://powerfm.radyotvonline.com/powerfm'),
  RadioStation(name: 'Slow Türk', url: 'https://radyo.duhnet.tv/slowturk'),
  RadioStation(name: 'Alem FM', url: 'https://alemfm.radyotvonline.com/alemfm'),
];

class RadioState {
  final AudioPlayer? player;
  final RadioStation? currentStation;
  final bool isPlaying;
  final bool isLoading;

  const RadioState({
    this.player,
    this.currentStation,
    this.isPlaying = false,
    this.isLoading = false,
  });

  RadioState copyWith({
    AudioPlayer? player,
    RadioStation? currentStation,
    bool? isPlaying,
    bool? isLoading,
  }) {
    return RadioState(
      player: player ?? this.player,
      currentStation: currentStation ?? this.currentStation,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

final radioControllerProvider = NotifierProvider<RadioController, RadioState>(RadioController.new);

class RadioController extends Notifier<RadioState> {
  @override
  RadioState build() {
    final player = AudioPlayer();
    
    player.playerStateStream.listen((playerState) {
      try {
        if (playerState.playing) {
          state = state.copyWith(isPlaying: true, isLoading: false);
        } else {
          state = state.copyWith(isPlaying: false, isLoading: false);
        }
      } catch (_) {
        // Controller dispose edilmişse state güncellemesi hata verebilir
      }
    });
    
    ref.onDispose(() => player.dispose());
    
    return RadioState(player: player);
  }

  Future<void> playStation(RadioStation station) async {
    if (state.player == null) return;
    try {
      state = state.copyWith(isLoading: true, currentStation: station);
      await state.player!.setUrl(station.url);
      await state.player!.play();
    } catch (e) {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> pause() async {
    if (state.player == null) return;
    await state.player!.pause();
    state = state.copyWith(isPlaying: false);
  }

  Future<void> resume() async {
    if (state.player == null || state.currentStation == null) return;
    await state.player!.play();
    state = state.copyWith(isPlaying: true);
  }

  Future<void> stop() async {
    if (state.player == null) return;
    await state.player!.stop();
    state = state.copyWith(isPlaying: false, currentStation: null);
  }
}

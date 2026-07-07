import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'radio_controller.dart';
import 'widgets/spinning_disc.dart';

class RadioScreen extends ConsumerWidget {
  const RadioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(radioControllerProvider);
    final controller = ref.read(radioControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Radyo'),
      ),
      body: Column(
        children: [
          // Çalan radyo göstergesi
          if (state.currentStation != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                    Theme.of(context).colorScheme.secondary.withValues(alpha: 0.05),
                  ],
                ),
              ),
              child: Row(
                children: [
                  SpinningDisc(
                    isPlaying: state.isPlaying,
                    stationName: state.currentStation!.name,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          state.currentStation!.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        if (state.currentStation!.description != null)
                          Text(
                            state.currentStation!.description!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  if (state.isLoading)
                    const CircularProgressIndicator()
                  else
                    IconButton(
                      icon: Icon(
                        state.isPlaying
                            ? Icons.pause_circle_filled
                            : Icons.play_circle_filled,
                      ),
                      iconSize: 48,
                      onPressed: () => state.isPlaying
                          ? controller.pause()
                          : controller.resume(),
                    ),
                  IconButton(
                    icon: const Icon(Icons.stop),
                    onPressed: () => controller.stop(),
                  ),
                ],
              ),
            ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: kRadioStations.length,
              itemBuilder: (context, i) {
                final station = kRadioStations[i];
                final isCurrent = state.currentStation?.url == station.url;
                return Card(
                  color: isCurrent
                      ? Theme.of(context).colorScheme.primaryContainer
                      : null,
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Icon(
                        isCurrent ? Icons.radio : Icons.radio_button_unchecked,
                      ),
                    ),
                    title: Text(station.name),
                    subtitle: station.description != null
                        ? Text(station.description!)
                        : null,
                    trailing: isCurrent && state.isPlaying
                        ? const Icon(Icons.graphic_eq, color: Colors.green)
                        : null,
                    onTap: () => controller.playStation(station),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

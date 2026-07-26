import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/external_food_order_models.dart';
import 'package:sunshine_life_hub/features/meal_menu/providers/meal_menu_providers.dart';

/// Kaptanın aperatif / dışarı yemek firmalarını yönettiği ekran.
class FoodVendorsAdminScreen extends ConsumerWidget {
  final String teamId;
  const FoodVendorsAdminScreen({super.key, required this.teamId});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    FoodVendor? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final noteCtrl = TextEditingController(text: existing?.note ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Firma ekle' : 'Firma düzenle'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Firma adı',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Telefon',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(
                  labelText: 'Not (opsiyonel)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(foodVendorServiceProvider).upsert(
            teamId: teamId,
            id: existing?.id,
            name: nameCtrl.text,
            phone: phoneCtrl.text,
            note: noteCtrl.text,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Firma kaydedildi')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'.replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = ref.watch(accentControllerProvider);
    final async = ref.watch(teamFoodVendorsProvider(teamId));

    return Scaffold(
      appBar: AppBar(title: const Text('Aperatif / yemek firmaları')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref),
        backgroundColor: accent,
        icon: const Icon(Icons.add),
        label: const Text('Firma ekle'),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (vendors) {
          if (vendors.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Henüz firma yok. Kaptan olarak isim + telefon ekleyin; '
                  'organizatör siparişte buradan arar.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: vendors.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final v = vendors[i];
              return Card(
                child: ListTile(
                  title: Text(v.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    [
                      v.phone,
                      if (v.note != null && v.note!.isNotEmpty) v.note!,
                    ].join('\n'),
                  ),
                  isThreeLine: v.note != null && v.note!.isNotEmpty,
                  trailing: PopupMenuButton<String>(
                    onSelected: (a) async {
                      if (a == 'edit') {
                        await _edit(context, ref, existing: v);
                      } else if (a == 'delete') {
                        await ref
                            .read(foodVendorServiceProvider)
                            .delete(teamId: teamId, id: v.id);
                      } else if (a == 'call') {
                        final uri = Uri(scheme: 'tel', path: v.phone);
                        await launchUrl(uri);
                      } else if (a == 'copy') {
                        await Clipboard.setData(ClipboardData(text: v.phone));
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'call', child: Text('Ara')),
                      PopupMenuItem(value: 'copy', child: Text('Numarayı kopyala')),
                      PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                      PopupMenuItem(value: 'delete', child: Text('Sil')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Organizatör ekranında hızlı ara / kopyala listesi.
class OrganizerVendorsCard extends ConsumerWidget {
  final String teamId;
  final Color accent;

  const OrganizerVendorsCard({
    super.key,
    required this.teamId,
    required this.accent,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(teamFoodVendorsProvider(teamId));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Aperatif / yemek firmaları',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              'Kaptanın kaydettiği numaralar — sipariş için ara / kopyala',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 8),
            async.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('$e'),
              data: (vendors) {
                if (vendors.isEmpty) {
                  return Text(
                    'Liste boş. Kaptan “Yemek Menüsü Admin”den firma ekleyebilir.',
                    style: TextStyle(color: Colors.grey.shade600),
                  );
                }
                return Column(
                  children: vendors.map((v) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(v.name),
                      subtitle: Text(v.phone),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Kopyala',
                            icon: const Icon(Icons.copy, size: 20),
                            onPressed: () {
                              Clipboard.setData(ClipboardData(text: v.phone));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Numara kopyalandı')),
                              );
                            },
                          ),
                          IconButton(
                            tooltip: 'Ara',
                            icon: Icon(Icons.phone, color: accent),
                            onPressed: () => launchUrl(
                              Uri(scheme: 'tel', path: v.phone),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

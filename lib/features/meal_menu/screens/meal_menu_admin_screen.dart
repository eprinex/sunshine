import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/meal_menu_models.dart';
import 'package:sunshine_life_hub/features/meal_menu/providers/meal_menu_providers.dart';
import 'package:sunshine_life_hub/features/meal_menu/services/forms_meal_parser.dart';
import 'package:sunshine_life_hub/features/meal_menu/services/meal_notification_scheduler.dart';
import 'package:sunshine_life_hub/features/meal_menu/screens/food_vendors_admin_screen.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';

class MealMenuAdminScreen extends ConsumerStatefulWidget {
  final String teamId;

  const MealMenuAdminScreen({super.key, required this.teamId});

  @override
  ConsumerState<MealMenuAdminScreen> createState() =>
      _MealMenuAdminScreenState();
}

class _MealMenuAdminScreenState extends ConsumerState<MealMenuAdminScreen> {
  final _linkController = TextEditingController();
  String _title = '';
  List<MealDay> _days = [];
  bool _loading = false;
  bool _saving = false;
  String? _error;
  bool _seeded = false;

  @override
  void dispose() {
    _linkController.dispose();
    super.dispose();
  }

  void _seedFromExisting(TeamMealMenu? menu) {
    if (_seeded || menu == null) return;
    _seeded = true;
    _linkController.text = menu.formsUrl ?? '';
    _title = menu.title;
    _days = menu.days
        .map(
          (d) => MealDay(
            dateKey: d.dateKey,
            label: d.label,
            items: d.items
                .map(
                  (i) => MealItem(
                    name: i.name,
                    imageId: i.imageId,
                    imageUrl: i.imageUrl,
                  ),
                )
                .toList(),
          ),
        )
        .toList();
  }

  Future<void> _fetchFromForms() async {
    final link = _linkController.text.trim();
    if (link.isEmpty) {
      setState(() => _error = 'Forms linkini yapıştırın');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await FormsMealParser.fetchFromUrl(link);
      setState(() {
        _title = result.title;
        _days = result.days;
        _loading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${result.days.length} gün menüsü çekildi')),
        );
      }
    } catch (e) {
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _publish({required bool publish}) async {
    if (_days.isEmpty) {
      setState(() => _error = 'Önce menüyü çekin veya ekleyin');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final menu = TeamMealMenu(
        teamId: widget.teamId,
        title: _title.isEmpty ? 'Yemek Menüsü' : _title,
        formsUrl: _linkController.text.trim().isEmpty
            ? null
            : _linkController.text.trim(),
        published: publish,
        days: _days,
      );
      await ref.read(mealMenuServiceProvider).saveMenu(menu, publish: publish);
      if (publish) {
        await MealNotificationScheduler.rescheduleForMenu(
          menu.copyWith(published: true),
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            publish
                ? 'Menü yayınlandı. Akşam 17:56 yarın, sabah 10:00 bugün bildirimi planlandı.'
                : 'Taslak kaydedildi',
          ),
        ),
      );
      if (publish) Navigator.pop(context);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _editDay(int index) {
    final day = _days[index];
    final controllers =
        day.items.map((e) => TextEditingController(text: e.name)).toList();
    final labelCtrl = TextEditingController(text: day.label);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Günü düzenle'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: labelCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Gün başlığı',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...List.generate(controllers.length, (i) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: controllers[i],
                              decoration: InputDecoration(
                                labelText: 'Yemek ${i + 1}',
                                border: const OutlineInputBorder(),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline,
                                color: Colors.red),
                            onPressed: () {
                              setDialog(() {
                                controllers[i].dispose();
                                controllers.removeAt(i);
                              });
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                  TextButton.icon(
                    onPressed: () {
                      setDialog(() {
                        controllers.add(TextEditingController());
                      });
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('Yemek ekle'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                for (final c in controllers) {
                  c.dispose();
                }
                labelCtrl.dispose();
                Navigator.pop(ctx);
              },
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () {
                setState(() {
                  _days[index] = day.copyWith(
                    label: labelCtrl.text.trim().isEmpty
                        ? day.label
                        : labelCtrl.text.trim(),
                    items: controllers
                        .map((c) => c.text.trim())
                        .where((t) => t.isNotEmpty)
                        .map((t) => MealItem(name: t))
                        .toList(),
                  );
                });
                for (final c in controllers) {
                  c.dispose();
                }
                labelCtrl.dispose();
                Navigator.pop(ctx);
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = ref.watch(accentControllerProvider);
    final team = ref.watch(teamControllerProvider).activeTeam;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final myRole = team?.id == widget.teamId
        ? team?.getRole(uid)
        : ref
            .watch(teamControllerProvider)
            .teams
            .where((t) => t.id == widget.teamId)
            .firstOrNull
            ?.getRole(uid);

    ref.listen(teamMealMenuProvider(widget.teamId), (_, next) {
      next.whenData(_seedFromExisting);
    });
    final existing = ref.watch(teamMealMenuProvider(widget.teamId)).asData?.value;
    _seedFromExisting(existing);

    if (myRole != TeamRole.captain) {
      return Scaffold(
        appBar: AppBar(title: const Text('Yemek Menüsü')),
        body: const Center(child: Text('Bu alan yalnızca kaptan içindir.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yemek Menüsü (Admin)'),
        actions: [
          IconButton(
            tooltip: 'Firmalar',
            icon: const Icon(Icons.storefront_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FoodVendorsAdminScreen(teamId: widget.teamId),
                ),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      FoodVendorsAdminScreen(teamId: widget.teamId),
                ),
              );
            },
            icon: const Icon(Icons.storefront_outlined),
            label: const Text('Aperatif / yemek firmaları (isim + telefon)'),
          ),
          const SizedBox(height: 16),
          Text(
            'Microsoft Forms linkini yapıştır → çek → gerekirse düzelt → Uygula.',
            style: TextStyle(color: Colors.grey.shade700, height: 1.35),
          ),
          const SizedBox(height: 8),
          Text(
            'Bildirimler: bir gün önce 17:56 (yarın menüsü) · günü 10:00 (bugün menüsü)',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _linkController,
            decoration: const InputDecoration(
              labelText: 'Forms linki',
              hintText: 'https://forms.office.com/Pages/ResponsePage.aspx?...',
              border: OutlineInputBorder(),
            ),
            minLines: 2,
            maxLines: 4,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : _fetchFromForms,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.download_rounded),
            label: Text(_loading ? 'Çekiliyor…' : 'Listesini çek'),
            style: FilledButton.styleFrom(backgroundColor: accent),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Colors.red.shade700)),
          ],
          if (_title.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(
              _title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 12),
          ...List.generate(_days.length, (i) {
            final day = _days[i];
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(
                  day.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  day.foodItems.map((e) => e.name).join('\n'),
                  style: const TextStyle(height: 1.35),
                ),
                isThreeLine: true,
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _editDay(i),
                ),
              ),
            );
          }),
          if (_days.isNotEmpty) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _saving ? null : () => _publish(publish: false),
              child: const Text('Taslak kaydet'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _saving ? null : () => _publish(publish: true),
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.publish_rounded),
              label: Text(_saving ? 'Kaydediliyor…' : 'Uygula ve planla'),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                minimumSize: const Size.fromHeight(48),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Yayın: ${DateFormat('dd.MM.yyyy HH:mm').format(DateTime.now())}',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

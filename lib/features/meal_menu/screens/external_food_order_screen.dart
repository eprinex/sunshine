import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/external_food_order_models.dart';
import 'package:sunshine_life_hub/features/meal_menu/providers/meal_menu_providers.dart';
import 'package:sunshine_life_hub/features/meal_menu/screens/food_vendors_admin_screen.dart';
import 'package:sunshine_life_hub/features/meal_menu/screens/order_wizard_panel.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/services/diagnostics/app_error_reporter.dart';

class ExternalFoodOrderScreen extends ConsumerStatefulWidget {
  final String teamId;
  final String dateKey;
  final String dayLabel;
  /// Açılışta taslak yoksa otomatik organizatör taslak oluştur.
  final bool autoCreateAsOrganizer;

  const ExternalFoodOrderScreen({
    super.key,
    required this.teamId,
    required this.dateKey,
    required this.dayLabel,
    this.autoCreateAsOrganizer = false,
  });

  @override
  ConsumerState<ExternalFoodOrderScreen> createState() =>
      _ExternalFoodOrderScreenState();
}

class _ExternalFoodOrderScreenState
    extends ConsumerState<ExternalFoodOrderScreen> {
  final _money = NumberFormat.currency(locale: 'tr_TR', symbol: '₺');
  bool _busy = false;
  String? _lastError;
  bool _autoCreateAttempted = false;

  ExternalOrderKey get _key =>
      ExternalOrderKey(widget.teamId, widget.dateKey);

  void _invalidateOrderProviders() {
    ref.invalidate(externalFoodOrderProvider(_key));
    ref.invalidate(teamOpenExternalOrderProvider(widget.teamId));
  }

  Future<void> _run(Future<void> Function() action, {String? successMsg}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _lastError = null;
    });
    try {
      await action();
      if (!mounted) return;
      if (successMsg != null) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Tamam'),
            content: Text(successMsg),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tamam'),
              ),
            ],
          ),
        );
      }
    } catch (e, st) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      AppErrorReporter.record(
        source: 'external_food_order',
        message: msg,
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      setState(() => _lastError = msg);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Hata'),
          content: SingleChildScrollView(child: Text(msg)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Tamam'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createDraft() async {
    final user = FirebaseAuth.instance.currentUser;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!
        : (user?.email ?? 'Üye');
    await ref.read(externalFoodOrderServiceProvider).createDraft(
          teamId: widget.teamId,
          dateKey: widget.dateKey,
          organizerName: name,
        );
  }

  @override
  Widget build(BuildContext context) {
    final accent = ref.watch(accentControllerProvider);
    final orderAsync = ref.watch(externalFoodOrderProvider(_key));
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    ref.listen(externalFoodOrderProvider(_key), (prev, next) {
      if (!widget.autoCreateAsOrganizer || _autoCreateAttempted || _busy) return;
      if (next.isLoading) return;
      if (next.value != null) return;
      _autoCreateAttempted = true;
      _run(_createDraft);
    });

    return Scaffold(
      appBar: AppBar(
        title: Text('Dışarı yemek · ${widget.dayLabel}'),
      ),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (order) {
          if (order == null) {
            return _EmptyCreate(
              busy: _busy,
              accent: accent,
              lastError: _lastError,
              onCreate: () => _run(_createDraft),
            );
          }
          final isOrg = order.organizerUid == uid;
          final team = ref.watch(teamControllerProvider).activeTeam;
          final teamMembers = team?.id == widget.teamId
              ? team!.memberList
              : (ref
                      .watch(teamControllerProvider)
                      .teams
                      .where((t) => t.id == widget.teamId)
                      .firstOrNull
                      ?.memberList ??
                  const []);

          Widget header() => Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StatusBanner(order: order),
                    const SizedBox(height: 10),
                    _OrganizerErrorPanel(
                      lastError: _lastError,
                      onClear: () => setState(() => _lastError = null),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Organizatör: ${order.organizerName}',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                    if (order.showIban)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (order.ibanHolderName.isNotEmpty)
                            Text(
                              'Hesap: ${order.ibanHolderName}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          Row(
                            children: [
                              Expanded(
                                child: SelectableText(
                                  'IBAN: ${order.iban}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Kopyala',
                                icon: const Icon(Icons.copy, size: 20),
                                onPressed: () {
                                  Clipboard.setData(
                                      ClipboardData(text: order.iban));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text('IBAN kopyalandı')),
                                  );
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                  ],
                ),
              );

          if (isOrg) {
            return DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  header(),
                  TabBar(
                    labelColor: accent,
                    indicatorColor: accent,
                    tabs: const [
                      Tab(text: 'Organizatör paneli'),
                      Tab(text: 'Panel takibi'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            _OrganizerCatalogEditor(
                              order: order,
                              money: _money,
                              busy: _busy,
                              accent: accent,
                              onSave: (catalog, iban) => _run(
                                () async {
                                  await ref
                                      .read(externalFoodOrderServiceProvider)
                                      .saveCatalog(
                                        teamId: widget.teamId,
                                        dateKey: widget.dateKey,
                                        catalog: catalog,
                                        iban: iban,
                                      );
                                },
                                successMsg: 'Taslak kaydedildi.',
                              ),
                              onSaveAndOpen: (catalog, iban) => _run(
                                () async {
                                  await ref
                                      .read(externalFoodOrderServiceProvider)
                                      .saveAndOpen(
                                        teamId: widget.teamId,
                                        dateKey: widget.dateKey,
                                        catalog: catalog,
                                        iban: iban,
                                      );
                                },
                                successMsg:
                                    'Talep açıldı — takıma bildirim gitti. Sipariş seçebilirsiniz.',
                              ),
                              onCloseDraft: () => _run(
                                () async {
                                  await ref
                                      .read(externalFoodOrderServiceProvider)
                                      .closeToDraft(
                                        teamId: widget.teamId,
                                        dateKey: widget.dateKey,
                                      );
                                },
                                successMsg:
                                    'Talep kapatıldı, tekrar taslak oldu.',
                              ),
                              onCancelDelete: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Talebi iptal et'),
                                    content: const Text(
                                      'Talep ve tüm katılımlar silinir. '
                                      'Başka biri yeniden talep açabilir.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        child: const Text('Vazgeç'),
                                      ),
                                      FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: Colors.red,
                                        ),
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        child: const Text('İptal et / sil'),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok != true) return;
                                await _run(
                                  () async {
                                    await ref
                                        .read(externalFoodOrderServiceProvider)
                                        .cancelAndDelete(
                                          teamId: widget.teamId,
                                          dateKey: widget.dateKey,
                                        );
                                  },
                                  successMsg:
                                      'Talep iptal edildi. Takım yeniden talep açabilir.',
                                );
                                _invalidateOrderProviders();
                                if (mounted) Navigator.pop(context);
                              },
                            ),
                            if (order.isOpen) ...[
                              const SizedBox(height: 16),
                              OrderWizardPanel(
                                order: order,
                                uid: uid,
                                money: _money,
                                accent: accent,
                                busy: _busy,
                                title: 'Senin siparişin (organizatör)',
                                onSubmit: (p) => _run(() async {
                                  await ref
                                      .read(externalFoodOrderServiceProvider)
                                      .upsertParticipation(
                                        teamId: widget.teamId,
                                        dateKey: widget.dateKey,
                                        participant: p,
                                      );
                                }),
                                onLeave: () => _run(() async {
                                  await ref
                                      .read(externalFoodOrderServiceProvider)
                                      .leaveOrder(
                                        teamId: widget.teamId,
                                        dateKey: widget.dateKey,
                                        uid: uid,
                                      );
                                }),
                              ),
                            ] else ...[
                              const SizedBox(height: 12),
                              Card(
                                color: Colors.orange.withValues(alpha: 0.12),
                                child: const Padding(
                                  padding: EdgeInsets.all(14),
                                  child: Text(
                                    'Fiyatları gir → “Kaydet ve talebi aç”. '
                                    'IBAN, firmaya sipariş verdikten sonra '
                                    'Panel takibinden paylaşılır.',
                                    style: TextStyle(height: 1.35),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 32),
                          ],
                        ),
                        ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            _ProgressCard(order: order, accent: accent),
                            const SizedBox(height: 12),
                            if (order.isOpen)
                              _FirmOrderedActionCard(
                                order: order,
                                busy: _busy,
                                accent: accent,
                                onSaveIban: (iban, holder) => _run(() async {
                                  await ref
                                      .read(externalFoodOrderServiceProvider)
                                      .updateIban(
                                        teamId: widget.teamId,
                                        dateKey: widget.dateKey,
                                        iban: iban,
                                        ibanHolderName: holder,
                                      );
                                }, successMsg: 'IBAN kaydedildi.'),
                                onMarkOrdered: (iban, holder) => _run(() async {
                                  await ref
                                      .read(externalFoodOrderServiceProvider)
                                      .markFirmOrdered(
                                        teamId: widget.teamId,
                                        dateKey: widget.dateKey,
                                        iban: iban,
                                        ibanHolderName: holder,
                                      );
                                },
                                    successMsg:
                                        'Sipariş kilitlendi — IBAN takıma bildirildi.'),
                              ),
                            if (order.isOpen) const SizedBox(height: 12),
                            _FirmOrderSummaryCard(
                              order: order,
                              accent: accent,
                            ),
                            const SizedBox(height: 12),
                            OrganizerVendorsCard(
                              teamId: widget.teamId,
                              accent: accent,
                            ),
                            if (order.acceptsOrders) ...[
                              const SizedBox(height: 12),
                              _AddGuestCard(
                                order: order,
                                money: _money,
                                accent: accent,
                                busy: _busy,
                                onAdd: (p) => _run(() async {
                                  await ref
                                      .read(externalFoodOrderServiceProvider)
                                      .addGuestParticipant(
                                        teamId: widget.teamId,
                                        dateKey: widget.dateKey,
                                        participant: p,
                                      );
                                }, successMsg: 'Misafir siparişi eklendi.'),
                              ),
                            ],
                            const SizedBox(height: 12),
                            _WaitingCard(
                              order: order,
                              teamMembers: teamMembers,
                              accent: accent,
                            ),
                            const SizedBox(height: 12),
                            _EveryoneList(order: order, money: _money),
                            const SizedBox(height: 12),
                            _OrganizerPayments(
                              order: order,
                              money: _money,
                              accent: accent,
                              onTogglePaid: (p, paid) => _run(() async {
                                await ref
                                    .read(externalFoodOrderServiceProvider)
                                    .setPaid(
                                      teamId: widget.teamId,
                                      dateKey: widget.dateKey,
                                      uid: p.uid,
                                      paid: paid,
                                    );
                              }),
                            ),
                            const SizedBox(height: 32),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              header(),
              const SizedBox(height: 16),
              OrderWizardPanel(
                order: order,
                uid: uid,
                money: _money,
                accent: accent,
                busy: _busy,
                onSubmit: (p) => _run(() async {
                  await ref
                      .read(externalFoodOrderServiceProvider)
                      .upsertParticipation(
                        teamId: widget.teamId,
                        dateKey: widget.dateKey,
                        participant: p,
                      );
                }),
                onLeave: () => _run(() async {
                  await ref.read(externalFoodOrderServiceProvider).leaveOrder(
                        teamId: widget.teamId,
                        dateKey: widget.dateKey,
                        uid: uid,
                      );
                }),
              ),
              const SizedBox(height: 32),
            ],
          );
        },
      ),
    );
  }
}
class _OrganizerErrorPanel extends StatelessWidget {
  final String? lastError;
  final VoidCallback onClear;

  const _OrganizerErrorPanel({
    required this.lastError,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<AppErrorEntry>>(
      valueListenable: AppErrorReporter.entries,
      builder: (context, entries, _) {
        final mealErrors = entries
            .where((e) => e.source == 'external_food_order')
            .toList()
            .reversed
            .take(3)
            .toList();
        if (lastError == null && mealErrors.isEmpty) {
          return const SizedBox.shrink();
        }
        return Card(
          color: Colors.red.withValues(alpha: 0.1),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.bug_report, color: Colors.redAccent, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Sistem / talep hataları',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (lastError != null)
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: onClear,
                      ),
                  ],
                ),
                if (lastError != null)
                  Text(lastError!, style: const TextStyle(height: 1.35)),
                for (final e in mealErrors)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '• ${e.message}',
                      style: TextStyle(fontSize: 12, color: Colors.red.shade300),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EmptyCreate extends StatelessWidget {
  final bool busy;
  final Color accent;
  final String? lastError;
  final VoidCallback onCreate;

  const _EmptyCreate({
    required this.busy,
    required this.accent,
    required this.onCreate,
    this.lastError,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delivery_dining, size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text(
              'Bu gün için dışarı yemek talebi yok.',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'Talebi sen açarsan fiyatları girersin; takım katılır. '
              'Takımda aynı anda yalnızca 1 açık talep olabilir.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
            if (lastError != null) ...[
              const SizedBox(height: 12),
              Text(
                lastError!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.red.shade300),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: busy ? null : onCreate,
              style: FilledButton.styleFrom(backgroundColor: accent),
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add),
              label: const Text('Yemek organizatörü ol'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final ExternalFoodOrder order;
  const _StatusBanner({required this.order});

  @override
  Widget build(BuildContext context) {
    final (label, color) = order.firmOrdered
        ? ('Sipariş verildi — kilitli', Colors.teal)
        : switch (order.status) {
            ExternalOrderStatus.draft => (
                'Taslak — fiyat düzenleniyor',
                Colors.orange
              ),
            ExternalOrderStatus.open => ('Açık — katılım var', Colors.green),
            ExternalOrderStatus.closed => ('Kapalı', Colors.grey),
          };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _OrganizerCatalogEditor extends StatefulWidget {
  final ExternalFoodOrder order;
  final NumberFormat money;
  final bool busy;
  final Color accent;
  final void Function(List<CatalogItem> catalog, String iban) onSave;
  final void Function(List<CatalogItem> catalog, String iban) onSaveAndOpen;
  final VoidCallback onCloseDraft;
  final VoidCallback onCancelDelete;

  const _OrganizerCatalogEditor({
    required this.order,
    required this.money,
    required this.busy,
    required this.accent,
    required this.onSave,
    required this.onSaveAndOpen,
    required this.onCloseDraft,
    required this.onCancelDelete,
  });

  @override
  State<_OrganizerCatalogEditor> createState() =>
      _OrganizerCatalogEditorState();
}

class _OrganizerCatalogEditorState extends State<_OrganizerCatalogEditor> {
  late List<CatalogItem> _catalog;
  late TextEditingController _iban;
  final Map<String, TextEditingController> _priceCtrls = {};

  @override
  void initState() {
    super.initState();
    _catalog = ExternalFoodOrder.normalizeCatalog(
      widget.order.catalog.map((e) => e.copyWith()).toList(),
    );
    _iban = TextEditingController(text: widget.order.iban);
    _rebuildPriceCtrls();
  }

  void _rebuildPriceCtrls() {
    for (final c in _priceCtrls.values) {
      c.dispose();
    }
    _priceCtrls.clear();
    for (final item in _catalog) {
      for (final key in _keysFor(item)) {
        final id = '${item.id}::$key';
        _priceCtrls[id] = TextEditingController(
          text: _fmt(item.prices[key]),
        );
      }
    }
  }

  List<String> _keysFor(CatalogItem item) {
    switch (item.sizeMode) {
      case CatalogSizeMode.none:
      case CatalogSizeMode.colaShared:
        return const ['default'];
      case CatalogSizeMode.ekmek:
        return const ['yarim', 'uc_ceyrek', 'tam'];
      case CatalogSizeMode.ayran:
        return const ['kucuk', 'buyuk'];
    }
  }

  String _fmt(double? v) {
    if (v == null || v <= 0) return '';
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toStringAsFixed(2);
  }

  String _labelForKey(String key) {
    switch (key) {
      case 'yarim':
        return 'Yarım';
      case 'uc_ceyrek':
        return 'Üç çeyrek';
      case 'tam':
        return 'Tam';
      case 'kucuk':
        return 'Küçük';
      case 'buyuk':
        return 'Büyük';
      default:
        return 'Fiyat';
    }
  }

  List<CatalogItem> _collectCatalog() {
    return _catalog.map((item) {
      final prices = <String, double>{};
      for (final key in _keysFor(item)) {
        final raw = _priceCtrls['${item.id}::$key']?.text.trim() ?? '';
        final v = double.tryParse(raw.replaceAll(',', '.')) ?? 0;
        if (v > 0) prices[key] = v;
      }
      return item.copyWith(prices: prices);
    }).toList();
  }

  void _addCustomFood() {
    final nameCtrl = TextEditingController();
    var ekmek = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Özel yemek ekle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Yemek adı',
                  border: OutlineInputBorder(),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Porsiyonlu (yarım / üç çeyrek / tam)'),
                value: ekmek,
                onChanged: (v) => setD(() => ekmek = v ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final id =
                    'custom_${DateTime.now().millisecondsSinceEpoch}';
                setState(() {
                  _catalog = [
                    ..._catalog,
                    CatalogItem(
                      id: id,
                      name: name,
                      kind: CatalogKind.food,
                      sizeMode: ekmek
                          ? CatalogSizeMode.ekmek
                          : CatalogSizeMode.none,
                    ),
                  ];
                  _rebuildPriceCtrls();
                });
                Navigator.pop(ctx);
              },
              child: const Text('Ekle'),
            ),
          ],
        ),
      ),
    );
  }

  void _loadDefaultCatalog() {
    setState(() {
      _catalog = ExternalFoodOrder.defaultCatalog();
      _rebuildPriceCtrls();
    });
  }

  @override
  void dispose() {
    _iban.dispose();
    for (final c in _priceCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = widget.order.isDraft;
    final locked = widget.order.firmOrdered;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '1) Fiyatları gir  2) Talebi aç  3) Takip → sipariş verildi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              canEdit
                  ? 'Döner / et döner / köfte / tost: yarım · üç çeyrek · tam. '
                      'IBAN sonra Panel takibinden paylaşılır.'
                  : locked
                      ? 'Firma siparişi verildi — fiyatlar ve katılımlar kilitli.'
                      : 'Talep açıkken fiyatlar kilitli. Takip sekmesinden izle.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            if (canEdit) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _iban,
                decoration: const InputDecoration(
                  labelText: 'IBAN (isteğe bağlı — Panel takibinde de girilir)',
                  hintText: 'TRxx xxxx ...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 12),
            ..._catalog.map((item) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    ..._keysFor(item).map((key) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: TextField(
                          controller: _priceCtrls['${item.id}::$key'],
                          enabled: canEdit,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: _labelForKey(key),
                            suffixText: '₺',
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              );
            }),
            if (canEdit) ...[
              OutlinedButton.icon(
                onPressed: _loadDefaultCatalog,
                icon: const Icon(Icons.restart_alt),
                label: const Text('Varsayılan listeyi yükle'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _addCustomFood,
                icon: const Icon(Icons.add),
                label: const Text('Farklı yemek ekle'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: widget.busy
                    ? null
                    : () => widget.onSave(_collectCatalog(), _iban.text),
                style: FilledButton.styleFrom(backgroundColor: widget.accent),
                child: const Text('Taslağı kaydet'),
              ),
              const SizedBox(height: 8),
              FilledButton.tonal(
                onPressed: widget.busy
                    ? null
                    : () =>
                        widget.onSaveAndOpen(_collectCatalog(), _iban.text),
                child: const Text('Kaydet ve talebi aç (yayımla)'),
              ),
            ] else if (!locked) ...[
              FilledButton(
                onPressed: widget.busy ? null : widget.onCloseDraft,
                style: FilledButton.styleFrom(backgroundColor: Colors.orange),
                child: const Text('Talebi kapat → taslağa al'),
              ),
            ],
            if (!locked) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: widget.busy ? null : widget.onCancelDelete,
                icon: const Icon(Icons.delete_forever, color: Colors.red),
                label: const Text(
                  'Talebi iptal et (sil — başkası açabilir)',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FirmOrderedActionCard extends StatefulWidget {
  final ExternalFoodOrder order;
  final bool busy;
  final Color accent;
  final void Function(String iban, String holder) onSaveIban;
  final void Function(String iban, String holder) onMarkOrdered;

  const _FirmOrderedActionCard({
    required this.order,
    required this.busy,
    required this.accent,
    required this.onSaveIban,
    required this.onMarkOrdered,
  });

  @override
  State<_FirmOrderedActionCard> createState() => _FirmOrderedActionCardState();
}

class _FirmOrderedActionCardState extends State<_FirmOrderedActionCard> {
  late TextEditingController _iban;
  late TextEditingController _holder;

  @override
  void initState() {
    super.initState();
    _iban = TextEditingController(text: widget.order.iban);
    _holder = TextEditingController(text: widget.order.ibanHolderName);
  }

  @override
  void didUpdateWidget(covariant _FirmOrderedActionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.order.iban != widget.order.iban &&
        _iban.text.trim() != widget.order.iban.trim()) {
      _iban.text = widget.order.iban;
    }
    if (oldWidget.order.ibanHolderName != widget.order.ibanHolderName &&
        _holder.text.trim() != widget.order.ibanHolderName.trim()) {
      _holder.text = widget.order.ibanHolderName;
    }
  }

  @override
  void dispose() {
    _iban.dispose();
    _holder.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_holder.text.trim().isEmpty) {
      return 'Hesap sahibi ad soyad girin.';
    }
    if (_iban.text.trim().isEmpty) {
      return 'IBAN girin.';
    }
    return null;
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.order.firmOrdered) {
      return Card(
        color: Colors.green.withValues(alpha: 0.12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Firma siparişi verildi',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 6),
              Text(
                'Siparişler kilitli. IBAN takıma bildirildi.',
                style: TextStyle(color: Colors.grey.shade700),
              ),
              if (widget.order.ibanHolderName.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Hesap: ${widget.order.ibanHolderName}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
              if (widget.order.iban.isNotEmpty) ...[
                const SizedBox(height: 4),
                SelectableText(
                  'IBAN: ${widget.order.iban}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Firmaya sipariş',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              'Firmayı arayıp siparişi verdikten sonra hesap sahibi + IBAN girin '
              've “Sipariş verildi” deyin. Katılım kapanır, bildirim gider.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _holder,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Hesap sahibi ad soyad (zorunlu)',
                hintText: 'örn. Yusuf Şeker',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _iban,
              decoration: const InputDecoration(
                labelText: 'IBAN (zorunlu)',
                hintText: 'TRxx xxxx ...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: widget.busy
                  ? null
                  : () {
                      final err = _validate();
                      if (err != null) {
                        _toast(err);
                        return;
                      }
                      widget.onSaveIban(_iban.text, _holder.text);
                    },
              child: const Text('Sadece IBAN kaydet'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: widget.busy
                  ? null
                  : () {
                      final err = _validate();
                      if (err != null) {
                        _toast(err);
                        return;
                      }
                      widget.onMarkOrdered(_iban.text, _holder.text);
                    },
              style: FilledButton.styleFrom(backgroundColor: widget.accent),
              icon: widget.busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.storefront),
              label: Text(
                widget.busy
                    ? 'İşleniyor…'
                    : 'Sipariş verildi — kilitle + IBAN bildir',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddGuestCard extends StatelessWidget {
  final ExternalFoodOrder order;
  final NumberFormat money;
  final Color accent;
  final bool busy;
  final void Function(OrderParticipant p) onAdd;

  const _AddGuestCard({
    required this.order,
    required this.money,
    required this.accent,
    required this.busy,
    required this.onAdd,
  });

  Future<void> _openDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    String? foodId =
        order.visibleFoods.isNotEmpty ? order.visibleFoods.first.id : null;
    EkmekSize portion = EkmekSize.tam;
    AyranSize? ayran;
    var cola = false;
    var pay = PaymentMethod.cash;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          final item = order.itemById(foodId);
          return AlertDialog(
            title: const Text('Misafir siparişi ekle'),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 340,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Ad soyad',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: foodId,
                      decoration: const InputDecoration(
                        labelText: 'Yemek',
                        border: OutlineInputBorder(),
                      ),
                      items: order.visibleFoods
                          .map(
                            (f) => DropdownMenuItem(
                              value: f.id,
                              child: Text(f.name),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setD(() {
                        foodId = v;
                        portion = EkmekSize.tam;
                      }),
                    ),
                    if (item?.sizeMode == CatalogSizeMode.ekmek) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: EkmekSize.values.map((s) {
                          return ChoiceChip(
                            label: Text(s.label),
                            selected: portion == s,
                            onSelected: (_) => setD(() => portion = s),
                          );
                        }).toList(),
                      ),
                    ],
                    if (order.ayranVisible) ...[
                      const SizedBox(height: 8),
                      const Text('Ayran'),
                      Wrap(
                        spacing: 6,
                        children: [
                          ChoiceChip(
                            label: const Text('Yok'),
                            selected: ayran == null,
                            onSelected: (_) => setD(() => ayran = null),
                          ),
                          ChoiceChip(
                            label: const Text('Küçük'),
                            selected: ayran == AyranSize.kucuk,
                            onSelected: (_) =>
                                setD(() => ayran = AyranSize.kucuk),
                          ),
                          ChoiceChip(
                            label: const Text('Büyük'),
                            selected: ayran == AyranSize.buyuk,
                            onSelected: (_) =>
                                setD(() => ayran = AyranSize.buyuk),
                          ),
                        ],
                      ),
                    ],
                    if (order.colaVisible)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('2,5 lt Kola'),
                        value: cola,
                        onChanged: (v) => setD(() => cola = v),
                      ),
                    const SizedBox(height: 8),
                    SegmentedButton<PaymentMethod>(
                      segments: const [
                        ButtonSegment(
                          value: PaymentMethod.cash,
                          label: Text('Nakit'),
                        ),
                        ButtonSegment(
                          value: PaymentMethod.card,
                          label: Text('IBAN'),
                        ),
                      ],
                      selected: {pay},
                      onSelectionChanged: (s) => setD(() => pay = s.first),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Kaydet'),
              ),
            ],
          );
        },
      ),
    );

    if (ok != true) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty || foodId == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ad soyad ve yemek zorunlu')),
        );
      }
      return;
    }
    final item = order.itemById(foodId);
    onAdd(
      OrderParticipant(
        uid: OrderParticipant.newGuestId(),
        displayName: name,
        foodItemId: foodId,
        ekmekSize:
            item?.sizeMode == CatalogSizeMode.ekmek ? portion : null,
        ayranSize: ayran,
        wantsCola: cola,
        paymentMethod: pay,
        isGuest: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Misafir / takım dışı kişi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              'Uygulamada olmayan biri için ad soyad + sipariş ekle.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: busy ? null : () => _openDialog(context),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Elle kişi ekle'),
            ),
          ],
        ),
      ),
    );
  }
}

class _WaitingCard extends StatelessWidget {
  final ExternalFoodOrder order;
  final List<TeamMember> teamMembers;
  final Color accent;

  const _WaitingCard({
    required this.order,
    required this.teamMembers,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final completedUids =
        order.participants.where((p) => p.isComplete).map((p) => p.uid).toSet();
    final incompleteParticipants =
        order.participants.where((p) => !p.isComplete).toList();
    final notJoined = teamMembers
        .where((m) => !completedUids.contains(m.uid))
        .where((m) => !order.participants.any((p) => p.uid == m.uid))
        .toList();

    final done = order.completedCount;
    final teamTotal = teamMembers.length;
    final allDone = teamTotal > 0 && done >= teamTotal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kim verdi / kim vermedi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              allDone
                  ? 'Herkes siparişini tamamladı ($done / $teamTotal).'
                  : '$done kişi tamamladı'
                      '${notJoined.isNotEmpty ? ' · ${notJoined.length} kişi henüz yok' : ''}'
                      '${incompleteParticipants.isNotEmpty ? ' · ${incompleteParticipants.length} eksik seçim' : ''}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: allDone ? Colors.green : Colors.orange.shade800,
              ),
            ),
            if (incompleteParticipants.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Kayıtlı ama seçim eksik:',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              ...incompleteParticipants.map(
                (p) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.hourglass_empty, color: Colors.orange),
                  title: Text(p.displayName),
                  subtitle: const Text('Siparişini tamamlamadı'),
                ),
              ),
            ],
            if (notJoined.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Henüz sipariş vermeyenler:',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              ...notJoined.map(
                (m) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.person_off_outlined, color: accent),
                  title: Text(m.displayName),
                ),
              ),
            ],
            if (incompleteParticipants.isEmpty && notJoined.isEmpty && done > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Eksik kimse görünmüyor.',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  final ExternalFoodOrder order;
  final Color accent;

  const _ProgressCard({required this.order, required this.accent});

  @override
  Widget build(BuildContext context) {
    final done = order.completedCount;
    final waiting = order.waitingCount;
    final totalJoined = order.participants.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Katılım takibi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              '$done kişi sipariş verdi'
              '${waiting > 0 ? ' · $waiting eksik seçim' : ''}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            if (totalJoined > 0) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (done / totalJoined).clamp(0.0, 1.0),
                  minHeight: 10,
                  color: accent,
                  backgroundColor: accent.withValues(alpha: 0.15),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Kayıtlı katılım: $totalJoined',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }
}

class _FirmOrderSummaryCard extends StatelessWidget {
  final ExternalFoodOrder order;
  final Color accent;

  const _FirmOrderSummaryCard({required this.order, required this.accent});

  @override
  Widget build(BuildContext context) {
    final lines = order.firmOrderSummary();
    final text = order.firmOrderSummaryText();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Firmaya sipariş özeti',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
                IconButton(
                  tooltip: 'Kopyala',
                  icon: Icon(Icons.copy, color: accent),
                  onPressed: lines.isEmpty
                      ? null
                      : () {
                          Clipboard.setData(ClipboardData(text: text));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Sipariş özeti kopyalandı')),
                          );
                        },
                ),
              ],
            ),
            Text(
              'Örn. Et döner ×3 — telefonda okumak için',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 10),
            if (lines.isEmpty)
              Text('Henüz tamamlanmış sipariş yok',
                  style: TextStyle(color: Colors.grey.shade600))
            else
              ...lines.map(
                (l) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Icon(Icons.restaurant, size: 18, color: accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l.display,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OrganizerPayments extends StatelessWidget {
  final ExternalFoodOrder order;
  final NumberFormat money;
  final Color accent;
  final void Function(OrderParticipant p, bool paid) onTogglePaid;

  const _OrganizerPayments({
    required this.order,
    required this.money,
    required this.accent,
    required this.onTogglePaid,
  });

  @override
  Widget build(BuildContext context) {
    if (order.participants.isEmpty) {
      return const Text('Henüz katılan yok.');
    }
    final unpaid = order.participants.where((p) => !p.paid).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ödeme takibi',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(
              'Ödemesi kalan: ${unpaid.length} / ${order.participants.length}',
              style: TextStyle(color: Colors.grey.shade700),
            ),
            const Divider(),
            ...order.participants.map((p) {
              final q = order.quoteFor(p);
              return CheckboxListTile(
                value: p.paid,
                onChanged: (v) => onTogglePaid(p, v ?? false),
                title: Text(p.displayName),
                subtitle: Text(
                  '${money.format(q.total)} · '
                  '${p.paymentMethod == PaymentMethod.card ? 'IBAN' : 'Nakit'}'
                  '${p.wantsCola ? ' · kola payı ${money.format(q.colaShare)}' : ''}',
                ),
                secondary: Icon(
                  p.paid ? Icons.check_circle : Icons.pending,
                  color: p.paid ? Colors.green : Colors.orange,
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _EveryoneList extends StatelessWidget {
  final ExternalFoodOrder order;
  final NumberFormat money;

  const _EveryoneList({required this.order, required this.money});

  @override
  Widget build(BuildContext context) {
    if (order.participants.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Katılanlar',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 8),
        ...order.participants.map((p) {
          final q = order.quoteFor(p);
          return ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              p.isComplete ? Icons.check_circle : Icons.hourglass_empty,
              color: p.isComplete ? Colors.green : Colors.orange,
            ),
            title: Text(p.displayName),
            subtitle: Text(
              p.isComplete
                  ? '${p.isGuest ? 'Misafir · ' : ''}${p.orderLineLabel(order)}'
                  : 'Sipariş henüz tamamlanmadı',
            ),
            trailing: Text(
              p.isComplete ? money.format(q.total) : '—',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          );
        }),
      ],
    );
  }
}

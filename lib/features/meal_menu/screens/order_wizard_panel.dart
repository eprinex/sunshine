import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/external_food_order_models.dart';

/// Adım adım sipariş: yemek → porsiyon → içecek → özet.
class OrderWizardPanel extends StatefulWidget {
  final ExternalFoodOrder order;
  final String uid;
  final NumberFormat money;
  final Color accent;
  final bool busy;
  final String? title;
  final void Function(OrderParticipant p) onSubmit;
  final VoidCallback? onLeave;

  const OrderWizardPanel({
    super.key,
    required this.order,
    required this.uid,
    required this.money,
    required this.accent,
    required this.busy,
    required this.onSubmit,
    this.onLeave,
    this.title,
  });

  @override
  State<OrderWizardPanel> createState() => _OrderWizardPanelState();
}

class _OrderWizardPanelState extends State<OrderWizardPanel> {
  /// 0 food, 1 portion, 2 drinks, 3 summary (after save / view)
  int _step = 0;
  bool _editing = false;

  String? _foodId;
  EkmekSize _portion = EkmekSize.tam;
  AyranSize? _ayran;
  bool _cola = false;
  PaymentMethod _pay = PaymentMethod.cash;

  OrderParticipant? _localSubmitted;

  OrderParticipant? get _existing => widget.order.participants
      .where((p) => p.uid == widget.uid)
      .cast<OrderParticipant?>()
      .firstWhere((_) => true, orElse: () => null);

  OrderParticipant? get _displayOrder => _existing ?? _localSubmitted;

  bool get _hasOrder => _displayOrder?.isComplete == true;
  bool get _locked => widget.order.firmOrdered;
  bool get _canOrder => widget.order.acceptsOrders;

  @override
  void initState() {
    super.initState();
    _hydrateFromExisting();
    if (_hasOrder && !_editing) _step = 3;
  }

  @override
  void didUpdateWidget(covariant OrderWizardPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.order.participants != widget.order.participants ||
        oldWidget.order.firmOrdered != widget.order.firmOrdered) {
      if (!_editing) {
        _hydrateFromExisting();
        if (_hasOrder) _step = 3;
      }
    }
  }

  void _hydrateFromExisting() {
    final e = _existing;
    if (e == null) return;
    _foodId = e.foodItemId;
    _portion = e.ekmekSize ?? EkmekSize.tam;
    _ayran = e.ayranSize;
    _cola = e.wantsCola;
    _pay = e.paymentMethod;
  }

  OrderParticipant _draft() {
    final user = FirebaseAuth.instance.currentUser;
    final name = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!
        : (user?.email ?? 'Üye');
    final item = widget.order.itemById(_foodId);
    return OrderParticipant(
      uid: widget.uid,
      displayName: name,
      foodItemId: _foodId,
      ekmekSize:
          item?.sizeMode == CatalogSizeMode.ekmek ? _portion : null,
      ayranSize: _ayran,
      wantsCola: _cola,
      paymentMethod: _pay,
    );
  }

  void _pickFood(String id) {
    final item = widget.order.itemById(id);
    setState(() {
      _foodId = id;
      if (item?.sizeMode == CatalogSizeMode.ekmek) {
        _step = 1;
      } else {
        _step = 2;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_canOrder && !_hasOrder) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text(
            widget.order.isDraft
                ? 'Talep henüz açılmadı.'
                : widget.order.firmOrdered
                    ? 'Siparişler kilitlendi (firma siparişi verildi).'
                    : 'Talep kapalı.',
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ),
      );
    }

    // Özet görünümü (sipariş sonrası)
    if (_hasOrder && !_editing && _step == 3) {
      return _SummaryCard(
        order: widget.order,
        participant: _displayOrder!,
        money: widget.money,
        accent: widget.accent,
        locked: _locked,
        onEdit: _locked
            ? null
            : () {
                setState(() {
                  _editing = true;
                  _hydrateFromExisting();
                  _step = 0;
                });
              },
        onLeave: _locked || widget.onLeave == null
            ? null
            : () {
                _localSubmitted = null;
                widget.onLeave!();
              },
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title ??
                  (_editing ? 'Siparişi düzenle' : 'Bende varım'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            _StepDots(step: _step, accent: widget.accent),
            const SizedBox(height: 12),
            if (_step == 0) _buildFoodStep(),
            if (_step == 1) _buildPortionStep(),
            if (_step == 2) _buildDrinkStep(),
            if (_step == 3 && (_editing || !_hasOrder)) _buildConfirmStep(),
          ],
        ),
      ),
    );
  }

  Widget _buildFoodStep() {
    final foods = widget.order.visibleFoods;
    if (foods.isEmpty) {
      return const Text('Henüz fiyatlı yemek yok.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Yemek seç', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        ...foods.map(
          (f) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(f.name),
            subtitle: Text(
              f.sizeMode == CatalogSizeMode.ekmek
                  ? 'Porsiyon seçilecek'
                  : widget.money.format(f.priceFor('default') ?? 0),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _pickFood(f.id),
          ),
        ),
        if (_editing)
          TextButton(
            onPressed: () => setState(() {
              _editing = false;
              _step = 3;
            }),
            child: const Text('Vazgeç'),
          ),
      ],
    );
  }

  Widget _buildPortionStep() {
    final item = widget.order.itemById(_foodId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${item?.name ?? ''} — porsiyon',
            style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        ...EkmekSize.values.map((s) {
          final price = item?.priceFor(s.priceKey) ?? 0;
          if (price <= 0) return const SizedBox.shrink();
          return RadioListTile<EkmekSize>(
            value: s,
            groupValue: _portion,
            title: Text('${s.label} — ${widget.money.format(price)}'),
            onChanged: (v) => setState(() => _portion = v ?? s),
          );
        }),
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton(
              onPressed: () => setState(() => _step = 0),
              child: const Text('Geri'),
            ),
            const Spacer(),
            FilledButton(
              onPressed: () => setState(() => _step = 2),
              style: FilledButton.styleFrom(backgroundColor: widget.accent),
              child: const Text('Devam'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDrinkStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('İçecek', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        if (widget.order.ayranVisible) ...[
          const Text('Ayran'),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Yok'),
                selected: _ayran == null,
                onSelected: (_) => setState(() => _ayran = null),
              ),
              if ((widget.order.ayranItem?.priceFor('kucuk') ?? 0) > 0)
                ChoiceChip(
                  label: Text(
                    'Küçük (${widget.money.format(widget.order.ayranItem!.priceFor('kucuk')!)})',
                  ),
                  selected: _ayran == AyranSize.kucuk,
                  onSelected: (_) =>
                      setState(() => _ayran = AyranSize.kucuk),
                ),
              if ((widget.order.ayranItem?.priceFor('buyuk') ?? 0) > 0)
                ChoiceChip(
                  label: Text(
                    'Büyük (${widget.money.format(widget.order.ayranItem!.priceFor('buyuk')!)})',
                  ),
                  selected: _ayran == AyranSize.buyuk,
                  onSelected: (_) =>
                      setState(() => _ayran = AyranSize.buyuk),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (widget.order.colaVisible)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('2,5 lt Kola (paylaşım)'),
            subtitle: Text(
              'Şişe ${widget.money.format(widget.order.colaItem?.priceFor('default') ?? 0)} — '
              'pay kişi sayısına göre bölünür',
            ),
            value: _cola,
            onChanged: (v) => setState(() => _cola = v),
          ),
        if (!widget.order.ayranVisible && !widget.order.colaVisible)
          Text('İçecek tanımlı değil',
              style: TextStyle(color: Colors.grey.shade600)),
        const SizedBox(height: 12),
        Row(
          children: [
            TextButton(
              onPressed: () {
                final item = widget.order.itemById(_foodId);
                setState(() {
                  _step = item?.sizeMode == CatalogSizeMode.ekmek ? 1 : 0;
                });
              },
              child: const Text('Geri'),
            ),
            const Spacer(),
            FilledButton(
              onPressed: () => setState(() {
                _editing = true;
                _step = 3;
              }),
              style: FilledButton.styleFrom(backgroundColor: widget.accent),
              child: const Text('Devam'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildConfirmStep() {
    final draft = _draft();
    final q = widget.order.quoteFor(draft);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Sipariş özeti', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(draft.orderLineLabel(widget.order)),
        const SizedBox(height: 8),
        Text(
          'Toplam: ${widget.money.format(q.total)}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        if (q.colaShare > 0)
          Text(
            'Kola payı ~ ${widget.money.format(q.colaShare)} (${q.colaCount} kişi)',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        const SizedBox(height: 12),
        const Text('Ödeme şekli', style: TextStyle(fontWeight: FontWeight.w600)),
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
          selected: {_pay},
          onSelectionChanged: (s) => setState(() => _pay = s.first),
        ),
        if (widget.order.showIban) ...[
          const SizedBox(height: 10),
          if (widget.order.ibanHolderName.isNotEmpty)
            Text(
              'Hesap: ${widget.order.ibanHolderName}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  'IBAN: ${widget.order.iban}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy, size: 20),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: widget.order.iban));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('IBAN kopyalandı')),
                  );
                },
              ),
            ],
          ),
        ] else ...[
          const SizedBox(height: 8),
          Text(
            'IBAN, organizatör firmaya siparişi verdikten sonra görünecek.',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            TextButton(
              onPressed: () => setState(() => _step = 2),
              child: const Text('Geri'),
            ),
            const Spacer(),
            FilledButton(
              onPressed: widget.busy || _foodId == null
                  ? null
                  : () {
                      final d = _draft();
                      widget.onSubmit(d);
                      setState(() {
                        _localSubmitted = d;
                        _editing = false;
                        _step = 3;
                      });
                    },
              style: FilledButton.styleFrom(backgroundColor: widget.accent),
              child: Text(_hasOrder ? 'Güncelle' : 'Sipariş aç'),
            ),
          ],
        ),
      ],
    );
  }
}

class _StepDots extends StatelessWidget {
  final int step;
  final Color accent;
  const _StepDots({required this.step, required this.accent});

  @override
  Widget build(BuildContext context) {
    const labels = ['Yemek', 'Porsiyon', 'İçecek', 'Özet'];
    return Row(
      children: List.generate(4, (i) {
        final on = i <= step;
        return Expanded(
          child: Column(
            children: [
              Container(
                height: 4,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: on ? accent : Colors.grey.shade700,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                labels[i],
                style: TextStyle(
                  fontSize: 10,
                  color: on ? accent : Colors.grey,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final ExternalFoodOrder order;
  final OrderParticipant participant;
  final NumberFormat money;
  final Color accent;
  final bool locked;
  final VoidCallback? onEdit;
  final VoidCallback? onLeave;

  const _SummaryCard({
    required this.order,
    required this.participant,
    required this.money,
    required this.accent,
    required this.locked,
    this.onEdit,
    this.onLeave,
  });

  @override
  Widget build(BuildContext context) {
    final q = order.quoteFor(participant);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green.shade400),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Siparişin alındı',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              participant.orderLineLabel(order),
              style: const TextStyle(fontSize: 15, height: 1.35),
            ),
            const SizedBox(height: 8),
            Text(
              'Ödemeniz: ${money.format(q.total)}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: accent,
              ),
            ),
            Text(
              participant.paymentMethod == PaymentMethod.card
                  ? 'Ödeme: IBAN'
                  : 'Ödeme: Nakit',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            if (order.showIban) ...[
              const SizedBox(height: 8),
              if (order.ibanHolderName.isNotEmpty)
                Text(
                  'Hesap: ${order.ibanHolderName}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      'IBAN: ${order.iban}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 20),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: order.iban));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('IBAN kopyalandı')),
                      );
                    },
                  ),
                ],
              ),
            ] else
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  locked
                      ? 'IBAN yakında eklenecek.'
                      : 'IBAN, organizatör “sipariş verildi” dedikten sonra gelecek.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),
            if (locked)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Firma siparişi verildi — tutar kilitli.',
                  style: TextStyle(color: Colors.orange.shade700, fontSize: 12),
                ),
              ),
            if (onEdit != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Siparişi düzenle'),
              ),
            ],
            if (onLeave != null)
              TextButton(
                onPressed: onLeave,
                child: const Text('Vazgeç / çık'),
              ),
          ],
        ),
      ),
    );
  }
}

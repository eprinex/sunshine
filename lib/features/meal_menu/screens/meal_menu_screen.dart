import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/meal_menu_models.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/external_food_order_models.dart';
import 'package:sunshine_life_hub/features/meal_menu/providers/meal_menu_providers.dart';
import 'package:sunshine_life_hub/features/meal_menu/screens/meal_menu_admin_screen.dart';
import 'package:sunshine_life_hub/features/meal_menu/screens/external_food_order_screen.dart';
import 'package:sunshine_life_hub/features/meal_menu/services/meal_notification_scheduler.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';

class MealMenuScreen extends ConsumerStatefulWidget {
  const MealMenuScreen({super.key});

  @override
  ConsumerState<MealMenuScreen> createState() => _MealMenuScreenState();
}

class _MealMenuScreenState extends ConsumerState<MealMenuScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String? _selectedTeamId;
  final _scheduledTeams = <String>{};

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _maybeSchedule(TeamMealMenu menu) {
    if (!menu.published || _scheduledTeams.contains(menu.teamId)) return;
    _scheduledTeams.add(menu.teamId);
    MealNotificationScheduler.rescheduleForMenu(menu);
  }

  void _syncAllTeamNotifications(List<Team> teams) {
    if (teams.isEmpty) return;
    unawaited(MealNotificationScheduler.syncTeams(teams.map((t) => t.id)));
  }

  @override
  Widget build(BuildContext context) {
    final accent = ref.watch(accentControllerProvider);
    final teamState = ref.watch(teamControllerProvider);
    final teams = teamState.teams;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    if (teams.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Yemek Listesi')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Yemek listesini görmek için önce bir takıma katılın.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    _selectedTeamId ??=
        teamState.activeTeam?.id ?? teams.first.id;
    if (!teams.any((t) => t.id == _selectedTeamId)) {
      _selectedTeamId = teams.first.id;
    }

    _syncAllTeamNotifications(teams);

    final team = teams.firstWhere((t) => t.id == _selectedTeamId);
    final isCaptain = team.getRole(uid) == TeamRole.captain;
    final menuAsync = ref.watch(teamMealMenuProvider(team.id));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yemek Listesi'),
        actions: [
          if (isCaptain)
            IconButton(
              tooltip: 'Admin',
              icon: const Icon(Icons.admin_panel_settings_outlined),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MealMenuAdminScreen(teamId: team.id),
                  ),
                );
              },
            ),
        ],
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: accent,
          labelColor: accent,
          unselectedLabelColor: Colors.grey,
          tabs: const [
            Tab(text: 'Bugün'),
            Tab(text: 'Haftalık'),
          ],
        ),
      ),
      body: Column(
        children: [
          if (teams.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Takım',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _selectedTeamId,
                    items: teams
                        .map(
                          (t) => DropdownMenuItem(
                            value: t.id,
                            child: Text(t.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _selectedTeamId = v);
                    },
                  ),
                ),
              ),
            ),
          Expanded(
            child: menuAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Hata: $e')),
              data: (menu) {
                if (menu != null && menu.published) {
                  _maybeSchedule(menu);
                }
                if (menu == null || !menu.published || menu.days.isEmpty) {
                  return _EmptyMealState(
                    isCaptain: isCaptain,
                    onAdmin: isCaptain
                        ? () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    MealMenuAdminScreen(teamId: team.id),
                              ),
                            );
                          }
                        : null,
                  );
                }
                return TabBarView(
                  controller: _tabs,
                  children: [
                    _TodayTab(menu: menu, accent: accent, teamId: team.id),
                    _WeekTab(menu: menu, accent: accent, teamId: team.id),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyMealState extends StatelessWidget {
  final bool isCaptain;
  final VoidCallback? onAdmin;

  const _EmptyMealState({required this.isCaptain, this.onAdmin});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.restaurant_menu_rounded,
                size: 56, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text(
              'Henüz yayınlanmış yemek menüsü yok.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              isCaptain
                  ? 'Kaptan olarak Forms linkini ekleyip yayınlayabilirsiniz.'
                  : 'Kaptan menüyü yayınladığında burada görünecek.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
            if (onAdmin != null) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAdmin,
                icon: const Icon(Icons.link),
                label: const Text('Menü ekle / düzenle'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TodayTab extends StatelessWidget {
  final TeamMealMenu menu;
  final Color accent;
  final String teamId;

  const _TodayTab({
    required this.menu,
    required this.accent,
    required this.teamId,
  });

  @override
  Widget build(BuildContext context) {
    final today = menu.today;
    final tomorrow = menu.tomorrow;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (menu.title.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              menu.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
        if (today != null)
          _DayCard(
            day: today,
            accent: accent,
            teamId: teamId,
            badge: 'Bugün',
            highlight: true,
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Bugün için menü yok (${DateFormat('dd.MM.yyyy').format(DateTime.now())})',
                style: TextStyle(color: Colors.grey.shade700),
              ),
            ),
          ),
        const SizedBox(height: 12),
        _OrganizerFoodButton(
          teamId: teamId,
          dateKey: _dateKeyNow(),
          dayLabel: DateFormat('dd.MM.yyyy').format(DateTime.now()),
          accent: accent,
        ),
        const SizedBox(height: 8),
        _ExternalOrderButton(
          teamId: teamId,
          dateKey: _dateKeyNow(),
          dayLabel: DateFormat('dd.MM.yyyy').format(DateTime.now()),
          accent: accent,
          shortDate: DateFormat('dd.MM').format(DateTime.now()),
        ),
        if (tomorrow != null) ...[
          const SizedBox(height: 16),
          Text(
            'Yarın (akşam 17:56 hatırlatması)',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 8),
          _DayCard(
            day: tomorrow,
            accent: accent,
            teamId: teamId,
            badge: 'Yarın',
          ),
        ],
      ],
    );
  }

  String _dateKeyNow() {
    final d = DateTime.now();
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}

class _WeekTab extends StatelessWidget {
  final TeamMealMenu menu;
  final Color accent;
  final String teamId;

  const _WeekTab({
    required this.menu,
    required this.accent,
    required this.teamId,
  });

  @override
  Widget build(BuildContext context) {
    final todayKey = _dateKey(DateTime.now());
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: menu.days.length,
      itemBuilder: (context, i) {
        final day = menu.days[i];
        final isToday = day.dateKey == todayKey;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _DayCard(
            day: day,
            accent: accent,
            teamId: teamId,
            badge: isToday ? 'Bugün' : null,
            highlight: isToday,
          ),
        );
      },
    );
  }

  String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class _DayCard extends StatelessWidget {
  final MealDay day;
  final Color accent;
  final String teamId;
  final String? badge;
  final bool highlight;

  const _DayCard({
    required this.day,
    required this.accent,
    required this.teamId,
    this.badge,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final foods = day.foodItems;
    return Card(
      elevation: highlight ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: highlight ? accent.withValues(alpha: 0.55) : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    day.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                if (badge != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      badge!,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (foods.isEmpty)
              Text('Menü boş', style: TextStyle(color: Colors.grey.shade600))
            else
              ...foods.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.restaurant_rounded, size: 18, color: accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          item.name,
                          style: const TextStyle(height: 1.3, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            _ExternalOrderButton(
              teamId: teamId,
              dateKey: day.dateKey,
              dayLabel: day.label,
              accent: accent,
              shortDate: day.dateKey.length >= 10
                  ? '${day.dateKey.substring(8, 10)}.${day.dateKey.substring(5, 7)}'
                  : day.dateKey,
            ),
          ],
        ),
      ),
    );
  }
}

class _ExternalOrderButton extends ConsumerWidget {
  final String teamId;
  final String dateKey;
  final String dayLabel;
  final Color accent;
  final String shortDate;

  const _ExternalOrderButton({
    required this.teamId,
    required this.dateKey,
    required this.dayLabel,
    required this.accent,
    required this.shortDate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderAsync = ref.watch(
      externalFoodOrderProvider(ExternalOrderKey(teamId, dateKey)),
    );
    final openAsync = ref.watch(teamOpenExternalOrderProvider(teamId));
    final order = orderAsync.asData?.value;
    final openOrder = openAsync.asData?.value;
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final money = NumberFormat.currency(locale: 'tr_TR', symbol: '₺');

    // Takımda başka günde açık talep varsa → oraya yönlendir, yeni açtırma
    final otherOpen = openOrder != null && openOrder.dateKey != dateKey;
    final existsHere = order != null;
    final lockedHere = order?.firmOrdered == true;
    final lockedOther = otherOpen && openOrder.firmOrdered;

    late final String label;
    late final IconData icon;
    late final String targetDateKey;
    late final String targetLabel;
    late final VoidCallback? onPressed;

    void openScreen(String dk, String dl, {bool asOrganizer = false}) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ExternalFoodOrderScreen(
            teamId: teamId,
            dateKey: dk,
            dayLabel: dl,
            autoCreateAsOrganizer: asOrganizer,
          ),
        ),
      );
    }

    void showLockedResult(ExternalFoodOrder o) {
      final mine = o.participants
          .where((p) => p.uid == uid && p.isComplete)
          .cast<OrderParticipant?>()
          .firstWhere((_) => true, orElse: () => null);
      final isOrg = o.organizerUid == uid;

      if (isOrg) {
        openScreen(o.dateKey, o.dateKey);
        return;
      }

      if (mine != null) {
        final q = o.quoteFor(mine);
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Siparişin'),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(mine.orderLineLabel(o)),
                  const SizedBox(height: 8),
                  Text(
                    'Toplam: ${money.format(q.total)}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  if (o.showIban) ...[
                    const SizedBox(height: 10),
                    if (o.ibanHolderName.isNotEmpty)
                      Text('Hesap: ${o.ibanHolderName}'),
                    SelectableText('IBAN: ${o.iban}'),
                  ],
                ],
              ),
            ),
            actions: [
              if (o.showIban)
                TextButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: o.iban));
                    Navigator.pop(ctx);
                  },
                  child: const Text('IBAN kopyala'),
                ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tamam'),
              ),
            ],
          ),
        );
      } else {
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Sipariş verildi'),
            content: const Text(
              'Bu talebe katılmadın. Bir dahaki sefere!',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tamam'),
              ),
            ],
          ),
        );
      }
    }

    if (lockedOther) {
      label = 'Sipariş verildi (${openOrder.dateKey})';
      icon = Icons.lock_outline;
      targetDateKey = openOrder.dateKey;
      targetLabel = openOrder.dateKey;
      onPressed = () => showLockedResult(openOrder);
    } else if (otherOpen) {
      label = 'Aktif talep ${openOrder.dateKey} — katıl';
      icon = Icons.group_add_outlined;
      targetDateKey = openOrder.dateKey;
      targetLabel = openOrder.dateKey;
      onPressed = () => openScreen(targetDateKey, targetLabel);
    } else if (lockedHere) {
      label = '$shortDate · Sipariş verildi';
      icon = Icons.lock_outline;
      targetDateKey = dateKey;
      targetLabel = dayLabel;
      onPressed = () => showLockedResult(order!);
    } else if (order?.status == ExternalOrderStatus.open) {
      label = '$shortDate · Talebe katıl (açık)';
      icon = Icons.delivery_dining;
      targetDateKey = dateKey;
      targetLabel = dayLabel;
      onPressed = () => openScreen(targetDateKey, targetLabel);
    } else if (order?.status == ExternalOrderStatus.draft) {
      label = '$shortDate · Taslak talep (düzenle / aç)';
      icon = Icons.edit_note;
      targetDateKey = dateKey;
      targetLabel = dayLabel;
      onPressed = () => openScreen(targetDateKey, targetLabel);
    } else if (existsHere) {
      label = '$shortDate · Talebe git';
      icon = Icons.delivery_dining;
      targetDateKey = dateKey;
      targetLabel = dayLabel;
      onPressed = () => openScreen(targetDateKey, targetLabel);
    } else {
      label = '$shortDate · Talebe katıl / durumu gör';
      icon = Icons.group_add_outlined;
      targetDateKey = dateKey;
      targetLabel = dayLabel;
      onPressed = () => openScreen(targetDateKey, targetLabel);
    }

    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, color: accent),
      label: Text(label, textAlign: TextAlign.center),
      style: OutlinedButton.styleFrom(
        foregroundColor: accent,
        side: BorderSide(color: accent.withValues(alpha: 0.5)),
      ),
    );
  }
}

/// Fiyat girip talebi açmak için — organizatör paneline gider, taslak otomatik oluşur.
class _OrganizerFoodButton extends ConsumerWidget {
  final String teamId;
  final String dateKey;
  final String dayLabel;
  final Color accent;

  const _OrganizerFoodButton({
    required this.teamId,
    required this.dateKey,
    required this.dayLabel,
    required this.accent,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final openAsync = ref.watch(teamOpenExternalOrderProvider(teamId));
    final openOrder = openAsync.asData?.value;
    final otherOpen =
        openOrder != null && openOrder.dateKey != dateKey && !openOrder.firmOrdered;

    return FilledButton.icon(
      onPressed: otherOpen
          ? null
          : () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ExternalFoodOrderScreen(
                    teamId: teamId,
                    dateKey: dateKey,
                    dayLabel: dayLabel,
                    autoCreateAsOrganizer: true,
                  ),
                ),
              );
            },
      style: FilledButton.styleFrom(
        backgroundColor: accent,
        minimumSize: const Size(double.infinity, 48),
      ),
      icon: const Icon(Icons.restaurant_menu),
      label: Text(
        otherOpen
            ? 'Başka günde açık talep var (${openOrder.dateKey})'
            : 'Yemek organizatörü ol',
        textAlign: TextAlign.center,
      ),
    );
  }
}

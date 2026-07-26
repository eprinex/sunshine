import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/meal_menu_models.dart';
import 'package:sunshine_life_hub/features/meal_menu/models/external_food_order_models.dart';
import 'package:sunshine_life_hub/features/meal_menu/services/meal_menu_service.dart';
import 'package:sunshine_life_hub/features/meal_menu/services/external_food_order_service.dart';
import 'package:sunshine_life_hub/features/meal_menu/services/food_vendor_service.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/team_controller.dart';

final mealMenuServiceProvider = Provider<MealMenuService>((ref) {
  return MealMenuService();
});

final externalFoodOrderServiceProvider = Provider<ExternalFoodOrderService>((ref) {
  return ExternalFoodOrderService();
});

final foodVendorServiceProvider = Provider<FoodVendorService>((ref) {
  return FoodVendorService();
});

final teamFoodVendorsProvider =
    StreamProvider.family<List<FoodVendor>, String>((ref, teamId) {
  return ref.watch(foodVendorServiceProvider).watchVendors(teamId);
});

final teamMealMenuProvider =
    StreamProvider.family<TeamMealMenu?, String>((ref, teamId) {
  return ref.watch(mealMenuServiceProvider).watchMenu(teamId);
});

/// Aktif takımın yayınlanmış menüsü (yoksa null).
final activeTeamMealMenuProvider = Provider<AsyncValue<TeamMealMenu?>>((ref) {
  final team = ref.watch(teamControllerProvider).activeTeam;
  if (team == null) return const AsyncValue.data(null);
  return ref.watch(teamMealMenuProvider(team.id));
});

class ExternalOrderKey {
  final String teamId;
  final String dateKey;
  const ExternalOrderKey(this.teamId, this.dateKey);

  @override
  bool operator ==(Object other) =>
      other is ExternalOrderKey &&
      other.teamId == teamId &&
      other.dateKey == dateKey;

  @override
  int get hashCode => Object.hash(teamId, dateKey);
}

final externalFoodOrderProvider =
    StreamProvider.family<ExternalFoodOrder?, ExternalOrderKey>((ref, key) {
  return ref
      .watch(externalFoodOrderServiceProvider)
      .watchOrderLive(key.teamId, key.dateKey);
});

/// Takımda açık (open) talep — varsa yeni talep açılamaz.
final teamOpenExternalOrderProvider =
    StreamProvider.family<ExternalFoodOrder?, String>((ref, teamId) {
  return ref.watch(externalFoodOrderServiceProvider).watchOpenOrder(teamId);
});

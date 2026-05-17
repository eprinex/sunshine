import 'package:sunshine_life_hub/features/team_collab/three_d/industrial_3d_catalog.dart';

export 'package:sunshine_life_hub/features/team_collab/three_d/industrial_3d_catalog.dart';

typedef TemplateCategory = Industrial3dCategory;

class IndustrialTemplate {
  final String id;
  final String name;
  final String description;
  final Industrial3dCategory category;

  const IndustrialTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
  });

  String get categoryLabel {
    return Industrial3dCatalogItem(
      id: id,
      name: name,
      description: description,
      category: category,
    ).categoryLabel;
  }
}

final industrialTemplates = industrial3dCatalog
    .map(
      (c) => IndustrialTemplate(
        id: c.id,
        name: c.name,
        description: c.description,
        category: c.category,
      ),
    )
    .toList();

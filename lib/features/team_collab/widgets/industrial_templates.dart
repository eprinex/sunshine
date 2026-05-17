import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/templates/industrial_templates_data.dart';

class IndustrialTemplatesSheet extends ConsumerWidget {
  const IndustrialTemplatesSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grouped = <TemplateCategory, List<IndustrialTemplate>>{};
    for (final t in industrialTemplates) {
      grouped.putIfAbsent(t.category, () => []).add(t);
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      builder: (context, scrollController) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.architecture, size: 24),
                  const SizedBox(width: 8),
                  Text(
                    '3D Sanayi Şablonları',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: grouped.entries.map((entry) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          entry.value.first.categoryLabel,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      ...entry.value.map((template) => _TemplateCard(template: template)),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateCard extends ConsumerWidget {
  final IndustrialTemplate template;
  const _TemplateCard({required this.template});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final iconMap = {
      TemplateCategory.trailer: Icons.local_shipping_rounded,
      TemplateCategory.tanker: Icons.water_drop_rounded,
      TemplateCategory.productionFacility: Icons.factory_rounded,
      TemplateCategory.pipeline: Icons.plumbing_rounded,
      TemplateCategory.steelStructure: Icons.view_column_rounded,
    };

    final colorMap = {
      TemplateCategory.trailer: const Color(0xFF3B82F6),
      TemplateCategory.tanker: const Color(0xFF06B6D4),
      TemplateCategory.productionFacility: const Color(0xFF10B981),
      TemplateCategory.pipeline: const Color(0xFF6366F1),
      TemplateCategory.steelStructure: const Color(0xFF374151),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: (colorMap[template.category] ?? Colors.grey).withAlpha(30),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            iconMap[template.category] ?? Icons.category,
            color: colorMap[template.category],
          ),
        ),
        title: Text(template.name),
        subtitle: Text(
          template.description,
          style: const TextStyle(fontSize: 12),
        ),
        trailing: FilledButton.tonal(
          onPressed: () => _insertTemplate(context, ref),
          child: const Text('Ekle'),
        ),
      ),
    );
  }

  void _insertTemplate(BuildContext context, WidgetRef ref) {
    final annotations = template.buildAnnotations(const Offset(300, 300));
    final controller = ref.read(annotateControllerProvider.notifier);
    for (final annotation in annotations) {
      controller.addExternalAnnotation(annotation);
    }
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${template.name} eklendi')),
    );
  }
}

void showIndustrialTemplatesSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const IndustrialTemplatesSheet(),
  );
}

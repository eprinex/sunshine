import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collab/controllers/canvas_3d_controller.dart';
import 'package:sunshine_life_hub/features/team_collab/templates/industrial_templates_data.dart';
import 'package:sunshine_life_hub/features/team_collab/widgets/industrial_3d_viewer.dart';

class IndustrialTemplatesSheet extends ConsumerWidget {
  const IndustrialTemplatesSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final grouped = <Industrial3dCategory, List<IndustrialTemplate>>{};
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
                  const Icon(Icons.view_in_ar, size: 24),
                  const SizedBox(width: 8),
                  Text(
                    '3D Mağaza',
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

  IconData _icon() {
    switch (template.category) {
      case Industrial3dCategory.primitive:
        return Icons.view_in_ar;
      case Industrial3dCategory.pipe:
        return Icons.plumbing;
      case Industrial3dCategory.profile:
        return Icons.square_foot;
      case Industrial3dCategory.flange:
        return Icons.adjust;
      case Industrial3dCategory.mill:
        return Icons.straighten;
      case Industrial3dCategory.elbow:
        return Icons.turn_right;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(_icon(), color: Theme.of(context).colorScheme.primary),
        title: Text(template.name),
        subtitle: Text(template.description, style: const TextStyle(fontSize: 12)),
        trailing: Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => Industrial3DViewerScreen(template: template),
                ),
              ),
              child: const Text('3D'),
            ),
            FilledButton.tonal(
              onPressed: () {
                ref.read(canvas3dControllerProvider.notifier).addObject(template.id);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${template.name} eklendi')),
                );
              },
              child: const Text('Ekle'),
            ),
          ],
        ),
      ),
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

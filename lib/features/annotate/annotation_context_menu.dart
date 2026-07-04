import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';

class AnnotationContextMenu extends ConsumerWidget {
  final Annotation annotation;
  final Offset position;
  final VoidCallback onClose;

  const AnnotationContextMenu({
    super.key,
    required this.annotation,
    required this.position,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(annotateControllerProvider.notifier);
    final accentColor = ref.watch(accentControllerProvider);

    return Stack(
      children: [
        // Backdrop to close menu
        Positioned.fill(
          child: GestureDetector(
            onTap: onClose,
            child: Container(color: Colors.transparent),
          ),
        ),
        // Menu
        Positioned(
          left: position.dx,
          top: position.dy,
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(12),
            color: Theme.of(context).cardColor,
            child: Container(
              width: 220,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MenuItem(
                    icon: Icons.edit,
                    label: 'İsim Değiştir',
                    color: accentColor,
                    onTap: () {
                      onClose();
                      _showRenameDialog(context, ctrl);
                    },
                  ),
                  _MenuItem(
                    icon: Icons.palette,
                    label: 'Renk Ver',
                    color: accentColor,
                    onTap: () {
                      onClose();
                      _showColorPicker(context, ctrl);
                    },
                  ),
                  _MenuItem(
                    icon: annotation.locked ? Icons.lock_open : Icons.lock,
                    label: annotation.locked ? 'Kilidi Aç' : 'Kilitle',
                    color: accentColor,
                    onTap: () {
                      ctrl.toggleLock(annotation.id);
                      onClose();
                    },
                  ),
                  const Divider(height: 1),
                  _MenuItem(
                    icon: Icons.content_copy,
                    label: 'Kopyala',
                    color: accentColor,
                    onTap: () {
                      ctrl.toggleAnnotationSelection(annotation.id);
                      ctrl.copySelected();
                      ctrl.clearSelection();
                      onClose();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Ölçüm kopyalandı')),
                      );
                    },
                  ),
                  _MenuItem(
                    icon: Icons.drive_file_move,
                    label: 'Taşı',
                    color: accentColor,
                    onTap: () {
                      onClose();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Taşıma: Yakında')),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  _MenuItem(
                    icon: Icons.share,
                    label: 'Paylaş',
                    color: accentColor,
                    onTap: () {
                      onClose();
                      _showShareOptions(context);
                    },
                  ),
                  _MenuItem(
                    icon: Icons.picture_as_pdf,
                    label: 'PDF Dışa Aktar',
                    color: accentColor,
                    onTap: () {
                      onClose();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('PDF: Yakında')),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  _MenuItem(
                    icon: Icons.delete,
                    label: 'Sil',
                    color: Colors.red,
                    onTap: () {
                      ctrl.toggleAnnotationSelection(annotation.id);
                      ctrl.deleteSelected();
                      onClose();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showRenameDialog(BuildContext context, AnnotateController ctrl) {
    final controller = TextEditingController(text: annotation.name ?? '');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('İsim Değiştir'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Ölçüm Adı',
            hintText: 'Örn: Duvar Uzunluğu',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                ctrl.renameAnnotation(annotation.id, controller.text);
              }
              Navigator.pop(context);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  void _showColorPicker(BuildContext context, AnnotateController ctrl) {
    final colors = [
      Colors.red,
      Colors.orange,
      Colors.amber,
      Colors.yellow,
      Colors.green,
      Colors.teal,
      Colors.blue,
      Colors.indigo,
      Colors.purple,
      Colors.pink,
      Colors.brown,
      Colors.grey,
      Colors.black,
      Colors.white,
    ];

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Renk Seç'),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: colors.map((color) {
            return InkWell(
              onTap: () {
                ctrl.toggleAnnotationSelection(annotation.id);
                ctrl.changeSelectedColor(color.toARGB32());
                ctrl.clearSelection();
                Navigator.pop(context);
              },
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.grey.shade300,
                    width: 2,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
        ],
      ),
    );
  }

  void _showShareOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.image),
              title: const Text('Resim Olarak Paylaş'),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Resim paylaşımı: Yakında')),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('PDF Olarak Paylaş'),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('PDF paylaşımı: Yakında')),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.code),
              title: const Text('JSON Olarak Paylaş'),
              onTap: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('JSON paylaşımı: Yakında')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _MenuItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

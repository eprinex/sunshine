import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_controller.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';

class TrashScreen extends ConsumerStatefulWidget {
  final ProjectItem projectItem;
  
  const TrashScreen({super.key, required this.projectItem});

  @override
  ConsumerState<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends ConsumerState<TrashScreen> {
  final AnnotationStorageService _storage = AnnotationStorageService();
  List<Annotation> _trashedAnnotations = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    
    try {
      final projectData = await _storage.loadProject(widget.projectItem.id);
      if (projectData != null) {
        final now = DateTime.now();
        final trashed = <Annotation>[];
        
        // Filter deleted annotations and auto-delete expired ones
        for (final annotation in projectData.annotations) {
          if (annotation.deletedAt != null) {
            final daysSinceDeleted = now.difference(annotation.deletedAt!).inDays;
            if (daysSinceDeleted >= 30) {
              // Permanently delete expired annotations
              ref.read(annotateControllerProvider.notifier).permanentlyDeleteAnnotation(annotation.id);
            } else {
              trashed.add(annotation);
            }
          }
        }
        
        setState(() {
          _trashedAnnotations = trashed;
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
      }
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Yükleme hatası: $e')),
        );
      }
    }
  }

  Future<void> _restore(Annotation annotation) async {
    ref.read(annotateControllerProvider.notifier).restoreAnnotation(annotation.id);
    await _refresh();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_getAnnotationName(annotation)} geri yüklendi')),
      );
    }
  }

  Future<void> _permanentlyDelete(Annotation annotation) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Kalıcı Olarak Sil'),
        content: Text('${_getAnnotationName(annotation)} kalıcı olarak silinecek. Bu işlem geri alınamaz!'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kalıcı Sil'),
          ),
        ],
      ),
    );
    
    if (ok == true) {
      ref.read(annotateControllerProvider.notifier).permanentlyDeleteAnnotation(annotation.id);
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${_getAnnotationName(annotation)} kalıcı olarak silindi')),
        );
      }
    }
  }

  String _getAnnotationName(Annotation annotation) {
    if (annotation.name?.isNotEmpty == true) {
      return annotation.name!;
    }
    switch (annotation.type) {
      case AnnotationType.line:
        return 'Çizgi';
      case AnnotationType.rectangle:
        return 'Dikdörtgen';
      case AnnotationType.circle:
        return 'Daire';
      case AnnotationType.triangle:
        return 'Üçgen';
      case AnnotationType.arrow:
        return 'Ok';
      case AnnotationType.freehand:
        return 'Serbest Çizim';
      case AnnotationType.text:
        return 'Metin';
      case AnnotationType.counter:
        return 'Sayaç';
      case AnnotationType.point:
        return 'Nokta';
      case AnnotationType.angle:
        return 'Açı';
      case AnnotationType.dimension:
        return 'Ölçü';
      case AnnotationType.polygon:
        return 'Çokgen';
      case AnnotationType.polyline:
        return 'Çoklu Çizgi';
      case AnnotationType.dashedLine:
        return 'Kesikli Çizgi';
      case AnnotationType.note:
        return 'Not';
    }
  }

  IconData _getAnnotationIcon(Annotation annotation) {
    switch (annotation.type) {
      case AnnotationType.line:
        return Icons.remove;
      case AnnotationType.rectangle:
        return Icons.crop_square;
      case AnnotationType.circle:
        return Icons.circle_outlined;
      case AnnotationType.triangle:
        return Icons.change_history;
      case AnnotationType.arrow:
        return Icons.arrow_forward;
      case AnnotationType.freehand:
        return Icons.brush;
      case AnnotationType.text:
        return Icons.text_fields;
      case AnnotationType.counter:
        return Icons.numbers;
      case AnnotationType.point:
        return Icons.place;
      case AnnotationType.angle:
        return Icons.architecture;
      case AnnotationType.dimension:
        return Icons.straighten;
      case AnnotationType.polygon:
        return Icons.pentagon_outlined;
      case AnnotationType.polyline:
        return Icons.polyline;
      case AnnotationType.dashedLine:
        return Icons.more_horiz;
      case AnnotationType.note:
        return Icons.note;
    }
  }

  int _getDaysRemaining(Annotation annotation) {
    if (annotation.deletedAt == null) return 0;
    final daysSinceDeleted = DateTime.now().difference(annotation.deletedAt!).inDays;
    return 30 - daysSinceDeleted;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Silinen Ölçümler'),
        actions: [
          if (_trashedAnnotations.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_forever),
              tooltip: 'Tümünü Temizle',
              onPressed: _emptyTrash,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _trashedAnnotations.isEmpty
              ? _EmptyTrash()
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _trashedAnnotations.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final annotation = _trashedAnnotations[index];
                    final daysRemaining = _getDaysRemaining(annotation);
                    
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          _getAnnotationIcon(annotation),
                          color: Color(annotation.colorValue),
                        ),
                        title: Text(_getAnnotationName(annotation)),
                        subtitle: Text('$daysRemaining gün sonra silinecek'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.restore),
                              tooltip: 'Geri Yükle',
                              onPressed: () => _restore(annotation),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_forever, color: Colors.red),
                              tooltip: 'Kalıcı Sil',
                              onPressed: () => _permanentlyDelete(annotation),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }

  Future<void> _emptyTrash() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Çöp Kutusunu Boşalt'),
        content: const Text('Tüm silinen ölçümler kalıcı olarak silinecek. Bu işlem geri alınamaz!'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tümünü Sil'),
          ),
        ],
      ),
    );
    
    if (ok == true) {
      for (final annotation in _trashedAnnotations) {
        ref.read(annotateControllerProvider.notifier).permanentlyDeleteAnnotation(annotation.id);
      }
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Çöp kutusu boşaltıldı')),
        );
      }
    }
  }
}

class _EmptyTrash extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.delete_outline,
            size: 80,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'Silinen ölçüm yok',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Silinen ölçümler 30 gün burada saklanır',
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }
}

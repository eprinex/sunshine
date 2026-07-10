import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../controllers/task_controller.dart';
import '../models/task_item.dart';

/// Hızlı not ekleme dialog'u.
/// Açıldığında direkt içerik alanına odaklanır.
/// Sadece renk ve başlık seçimi vardır.
class QuickNoteDialog extends ConsumerStatefulWidget {
  final TaskItem? task; // Düzenleme için mevcut not
  const QuickNoteDialog({super.key, this.task});

  @override
  ConsumerState<QuickNoteDialog> createState() => _QuickNoteDialogState();
}

class _QuickNoteDialogState extends ConsumerState<QuickNoteDialog> {
  late TextEditingController _titleCtrl;
  late TextEditingController _contentCtrl;
  late Color _color;
  final FocusNode _contentFocus = FocusNode();

  static const _noteColors = [
    Color(0xFFFFF9C4), // Sarı
    Color(0xFFE8F5E9), // Yeşil
    Color(0xFFE3F2FD), // Mavi
    Color(0xFFFCE4EC), // Pembe
    Color(0xFFF3E5F5), // Mor
    Color(0xFFE0F7FA), // Turkuaz
    Color(0xFFFFF3E0), // Turuncu
    Color(0xFFF1F8E9), // Açık yeşil
  ];

  static const _noteColorsDark = [
    Color(0xFF5D5000), // Sarı koyu
    Color(0xFF1B5E20), // Yeşil koyu
    Color(0xFF0D47A1), // Mavi koyu
    Color(0xFF880E4F), // Pembe koyu
    Color(0xFF4A148C), // Mor koyu
    Color(0xFF006064), // Turkuaz koyu
    Color(0xFFE65100), // Turuncu koyu
    Color(0xFF33691E), // Açık yeşil koyu
  ];

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.task?.title ?? '');
    _contentCtrl = TextEditingController(text: widget.task?.description ?? '');
    _color = widget.task?.color ?? _noteColors[0];

    // Açıldığında içerik alanına odaklan
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _contentFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _contentFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final content = _contentCtrl.text.trim();
    final title = _titleCtrl.text.trim();

    // En az içerik veya başlık olmalı
    if (content.isEmpty && title.isEmpty) return;

    final controller = ref.read(taskControllerProvider.notifier);
    final activeFolder = ref.read(taskControllerProvider).activeFolder;
    final item = TaskItem(
      id: widget.task?.id ?? '',
      title: title.isNotEmpty ? title : (content.length > 40 ? '${content.substring(0, 40)}...' : content),
      description: content.isEmpty ? null : content,
      type: TaskType.note,
      color: _color,
      folder: widget.task?.folder ?? activeFolder,
      createdAt: widget.task?.createdAt ?? DateTime.now(),
      isCompleted: widget.task?.isCompleted ?? false,
    );

    if (widget.task == null) {
      await controller.addTask(item);
    } else {
      await controller.updateTask(widget.task!.id, item);
    }

    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = isDark ? _noteColorsDark : _noteColors;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
      child: Container(
        decoration: BoxDecoration(
          color: _color,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ─── BAŞLIK ALANI ─────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: TextField(
                controller: _titleCtrl,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : Colors.grey[900],
                ),
                decoration: InputDecoration(
                  hintText: 'Başlık (isteğe bağlı)',
                  hintStyle: TextStyle(
                    color: isDark ? Colors.white38 : Colors.grey[500],
                    fontWeight: FontWeight.w400,
                    fontSize: 18,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),

            // ─── İÇERİK ALANI ────────────────────────────────────────
            Flexible(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: TextField(
                  controller: _contentCtrl,
                  focusNode: _contentFocus,
                  maxLines: null,
                  minLines: 5,
                  style: TextStyle(
                    fontSize: 15,
                    color: isDark ? Colors.white70 : Colors.grey[800],
                    height: 1.5,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Notunuzu buraya yazın...',
                    hintStyle: TextStyle(
                      color: isDark ? Colors.white30 : Colors.grey[400],
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ),
            ),

            // ─── RENK SEÇİCİ ─────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                children: [
                  Icon(
                    Icons.palette_outlined,
                    size: 18,
                    color: isDark ? Colors.white38 : Colors.grey[500],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: colors.map((c) {
                          final isSelected = _color == c;
                          return GestureDetector(
                            onTap: () => setState(() => _color = c),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: isSelected ? 30 : 26,
                              height: isSelected ? 30 : 26,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? (isDark ? Colors.white : Colors.grey[700]!)
                                      : Colors.transparent,
                                  width: 2.5,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.2),
                                          blurRadius: 4,
                                        )
                                      ]
                                    : null,
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ─── AYIRICI ─────────────────────────────────────────────
            Divider(
              height: 1,
              color: isDark ? Colors.white12 : Colors.black12,
            ),

            // ─── BUTONLAR ────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'İptal',
                      style: TextStyle(
                        color: isDark ? Colors.white54 : Colors.grey[600],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.check, size: 18),
                    label: Text(widget.task == null ? 'Kaydet' : 'Güncelle'),
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark ? Colors.white24 : Colors.black87,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

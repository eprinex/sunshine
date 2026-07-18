import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sunshine_life_hub/features/annotate/folder_model.dart';
import 'package:sunshine_life_hub/features/annotate/folder_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/annotate_screen.dart';
import 'package:sunshine_life_hub/features/annotate/screens/share_project_screen.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/pdf_page_renderer.dart';
import 'package:sunshine_life_hub/features/documents/services/document_share_service.dart';
import 'package:sunshine_life_hub/core/theme/accent_controller.dart';

class FolderDetailScreen extends ConsumerStatefulWidget {
  final String? folderId; // null = root

  const FolderDetailScreen({super.key, this.folderId});

  @override
  ConsumerState<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends ConsumerState<FolderDetailScreen> {
  final FolderStorageService _service = FolderStorageService();
  final AnnotationStorageService _storage = AnnotationStorageService();
  Map<String, FolderItem> _items = {};
  Map<String, int> _measurementCache = {};
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    // Prevent keyboard from sticking when navigating folder → folder
    // (underlying hub/search FocusNode can remain primary otherwise).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FocusManager.instance.primaryFocus?.unfocus();
    });
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);

    try {
      // Load items in background
      final items = await _service.loadAll();

      // Load measurement counts in background with error handling
      final measurementCache = <String, int>{};
      final futures = <Future<void>>[];

      for (final item in items.values) {
        if (item.projectId != null) {
          futures.add(
            _storage
                .loadProject(item.projectId!)
                .then((loaded) {
                  if (loaded != null) {
                    measurementCache[item.projectId!] =
                        loaded.annotations.length;
                  }
                })
                .catchError((e) {
                  // Silently ignore errors for individual projects
                  debugPrint('Error loading project ${item.projectId}: $e');
                }),
          );
        }
      }

      // Wait for all measurement counts to load
      await Future.wait(futures);

      if (mounted) {
        setState(() {
          _items = items;
          _measurementCache = measurementCache;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Yenileme hatası: $e')));
      }
    }
  }

  List<FolderItem> _getCurrentFolderItems() {
    if (widget.folderId == null) {
      return _items.values
          .where((item) => item.parentId == null && item.deletedAt == null)
          .toList();
    }

    final folder = _items[widget.folderId];
    if (folder == null) return [];

    return folder.childIds
        .map((id) => _items[id])
        .whereType<FolderItem>()
        .where((item) => item.deletedAt == null)
        .toList();
  }

  Map<String, int> _getFolderStats() {
    int images = 0;
    int canvases = 0;
    int measurements = 0;

    if (widget.folderId == null) {
      // Root level - count all items recursively
      for (final item in _items.values.where(
        (i) => i.parentId == null && i.deletedAt == null,
      )) {
        final stats = item.getStats(
          _items,
          measurementCache: _measurementCache,
        );
        images += stats['images'] ?? 0;
        canvases += stats['canvases'] ?? 0;
        measurements += stats['measurements'] ?? 0;
      }
      return {
        'images': images,
        'canvases': canvases,
        'measurements': measurements,
      };
    }

    final folder = _items[widget.folderId];
    return folder?.getStats(_items, measurementCache: _measurementCache) ??
        {'images': 0, 'canvases': 0, 'measurements': 0};
  }

  @override
  Widget build(BuildContext context) {
    final items = _getCurrentFolderItems();
    final stats = _getFolderStats();
    final folderName = widget.folderId != null
        ? _items[widget.folderId]?.name ?? 'Proje'
        : 'Projeler';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Proje Detayı'),
        actions: [
          IconButton(
            icon: const Icon(Icons.restore_from_trash),
            tooltip: 'Silinenler',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => FolderTrashScreen(folderId: widget.folderId),
                ),
              );
              _refresh(); // Refresh after returning from trash
            },
          ),
        ],
      ),
      body: Container(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Column(
          children: [
            // Stats Header
            Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Folder name with stats
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      folderName,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).textTheme.bodyLarge?.color,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Secondary stats
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _MiniStat(
                        icon: Icons.image,
                        count: stats['images']!,
                        label: 'Görsel',
                      ),
                      const SizedBox(width: 20),
                      _MiniStat(
                        icon: Icons.dashboard,
                        count: stats['canvases']!,
                        label: 'Kanvas',
                      ),
                      const SizedBox(width: 20),
                      _MiniStat(
                        icon: Icons.straighten,
                        count: stats['measurements']!,
                        label: 'Ölçüm',
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Grid items
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty
                  ? _EmptyState()
                  : GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 1.0,
                          ),
                      itemCount:
                          items.length + (widget.folderId == null ? 1 : 2),
                      itemBuilder: (context, index) {
                        if (index >= items.length) {
                          if (widget.folderId == null) {
                            return _AddCard(
                              title: 'Yeni Klasör',
                              icon: Icons.create_new_folder,
                              onTap: _createFolder,
                            );
                          } else {
                            return _AddCard(
                              title: index == items.length
                                  ? 'Görsel Ekle'
                                  : 'Kanvas Ekle',
                              icon: index == items.length
                                  ? Icons.add_photo_alternate
                                  : Icons.dashboard_customize,
                              onTap: () => _quickAdd(
                                index == items.length
                                    ? FolderItemType.image
                                    : FolderItemType.canvas,
                              ),
                            );
                          }
                        }

                        final item = items[index];
                        return _ProjectCard(
                          item: item,
                          allItems: _items,
                          measurementCache: _measurementCache,
                          onTap: () => _openItem(item),
                          onRefresh: _refresh,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddMenu,
        backgroundColor: ref.watch(accentControllerProvider),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  void _showAddMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).bottomSheetTheme.backgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Consumer(
                builder: (context, ref, _) => ListTile(
                  leading: Icon(
                    Icons.camera_alt,
                    color: ref.watch(accentControllerProvider),
                  ),
                  title: Text(
                    'Kameradan Çek',
                    style: TextStyle(
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(context);
                    await _createFromCamera();
                  },
                ),
              ),
              Consumer(
                builder: (context, ref, _) => ListTile(
                  leading: Icon(
                    Icons.photo_library,
                    color: ref.watch(accentControllerProvider),
                  ),
                  title: Text(
                    'Galeriden Yükle',
                    style: TextStyle(
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(context);
                    await _createFromGallery();
                  },
                ),
              ),
              Consumer(
                builder: (context, ref, _) => ListTile(
                  leading: Icon(
                    Icons.dashboard,
                    color: ref.watch(accentControllerProvider),
                  ),
                  title: Text(
                    'Yeni Kanvas',
                    style: TextStyle(
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _createCanvas();
                  },
                ),
              ),
              Consumer(
                builder: (context, ref, _) => ListTile(
                  leading: Icon(
                    Icons.picture_as_pdf_rounded,
                    color: ref.watch(accentControllerProvider),
                  ),
                  title: Text(
                    'PDF Ekle (ölçüm)',
                    style: TextStyle(
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(context);
                    await _createFromPdf();
                  },
                ),
              ),
              Consumer(
                builder: (context, ref, _) => ListTile(
                  leading: Icon(
                    Icons.folder,
                    color: ref.watch(accentControllerProvider),
                  ),
                  title: Text(
                    'Yeni Klasör',
                    style: TextStyle(
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    _createFolder();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _createFromPdf() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
      withData: false,
    );
    if (picked == null || picked.files.isEmpty) return;
    final path = picked.files.single.path;
    if (path == null) return;
    final pdfFile = File(path);

    var pageIndex = 0;
    var pageCount = 1;
    List<int>? pages; // null/single = one page; multiple = all pages
    try {
      pageCount = await PdfPageRenderer.countPages(pdfFile);
      if (!mounted) return;
      if (pageCount > 1) {
        // Returns page index (0-based) for single page, or -1 for "all pages".
        final selected = await showDialog<int>(
          context: context,
          builder: (ctx) {
            var current = 0;
            var allPages = true;
            return StatefulBuilder(
              builder: (ctx, setLocal) => AlertDialog(
                title: const Text('Sayfa seç'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Bu PDF $pageCount sayfa.'),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: allPages,
                      onChanged: (v) => setLocal(() => allPages = v),
                      title: const Text('Tüm sayfaları ekle (tek PDF)'),
                      subtitle: const Text('Kapalıysa tek sayfa seçilir'),
                    ),
                    if (!allPages)
                      DropdownButton<int>(
                        value: current,
                        isExpanded: true,
                        items: [
                          for (var i = 0; i < pageCount; i++)
                            DropdownMenuItem(
                              value: i,
                              child: Text('Sayfa ${i + 1}'),
                            ),
                        ],
                        onChanged: (v) => setLocal(() => current = v ?? 0),
                      ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('İptal'),
                  ),
                  FilledButton(
                    onPressed: () =>
                        Navigator.pop(ctx, allPages ? -1 : current),
                    child: const Text('Devam'),
                  ),
                ],
              ),
            );
          },
        );
        if (selected == null) return;
        if (selected == -1) {
          pages = List<int>.generate(pageCount, (i) => i);
          pageIndex = 0;
        } else {
          pageIndex = selected;
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF okunamadı: $e'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final controller = TextEditingController(
      text: picked.files.single.name.replaceAll(
        RegExp(r'\.pdf$', caseSensitive: false),
        '',
      ),
    );
    if (!mounted) return;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('PDF proje adı'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Ad'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;

    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final item = await _service.createPdfProject(
        name: name,
        parentId: widget.folderId,
        pdfFile: pdfFile,
        pageIndex: pageIndex,
        pageCount: pageCount,
        pages: pages,
      );
      if (mounted) Navigator.pop(context); // loading
      await _refresh();
      await _openProjectByFolderItem(item);
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PDF eklenemedi: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _createFromCamera() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.camera);
    if (image == null) return;
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Proje Adı'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Ad'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final item = await _service.createImageProject(
      name: name,
      parentId: widget.folderId,
      image: File(image.path),
    );
    await _refresh();
    await _openProjectByFolderItem(item);
  }

  Future<void> _createFolder() async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _FolderCreateDialog(),
    );
    if (result == null) return;
    final name = result['name'] as String;
    final note = result['note'] as String?;
    final colorValue = result['colorValue'] as int?;
    final date = result['date'] as DateTime?;
    if (name.isEmpty) return;
    await _service.createFolder(
      name: name,
      parentId: widget.folderId,
      colorValue: colorValue,
      note: note,
      date: date,
    );
    await _refresh();
  }

  Future<void> _createCanvas() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Kanvas Adı'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Ad'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final item = await _service.createCanvasProject(
      name: name,
      parentId: widget.folderId,
    );
    await _refresh();
    await _openProjectByFolderItem(item);
  }

  Future<void> _createFromGallery() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Proje Adı'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Ad'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Oluştur'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    final item = await _service.createImageProject(
      name: name,
      parentId: widget.folderId,
      image: File(image.path),
    );
    await _refresh();
    await _openProjectByFolderItem(item);
  }

  Future<void> _quickAdd(FolderItemType type) async {
    if (type == FolderItemType.image) {
      await _createFromGallery();
    } else if (type == FolderItemType.canvas) {
      await _createCanvas();
    }
  }

  void _openItem(FolderItem item) async {
    if (item.type == FolderItemType.folder) {
      FocusManager.instance.primaryFocus?.unfocus();
      // Navigate into folder
      // ignore: use_build_context_synchronously
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FolderDetailScreen(folderId: item.id),
        ),
      );
    } else {
      await _openProjectByFolderItem(item);
    }
  }

  Future<void> _openProjectByFolderItem(FolderItem item) async {
    if (item.projectId == null) return;
    final loaded = await _storage.loadProject(item.projectId!);
    if (loaded == null) return;
    // ignore: use_build_context_synchronously
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnnotateScreen(projectItem: loaded.project),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final int count;
  final String label;

  const _MiniStat({
    required this.icon,
    required this.count,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(
          icon,
          size: 18,
          color: Theme.of(context).textTheme.bodySmall?.color ?? Colors.grey,
        ),
        const SizedBox(height: 2),
        Text(
          '$count $label',
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).textTheme.bodySmall?.color ?? Colors.grey,
          ),
        ),
      ],
    );
  }
}

class _ProjectCard extends ConsumerStatefulWidget {
  final FolderItem item;
  final VoidCallback onTap;
  final Map<String, FolderItem> allItems;
  final Map<String, int> measurementCache;
  final VoidCallback onRefresh;

  const _ProjectCard({
    required this.item,
    required this.onTap,
    required this.allItems,
    required this.measurementCache,
    required this.onRefresh,
  });

  @override
  ConsumerState<_ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends ConsumerState<_ProjectCard> {
  bool _isEditLocked = false;

  @override
  void initState() {
    super.initState();
    _loadEditLocked();
  }

  Future<void> _loadEditLocked() async {
    final projectId = widget.item.projectId;
    if (projectId == null) return;
    final locked = await AnnotationStorageService().loadEditLocked(projectId);
    if (mounted) setState(() => _isEditLocked = locked);
  }

  void _showContextMenu(BuildContext context) {
    final item = widget.item;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isFolder = item.type == FolderItemType.folder;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1C1C2E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Item name header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    isFolder
                        ? Icons.folder_rounded
                        : item.type == FolderItemType.image
                        ? Icons.image
                        : item.type == FolderItemType.pdf
                        ? Icons.picture_as_pdf_rounded
                        : Icons.grid_view,
                    color: item.colorValue != null
                        ? Color(item.colorValue!)
                        : Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            // Rename
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Yeniden Adlandır'),
              onTap: () {
                Navigator.pop(context);
                _showRenameDialog(context);
              },
            ),
            // Share (only for projects, not folders)
            if (!isFolder)
              ListTile(
                leading: const Icon(
                  Icons.share_rounded,
                  color: Color(0xFF6366F1),
                ),
                title: const Text(
                  'Paylaş',
                  style: TextStyle(color: Color(0xFF6366F1)),
                ),
                subtitle: const Text('Başka kullanıcıya gönder'),
                onTap: () {
                  Navigator.pop(context);
                  _shareProject(context);
                },
              ),
            if (!isFolder)
              ListTile(
                leading: const Icon(Icons.ios_share_outlined),
                title: const Text('Dışarı aktar'),
                subtitle: const Text('Telefonunuzdaki uygulamalarla paylaşın'),
                onTap: () {
                  Navigator.pop(context);
                  _shareExternally(context);
                },
              ),
            // Klasör paylaşımı
            if (isFolder)
              ListTile(
                leading: const Icon(
                  Icons.folder_shared_rounded,
                  color: Color(0xFF6366F1),
                ),
                title: const Text(
                  'Klasörü Paylaş',
                  style: TextStyle(color: Color(0xFF6366F1)),
                ),
                subtitle: const Text('İçindeki tüm projelerle gönder'),
                onTap: () {
                  Navigator.pop(context);
                  _shareFolder(context);
                },
              ),
            // Move to trash
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.orange),
              title: const Text(
                'Çöp Kutusuna Taşı',
                style: TextStyle(color: Colors.orange),
              ),
              onTap: () {
                Navigator.pop(context);
                _moveToTrash(context);
              },
            ),
            // Permanent delete
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text(
                'Kalıcı Olarak Sil',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () {
                Navigator.pop(context);
                _permanentlyDelete(context);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showRenameDialog(BuildContext context) {
    final ctrl = TextEditingController(text: widget.item.name);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Yeniden Adlandır'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Yeni Ad'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newName = ctrl.text.trim();
              if (newName.isEmpty) return;
              Navigator.pop(context);
              final service = FolderStorageService();
              final items = await service.loadAll();
              if (items.containsKey(widget.item.id)) {
                items[widget.item.id] = items[widget.item.id]!.copyWith(
                  name: newName,
                );
                await service.saveAll(items);
              }
              // Trigger parent refresh
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('"$newName" olarak yeniden adlandırıldı'),
                  ),
                );
              }
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  void _moveToTrash(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Çöp Kutusuna Taşı'),
        content: Text(
          '"${widget.item.name}" çöp kutusuna taşınsın mı?\n\nDaha sonra geri yükleyebilirsiniz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Taşı'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final service = FolderStorageService();
    await service.moveToTrash(widget.item.id);

    if (context.mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"${widget.item.name}" çöp kutusuna taşındı'),
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Geri Al',
            onPressed: () async {
              await service.restore(widget.item.id);
              widget.onRefresh();
            },
          ),
        ),
      );
      widget.onRefresh(); // Aynı ekranda kal, sadece listeyi yenile
    }
  }

  void _shareProject(BuildContext context) async {
    final item = widget.item;
    if (item.type == FolderItemType.folder) return;

    final projectId = item.projectId ?? item.id;
    final storage = AnnotationStorageService();
    final data = await storage.loadProject(projectId);
    final projectItem =
        data?.project ??
        ProjectItem(
          id: projectId,
          name: item.name,
          type:
              item.type == FolderItemType.image ||
                  item.type == FolderItemType.pdf
              ? (item.type == FolderItemType.pdf
                    ? ProjectType.pdf
                    : ProjectType.image)
              : ProjectType.canvas,
          imagePath: item.imagePath,
          createdAt: item.createdAt,
        );
    final annotations = data?.annotations ?? [];

    if (context.mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ShareProjectScreen(
            project: projectItem,
            annotations: annotations,
          ),
        ),
      );
    }
  }

  Future<void> _shareExternally(BuildContext context) async {
    final projectId = widget.item.projectId;
    if (projectId == null) return;
    try {
      final loaded = await AnnotationStorageService().loadProject(projectId);
      final project = loaded?.project;
      final path = widget.item.type == FolderItemType.pdf
          ? project?.pdfPath
          : project?.imagePath ?? widget.item.imagePath;
      if (path == null) throw StateError('Dosya bu cihazda bulunamadı.');
      await DocumentShareService.shareLocalFile(
        File(path),
        subject: widget.item.name,
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Dosya paylaşılamadı: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Klasör paylaşımı: hedef seçildikten sonra her projeyi ayrı ayrı gönderir
  void _shareFolder(BuildContext context) async {
    final item = widget.item;
    if (item.type != FolderItemType.folder) return;

    final dummyProject = ProjectItem(
      id: item.id,
      name: item.name,
      type: ProjectType.canvas,
      createdAt: item.createdAt,
      description: '${item.childIds.length} öğe içeren klasör',
    );

    final target = await Navigator.push<ShareTarget>(
      context,
      MaterialPageRoute(
        builder: (_) => ShareProjectScreen(
          project: dummyProject,
          annotations: const [],
          isFolder: true,
          folderProjectCount: item.childIds.length,
          selectionOnly: true,
        ),
      ),
    );

    if (target == null || !context.mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Klasör gönderiliyor...'),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      final storage = AnnotationStorageService();
      final allItems = widget.allItems;
      int sent = 0;
      int failed = 0;

      Future<void> sendProjects(String folderId) async {
        final folder = allItems[folderId];
        if (folder == null) return;
        for (final childId in folder.childIds) {
          final child = allItems[childId];
          if (child == null) continue;
          if (child.type == FolderItemType.folder) {
            await sendProjects(childId);
          } else {
            final projectId = child.projectId ?? child.id;
            final data = await storage.loadProject(projectId);
            if (data != null) {
              final project = ProjectItem(
                id: projectId,
                name: '${item.name} / ${child.name}',
                type: data.project.type,
                imagePath: data.project.imagePath,
                createdAt: data.project.createdAt,
                pdfPath: data.project.pdfPath,
                pdfPageIndex: data.project.pdfPageIndex,
                pdfPageCount: data.project.pdfPageCount,
              );
              final ShareResult result;
              if (target.isTeam) {
                result = await ProjectShareService.shareProjectToTeam(
                  project: project,
                  annotations: data.annotations,
                  teamId: target.team!.id,
                );
              } else {
                result = await ProjectShareService.shareProject(
                  project: project,
                  annotations: data.annotations,
                  targetUserId: target.user!.uid,
                  message: 'Klasör: ${item.name}',
                );
              }
              if (result.success) {
                sent++;
              } else {
                failed++;
              }
            }
          }
        }
      }

      await sendProjects(item.id);

      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              failed == 0
                  ? '$sent proje başarıyla gönderildi!'
                  : '$sent proje gönderildi, $failed proje gönderilemedi',
            ),
            backgroundColor: failed == 0 ? Colors.green : Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Hata: $e')));
      }
    }
  }

  void _permanentlyDelete(BuildContext context) async {
    final isFolder = widget.item.type == FolderItemType.folder;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Kalıcı Olarak Sil'),
        content: Text(
          '"${widget.item.name}" ${isFolder ? 've içindeki tüm dosyalar ' : ''}kalıcı olarak silinecek.\n\n'
          'Bu işlem geri alınamaz!\nTelefon ve buluttan silinecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kalıcı Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    // Show loading
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );
    }

    try {
      final service = FolderStorageService();
      await service.permanentlyDelete(widget.item.id);

      if (context.mounted) {
        Navigator.of(context).pop(); // close loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${widget.item.name}" kalıcı olarak silindi'),
            backgroundColor: Colors.red.shade700,
          ),
        );
        widget.onRefresh(); // Aynı ekranda kal, sadece listeyi yenile
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // close loading
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Silme hatası: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = widget.item.getStats(
      widget.allItems,
      measurementCache: widget.measurementCache,
    );
    final measurementCount = stats['measurements'] ?? 0;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = ref.watch(accentControllerProvider);
    final folderColor = widget.item.colorValue != null
        ? Color(widget.item.colorValue!)
        : accent;

    return Card(
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        onLongPress: () => _showContextMenu(context),
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            // --- Image / PDF thumbnail ---
            if ((widget.item.type == FolderItemType.image ||
                    widget.item.type == FolderItemType.pdf) &&
                widget.item.thumbnailPath != null)
              Positioned.fill(
                child: Image.file(
                  File(widget.item.thumbnailPath!),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(),
                ),
              ),
            // --- Canvas grid preview ---
            if (widget.item.type == FolderItemType.canvas)
              Positioned.fill(
                child: CustomPaint(
                  painter: _GridPreviewPainter(
                    isDark: isDark,
                    accent: folderColor,
                  ),
                ),
              ),
            // --- Folder gradient background ---
            if (widget.item.type == FolderItemType.folder)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        folderColor.withValues(alpha: 0.15),
                        folderColor.withValues(alpha: 0.05),
                      ],
                    ),
                  ),
                ),
              ),
            // Gradient overlay for image/PDF text visibility
            if ((widget.item.type == FolderItemType.image ||
                    widget.item.type == FolderItemType.pdf) &&
                widget.item.thumbnailPath != null)
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.7),
                      ],
                    ),
                  ),
                ),
              ),
            // Content
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    widget.item.type == FolderItemType.folder
                        ? Icons.folder_rounded
                        : widget.item.type == FolderItemType.image
                        ? Icons.image
                        : widget.item.type == FolderItemType.pdf
                        ? Icons.picture_as_pdf_rounded
                        : Icons.grid_view,
                    size: 48,
                    color:
                        (widget.item.type == FolderItemType.image ||
                                widget.item.type == FolderItemType.pdf) &&
                            widget.item.thumbnailPath != null
                        ? Colors.white
                        : folderColor,
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      widget.item.name,
                      style: TextStyle(
                        color:
                            (widget.item.type == FolderItemType.image ||
                                    widget.item.type == FolderItemType.pdf) &&
                                widget.item.thumbnailPath != null
                            ? Colors.white
                            : Theme.of(context).textTheme.bodyLarge?.color,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        shadows: widget.item.type == FolderItemType.canvas
                            ? [
                                const Shadow(
                                  color: Colors.black26,
                                  blurRadius: 4,
                                ),
                              ]
                            : null,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            // Lock badge (salt okunur / yedekten geri yüklendi)
            if (_isEditLocked && widget.item.type != FolderItemType.folder)
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.lock, size: 14, color: Colors.white),
                ),
              ),
            // Badge with measurement count
            Positioned(
              bottom: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.straighten, size: 12, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      '$measurementCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Folder color indicator
            if (widget.item.type == FolderItemType.folder)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: folderColor,
                    boxShadow: [
                      BoxShadow(
                        color: folderColor.withValues(alpha: 0.5),
                        blurRadius: 6,
                        spreadRadius: 1,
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

/// Mini grid painter for canvas preview in cards
class _GridPreviewPainter extends CustomPainter {
  final bool isDark;
  final Color accent;
  const _GridPreviewPainter({required this.isDark, required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final bg = isDark ? const Color(0xFF1A1A2E) : const Color(0xFFF0F4FF);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = bg,
    );

    final Color line = isDark
        ? const Color(0xFF2D2D4A)
        : const Color(0xFFCDD5F0);
    final paint = Paint()
      ..color = line
      ..strokeWidth = 0.7;
    const step = 14.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    // Accent corner decoration
    final accentPaint = Paint()
      ..color = accent.withValues(alpha: 0.3)
      ..strokeWidth = 2;
    canvas.drawLine(const Offset(0, 0), const Offset(30, 0), accentPaint);
    canvas.drawLine(const Offset(0, 0), const Offset(0, 30), accentPaint);
  }

  @override
  bool shouldRepaint(covariant _GridPreviewPainter old) =>
      old.isDark != isDark || old.accent != accent;
}

class _AddCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _AddCard({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).cardColor.withValues(alpha: 0.5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: 2,
          style: BorderStyle.solid,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Consumer(
              builder: (context, ref, _) => Icon(
                icon,
                size: 48,
                color: ref.watch(accentControllerProvider),
              ),
            ),
            const SizedBox(height: 8),
            Consumer(
              builder: (context, ref, _) => Text(
                title,
                style: TextStyle(
                  color: ref.watch(accentControllerProvider),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.folder_open,
            size: 80,
            color:
                Theme.of(
                  context,
                ).textTheme.bodyMedium?.color?.withValues(alpha: 0.5) ??
                Colors.grey,
          ),
          const SizedBox(height: 16),
          Text(
            'Henüz proje yok',
            style: TextStyle(
              fontSize: 18,
              color:
                  Theme.of(
                    context,
                  ).textTheme.bodyMedium?.color?.withValues(alpha: 0.7) ??
                  Colors.grey,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Başlamak için + butonuna tıklayın',
            style: TextStyle(
              fontSize: 14,
              color:
                  Theme.of(
                    context,
                  ).textTheme.bodySmall?.color?.withValues(alpha: 0.6) ??
                  Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}

// Ultra-pro klasör oluşturma dialog'ı
class _FolderCreateDialog extends StatefulWidget {
  const _FolderCreateDialog();

  @override
  State<_FolderCreateDialog> createState() => _FolderCreateDialogState();
}

class _FolderCreateDialogState extends State<_FolderCreateDialog> {
  final _nameCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  Color _selectedColor = const Color(0xFFF59E0B);
  DateTime? _selectedDate;

  static const List<Color> _palette = [
    Color(0xFFF59E0B),
    Color(0xFF3B82F6),
    Color(0xFF10B981),
    Color(0xFFEF4444),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF06B6D4),
    Color(0xFF84CC16),
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1C1C2E) : Colors.white;

    return Dialog(
      backgroundColor: bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _selectedColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.create_new_folder_rounded,
                    color: _selectedColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Yeni Klasör',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Name field
            _buildField(
              controller: _nameCtrl,
              label: 'Klasör Adı',
              icon: Icons.folder_rounded,
              isDark: isDark,
              color: _selectedColor,
              autofocus: true,
            ),
            const SizedBox(height: 12),

            // Note field
            _buildField(
              controller: _noteCtrl,
              label: 'Not (isteğe bağlı)',
              icon: Icons.sticky_note_2_outlined,
              isDark: isDark,
              color: _selectedColor,
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            // Color picker
            Text(
              'Renk Seç',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: _palette.map((c) {
                final selected = c.toARGB32() == _selectedColor.toARGB32();
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = c),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: selected ? 38 : 32,
                    height: selected ? 38 : 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c,
                      border: Border.all(
                        color: selected ? Colors.white : Colors.transparent,
                        width: 2.5,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: c.withValues(alpha: 0.5),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ]
                          : [],
                    ),
                    child: selected
                        ? const Icon(Icons.check, color: Colors.white, size: 18)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Date picker
            Text(
              'Tarih',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.grey[300] : Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate ?? DateTime.now(),
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100),
                );
                if (picked != null) setState(() => _selectedDate = picked);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF252540)
                      : _selectedColor.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _selectedColor.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_today, color: _selectedColor, size: 18),
                    const SizedBox(width: 10),
                    Text(
                      _selectedDate == null
                          ? 'Tarih seç (isteğe bağlı)'
                          : '${_selectedDate!.day.toString().padLeft(2, '0')}/${_selectedDate!.month.toString().padLeft(2, '0')}/${_selectedDate!.year}',
                      style: TextStyle(
                        color: _selectedDate == null
                            ? (isDark ? Colors.grey[500] : Colors.grey[400])
                            : (isDark ? Colors.white : Colors.black87),
                        fontSize: 14,
                      ),
                    ),
                    const Spacer(),
                    if (_selectedDate != null)
                      GestureDetector(
                        onTap: () => setState(() => _selectedDate = null),
                        child: Icon(Icons.close, size: 16, color: Colors.grey),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Buttons
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'İptal',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () {
                      if (_nameCtrl.text.trim().isEmpty) return;
                      Navigator.pop(context, {
                        'name': _nameCtrl.text.trim(),
                        'note': _noteCtrl.text.trim().isEmpty
                            ? null
                            : _noteCtrl.text.trim(),
                        'colorValue': _selectedColor.toARGB32(),
                        'date': _selectedDate,
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _selectedColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 4,
                      shadowColor: _selectedColor.withValues(alpha: 0.4),
                    ),
                    child: const Text(
                      'Klasör Oluştur',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDark,
    required Color color,
    int maxLines = 1,
    bool autofocus = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF252540) : color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Icon(icon, color: color, size: 20),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// Klasör/Proje Çöp Kutusu Ekranı
// ─────────────────────────────────────────────
class FolderTrashScreen extends StatefulWidget {
  final String? folderId;
  const FolderTrashScreen({super.key, this.folderId});

  @override
  State<FolderTrashScreen> createState() => _FolderTrashScreenState();
}

class _FolderTrashScreenState extends State<FolderTrashScreen> {
  final FolderStorageService _service = FolderStorageService();
  List<FolderItem> _trashedItems = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final all = await _service.loadAll();
    final now = DateTime.now();

    // Auto-delete items older than 30 days
    final expired = all.values
        .where(
          (i) =>
              i.deletedAt != null && now.difference(i.deletedAt!).inDays >= 30,
        )
        .toList();
    for (final item in expired) {
      await _service.permanentlyDelete(item.id);
    }

    // Reload after auto-delete
    final fresh = await _service.loadAll();
    setState(() {
      _trashedItems = fresh.values.where((i) => i.deletedAt != null).toList()
        ..sort((a, b) => b.deletedAt!.compareTo(a.deletedAt!));
      _loading = false;
    });
  }

  int _daysLeft(FolderItem item) {
    if (item.deletedAt == null) return 30;
    final days = DateTime.now().difference(item.deletedAt!).inDays;
    return (30 - days).clamp(0, 30);
  }

  Future<void> _restore(FolderItem item) async {
    await _service.restore(item.id);
    await _refresh();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('"${item.name}" geri yüklendi')));
    }
  }

  Future<void> _permanentlyDelete(FolderItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Kalıcı Olarak Sil'),
        content: Text(
          '"${item.name}" kalıcı olarak silinecek.\nBu işlem geri alınamaz!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kalıcı Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await _service.permanentlyDelete(item.id);
      if (mounted) {
        Navigator.of(context).pop();
        await _refresh();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('"${item.name}" kalıcı olarak silindi'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Hata: $e')));
      }
    }
  }

  Future<void> _emptyTrash() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Çöp Kutusunu Boşalt'),
        content: const Text(
          'Tüm öğeler kalıcı olarak silinecek.\nBu işlem geri alınamaz!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tümünü Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    for (final item in List.from(_trashedItems)) {
      await _service.permanentlyDelete(item.id);
    }

    if (mounted) {
      Navigator.of(context).pop();
      await _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Çöp kutusu boşaltıldı'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  IconData _iconFor(FolderItem item) {
    switch (item.type) {
      case FolderItemType.folder:
        return Icons.folder_rounded;
      case FolderItemType.image:
        return Icons.image;
      case FolderItemType.canvas:
        return Icons.grid_view;
      case FolderItemType.pdf:
        return Icons.picture_as_pdf_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Çöp Kutusu'),
        actions: [
          if (_trashedItems.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_forever),
              tooltip: 'Tümünü Temizle',
              onPressed: _emptyTrash,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _trashedItems.isEmpty
          ? Center(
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
                    'Çöp kutusu boş',
                    style: TextStyle(fontSize: 18, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Silinen öğeler 30 gün burada saklanır',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _trashedItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final item = _trashedItems[i];
                final daysLeft = _daysLeft(item);
                return Card(
                  child: ListTile(
                    leading: Icon(
                      _iconFor(item),
                      color: item.colorValue != null
                          ? Color(item.colorValue!)
                          : Colors.grey,
                    ),
                    title: Text(item.name),
                    subtitle: Text(
                      '$daysLeft gün sonra otomatik silinecek',
                      style: TextStyle(
                        color: daysLeft <= 3
                            ? Colors.red
                            : Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.restore, color: Colors.green),
                          tooltip: 'Geri Yükle',
                          onPressed: () => _restore(item),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_forever,
                            color: Colors.red,
                          ),
                          tooltip: 'Kalıcı Sil',
                          onPressed: () => _permanentlyDelete(item),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

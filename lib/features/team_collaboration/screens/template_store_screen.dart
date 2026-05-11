import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/design_engine_controller.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/drawing_model.dart';

class TemplateStoreScreen extends ConsumerStatefulWidget {
  const TemplateStoreScreen({super.key});

  @override
  ConsumerState<TemplateStoreScreen> createState() => _TemplateStoreScreenState();
}

class _TemplateStoreScreenState extends ConsumerState<TemplateStoreScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _searchQuery = '';
  String _selectedCategory = 'Tümü';

  final List<String> _categories = [
    'Tümü', 'Mimari', 'Akış Diyagramı', 'UX/UI',
    'İş Süreci', 'Teknik Çizim', 'Organizasyon',
  ];

  final List<_Template> _templates = [
    _Template('Boş Tuval', 'Sıfırdan başlayın', 'Genel', Icons.crop_square_outlined, Colors.grey),
    _Template('Mimari Plan', 'Kat planı şablonu', 'Mimari', Icons.architecture, Colors.blue),
    _Template('Yazılım Mimarisi', 'Sistem bileşen diyagramı', 'Teknik Çizim', Icons.device_hub, Colors.purple),
    _Template('Akış Diyagramı', 'Süreç akış şablonu', 'Akış Diyagramı', Icons.account_tree_outlined, Colors.green),
    _Template('Kullanıcı Akışı', 'UX kullanıcı yolculuğu', 'UX/UI', Icons.people_outline, Colors.orange),
    _Template('Organizasyon Şeması', 'Şirket hiyerarşisi', 'Organizasyon', Icons.business, Colors.teal),
    _Template('BPMN Diyagramı', 'İş süreci modeli', 'İş Süreci', Icons.account_balance, Colors.red),
    _Template('Wireframe', 'Mobil uygulama wireframe', 'UX/UI', Icons.phone_android_outlined, Colors.indigo),
    _Template('ER Diyagramı', 'Veritabanı ilişki şeması', 'Teknik Çizim', Icons.storage_outlined, Colors.brown),
    _Template('Proje Zaman Çizelgesi', 'Gantt benzeri taslak', 'İş Süreci', Icons.timeline, Colors.cyan),
    _Template('Beyin Fırtınası', 'Mind map şablonu', 'Genel', Icons.psychology_outlined, Colors.pink),
    _Template('Kullanıcı Hikayeleri', 'Agile user stories board', 'İş Süreci', Icons.sticky_note_2_outlined, Colors.amber),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _categories.length, vsync: this);
    _tabController.addListener(() {
      setState(() {
        _selectedCategory = _categories[_tabController.index];
      });
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<_Template> get _filteredTemplates {
    return _templates.where((t) {
      final matchesCategory = _selectedCategory == 'Tümü' || t.category == _selectedCategory;
      final matchesSearch = _searchQuery.isEmpty ||
          t.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          t.description.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesCategory && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        title: const Text('Şablon Mağazası'),
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(96),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: TextField(
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Şablon ara...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    filled: true,
                    fillColor: theme.colorScheme.surface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                  ),
                ),
              ),
              TabBar(
                controller: _tabController,
                isScrollable: true,
                labelColor: theme.colorScheme.primary,
                unselectedLabelColor: theme.colorScheme.onSurfaceVariant,
                indicatorColor: theme.colorScheme.primary,
                tabs: _categories.map((c) => Tab(text: c)).toList(),
              ),
            ],
          ),
        ),
      ),
      body: _filteredTemplates.isEmpty
          ? _buildEmpty(theme)
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.85,
              ),
              itemCount: _filteredTemplates.length,
              itemBuilder: (context, i) =>
                  _TemplateCard(template: _filteredTemplates[i]),
            ),
    );
  }

  Widget _buildEmpty(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 64, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            'Sonuç bulunamadı',
            style: TextStyle(color: Colors.grey[600], fontSize: 16),
          ),
        ],
      ),
    );
  }
}

class _Template {
  final String name;
  final String description;
  final String category;
  final IconData icon;
  final Color color;
  const _Template(this.name, this.description, this.category, this.icon, this.color);
}

class _TemplateCard extends ConsumerWidget {
  final _Template template;
  const _TemplateCard({required this.template});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: () => _useTemplate(context, ref),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: template.color.withOpacity(0.3)),
          boxShadow: [
            BoxShadow(
              color: template.color.withOpacity(0.08),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Preview area
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: template.color.withOpacity(0.1),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Center(
                  child: Icon(template.icon, size: 56, color: template.color),
                ),
              ),
            ),
            // Info area
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    template.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    template.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => _useTemplate(context, ref),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: template.color,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text('Kullan', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _useTemplate(BuildContext context, WidgetRef ref) {
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('"${template.name}" şablonu uygulandı'),
        backgroundColor: template.color,
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

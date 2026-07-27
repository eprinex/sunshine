import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunshine_life_hub/core/theme/hub_layout_controller.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  HubLayoutMode _selectedLayout = HubLayoutMode.simple;

  static const _infoPageCount = 5;

  final List<OnboardingPage> _pages = [
    OnboardingPage(
      title: 'Sunshine Life Hub\'a Hoş Geldiniz!',
      description:
          'Projelerinizi, görevlerinizi ve notlarınızı tek bir yerde yönetin.',
      icon: Icons.wb_sunny_rounded,
      color: Color(0xFFFFD54F),
    ),
    OnboardingPage(
      title: 'Ölçüm & Notlar',
      description:
          'Çizimler yapın, ölçümler alın ve notlar ekleyin. PDF olarak dışa aktarın.',
      icon: Icons.straighten_rounded,
      color: Color(0xFF6366F1),
    ),
    OnboardingPage(
      title: 'Team',
      description:
          'Takım çalışması, takım sohbeti ve kullanıcı adı ile kişisel mesajlaşma.',
      icon: Icons.groups_rounded,
      color: Color(0xFF06B6D4),
    ),
    OnboardingPage(
      title: 'Görevler & Notlar',
      description:
          'Yapılacaklar listenizi oluşturun ve notlarınızı organize edin.',
      icon: Icons.task_alt_rounded,
      color: Color(0xFF10B981),
    ),
    OnboardingPage(
      title: 'Güvenli Yedekleme',
      description:
          'Tüm verileriniz otomatik olarak bulutta yedeklenir. Verileriniz güvende!',
      icon: Icons.cloud_done_rounded,
      color: Color(0xFF8B5CF6),
    ),
  ];

  int get _totalPages => _infoPageCount + 1; // + layout choice
  bool get _isLayoutPage => _currentPage == _infoPageCount;

  Color get _pageColor =>
      _isLayoutPage ? const Color(0xFFF59E0B) : _pages[_currentPage].color;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding({HubLayoutMode? layout}) async {
    final mode = layout ?? _selectedLayout;
    await ref.read(hubLayoutControllerProvider.notifier).set(mode);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_completed', true);

    if (mounted) {
      context.go('/');
    }
  }

  Future<void> _skip() async {
    // Skip → kolay menü (varsayılan) + finish.
    await _completeOnboarding(layout: HubLayoutMode.simple);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              _pageColor.withValues(alpha: 0.2),
              Colors.white,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextButton(
                    onPressed: _skip,
                    child: const Text('Atla'),
                  ),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _totalPages,
                  onPageChanged: (index) {
                    setState(() => _currentPage = index);
                  },
                  itemBuilder: (context, index) {
                    if (index < _infoPageCount) {
                      return _buildPage(_pages[index]);
                    }
                    return _buildLayoutChoicePage();
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    _totalPages,
                    (index) => Container(
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: _currentPage == index ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _currentPage == index
                            ? _pageColor
                            : Colors.grey[300],
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_currentPage > 0)
                      TextButton(
                        onPressed: () {
                          _pageController.previousPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        },
                        child: const Text('Geri'),
                      )
                    else
                      const SizedBox(width: 80),
                    ElevatedButton(
                      onPressed: () {
                        if (_isLayoutPage) {
                          _completeOnboarding();
                        } else {
                          _pageController.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _pageColor,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: Text(_isLayoutPage ? 'Başla' : 'İleri'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPage(OnboardingPage page) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 500),
            builder: (context, value, child) {
              return Transform.scale(
                scale: value,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: page.color.withValues(alpha: 0.2),
                    boxShadow: [
                      BoxShadow(
                        color: page.color.withValues(alpha: 0.3),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Icon(page.icon, size: 60, color: page.color),
                ),
              );
            },
          ),
          const SizedBox(height: 48),
          Text(
            page.title,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Text(
            page.description,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[600],
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildLayoutChoicePage() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Ana menünü seç',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'İstediğin zaman Ayarlar → Görünüm’den değiştirebilirsin.',
            style: TextStyle(fontSize: 14, color: Colors.grey[600], height: 1.4),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView(
              children: [
                _LayoutChoiceCard(
                  title: 'Kolay ana menü',
                  subtitle:
                      'Kare kısayollar + yemek listesi + uygulama içi arama',
                  selected: _selectedLayout == HubLayoutMode.simple,
                  accent: const Color(0xFF6366F1),
                  onTap: () =>
                      setState(() => _selectedLayout = HubLayoutMode.simple),
                  preview: const _SimpleLayoutPreview(),
                ),
                const SizedBox(height: 14),
                _LayoutChoiceCard(
                  title: 'Profesyonel ana menü',
                  subtitle: 'Son projeler, takım hareketleri ve arama',
                  selected: _selectedLayout == HubLayoutMode.professional,
                  accent: const Color(0xFFF59E0B),
                  onTap: () => setState(
                    () => _selectedLayout = HubLayoutMode.professional,
                  ),
                  preview: const _ProfessionalLayoutPreview(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LayoutChoiceCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;
  final Widget preview;

  const _LayoutChoiceCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.accent,
    required this.onTap,
    required this.preview,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: Colors.white,
            border: Border.all(
              color: selected ? accent : Colors.grey.shade300,
              width: selected ? 2.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: selected
                    ? accent.withValues(alpha: 0.22)
                    : Colors.black.withValues(alpha: 0.04),
                blurRadius: selected ? 16 : 8,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: selected ? accent : Colors.grey.shade900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: selected ? accent : Colors.grey.shade400,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(height: 132, child: preview),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SimpleLayoutPreview extends StatelessWidget {
  const _SimpleLayoutPreview();

  @override
  Widget build(BuildContext context) {
    Widget cell(Color c, IconData icon) {
      return Container(
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.withValues(alpha: 0.35)),
        ),
        child: Icon(icon, color: c, size: 22),
      );
    }

    return Container(
      color: const Color(0xFFF8FAFC),
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Container(
            height: 18,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 16,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.grey.shade300),
            ),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Icon(Icons.search, size: 12, color: Colors.grey.shade400),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: GridView.count(
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                cell(const Color(0xFF6366F1), Icons.straighten_rounded),
                cell(const Color(0xFF06B6D4), Icons.groups_rounded),
                cell(const Color(0xFF10B981), Icons.task_alt_rounded),
                cell(const Color(0xFFF59E0B), Icons.sports_esports_rounded),
                cell(const Color(0xFFEF4444), Icons.restaurant_menu_rounded),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfessionalLayoutPreview extends StatelessWidget {
  const _ProfessionalLayoutPreview();

  @override
  Widget build(BuildContext context) {
    Widget bar({required double width, required Color color}) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          width: width,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      );
    }

    return Container(
      color: const Color(0xFFF8FAFC),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 16,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 22,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
            ),
          ),
          const SizedBox(height: 10),
          bar(width: 90, color: const Color(0xFFF59E0B).withValues(alpha: 0.5)),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          bar(width: 120, color: Colors.grey.shade300),
          const SizedBox(height: 6),
          bar(width: double.infinity, color: Colors.grey.shade200),
        ],
      ),
    );
  }
}

class OnboardingPage {
  final String title;
  final String description;
  final IconData icon;
  final Color color;

  const OnboardingPage({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
  });
}

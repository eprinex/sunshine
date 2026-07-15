import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

/// 15 Temmuz Demokrasi ve Millî Birlik Günü anma ekranı.
/// FCM `type: commemorate` veya `/commemorate` rotası ile açılır.
class CommemorateScreen extends StatelessWidget {
  static const defaultTitle = '15 Temmuz Demokrasi ve Millî Birlik Günü';
  static const defaultBody =
      'Bugün, demokrasimiz için canlarını feda eden şehitlerimizi '
      'saygı ve rahmetle anıyoruz. Milletçe birliğimizi koruyor, '
      'demokrasi zaferimizi hatırlıyoruz.';
  static const defaultAsset = 'assets/images/july15_commemorate.png';

  final String? title;
  final String? body;
  final String? imageUrl;

  const CommemorateScreen({
    super.key,
    this.title,
    this.body,
    this.imageUrl,
  });

  factory CommemorateScreen.fromState(GoRouterState state) {
    final q = state.uri.queryParameters;
    final extra = state.extra;
    String? title = q['title'];
    String? body = q['body'];
    String? imageUrl = q['imageUrl'];
    if (extra is Map) {
      title ??= extra['title'] as String?;
      body ??= extra['body'] as String?;
      imageUrl ??= extra['imageUrl'] as String?;
    }
    return CommemorateScreen(
      title: title,
      body: body,
      imageUrl: imageUrl,
    );
  }

  String get _title {
    final t = title?.trim();
    return (t != null && t.isNotEmpty) ? t : defaultTitle;
  }

  String get _body {
    final b = body?.trim();
    return (b != null && b.isNotEmpty) ? b : defaultBody;
  }

  void _close(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final networkUrl = imageUrl?.trim();
    final hasNetwork =
        networkUrl != null &&
        networkUrl.isNotEmpty &&
        networkUrl.startsWith('http');

    return Scaffold(
      backgroundColor: const Color(0xFF0A0608),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0A0608),
              Color(0xFF1A0A0E),
              Color(0xFF2C1014),
              Color(0xFF1A0C10),
            ],
            stops: [0.0, 0.35, 0.7, 1.0],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 16, 28, 20),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        const SizedBox(height: 12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 360),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: AspectRatio(
                              aspectRatio: 3 / 4,
                              child: hasNetwork
                                  ? Image.network(
                                      networkUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          Image.asset(
                                        defaultAsset,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  : Image.asset(
                                      defaultAsset,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          _title,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.cinzel(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                            color: const Color(0xFFE8D5C4),
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _body,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.crimsonText(
                            fontSize: 16,
                            height: 1.55,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFFC4B0A0),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _close(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF5C2A2E),
                      foregroundColor: const Color(0xFFE8D5C4),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      'Kapat',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

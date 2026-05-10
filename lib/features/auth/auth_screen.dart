import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'auth_controller.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _isLogin = true;
  bool _obscure = true;

  late final AnimationController _bgController;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
    _bgController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = ref.read(authControllerProvider.notifier);
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    bool ok;
    if (_isLogin) {
      ok = await auth.login(email, pass);
    } else {
      ok = await auth.register(
        email,
        pass,
        name: _nameCtrl.text.trim().isEmpty ? null : _nameCtrl.text.trim(),
      );
    }
    if (!mounted) return;
    final st = ref.read(authControllerProvider);
    if (ok && st.isAuthenticated) {
      context.go('/');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isLogin ? 'Giriş başarısız' : 'Kayıt başarısız'),
          backgroundColor: Colors.red.shade400,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: AnimatedBuilder(
        animation: _bgController,
        builder: (context, child) {
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFF1A0A00),
                        const Color(0xFF2D1500),
                        const Color(0xFF1A0800),
                      ]
                    : [
                        Color.lerp(
                          const Color(0xFFFFF8E1),
                          const Color(0xFFFFECB3),
                          _bgController.value,
                        )!,
                        Color.lerp(
                          const Color(0xFFFFE0B2),
                          const Color(0xFFFFF3E0),
                          _bgController.value,
                        )!,
                        Color.lerp(
                          const Color(0xFFFFF9C4),
                          const Color(0xFFFFECB3),
                          _bgController.value,
                        )!,
                      ],
              ),
            ),
            child: child,
          );
        },
        child: SafeArea(
          child: Stack(
            children: [
              // Arka plan dekoratif güneş çemberleri
              Positioned(
                top: -60,
                right: -60,
                child: _DecorativeCircle(
                  size: 220,
                  color: Colors.amber.withValues(alpha: isDark ? 0.08 : 0.15),
                ),
              ),
              Positioned(
                bottom: -40,
                left: -40,
                child: _DecorativeCircle(
                  size: 160,
                  color: Colors.orange.withValues(alpha: isDark ? 0.06 : 0.12),
                ),
              ),
              Positioned(
                top: 120,
                left: -30,
                child: _DecorativeCircle(
                  size: 80,
                  color: Colors.amber.withValues(alpha: isDark ? 0.05 : 0.1),
                ),
              ),

              // İçerik
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Güneş ikonu
                        _SunIcon(isDark: isDark),
                        const SizedBox(height: 20),

                        // Başlık
                        Text(
                          'Sunshine Life Hub',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? Colors.amber.shade300
                                : const Color(0xFFE65100),
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Hayatını organize et, güneş gibi parla',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark
                                ? Colors.amber.shade100.withValues(alpha: 0.6)
                                : Colors.brown.shade400,
                          ),
                        ),
                        const SizedBox(height: 36),

                        // Form kartı
                        Container(
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : Colors.white.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: isDark
                                  ? Colors.amber.withValues(alpha: 0.15)
                                  : Colors.amber.withValues(alpha: 0.3),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.amber.withValues(
                                  alpha: isDark ? 0.08 : 0.15,
                                ),
                                blurRadius: 30,
                                spreadRadius: 0,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(24),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Toggle
                                Container(
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.amber.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  padding: const EdgeInsets.all(4),
                                  child: Row(
                                    children: [
                                      _TabButton(
                                        label: 'Giriş Yap',
                                        selected: _isLogin,
                                        isDark: isDark,
                                        onTap: () =>
                                            setState(() => _isLogin = true),
                                      ),
                                      _TabButton(
                                        label: 'Kayıt Ol',
                                        selected: !_isLogin,
                                        isDark: isDark,
                                        onTap: () =>
                                            setState(() => _isLogin = false),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 20),

                                // Ad alanı (sadece kayıt)
                                if (!_isLogin) ...[
                                  _SunTextField(
                                    controller: _nameCtrl,
                                    label: 'Ad (opsiyonel)',
                                    icon: Icons.person_outline_rounded,
                                    isDark: isDark,
                                  ),
                                  const SizedBox(height: 12),
                                ],

                                // E-posta
                                _SunTextField(
                                  controller: _emailCtrl,
                                  label: 'E-posta',
                                  icon: Icons.mail_outline_rounded,
                                  isDark: isDark,
                                  keyboardType: TextInputType.emailAddress,
                                  validator: (v) =>
                                      (v == null || !v.contains('@'))
                                          ? 'Geçerli e-posta girin'
                                          : null,
                                ),
                                const SizedBox(height: 12),

                                // Şifre
                                _SunTextField(
                                  controller: _passCtrl,
                                  label: 'Şifre',
                                  icon: Icons.lock_outline_rounded,
                                  isDark: isDark,
                                  obscureText: _obscure,
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscure
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      color: isDark
                                          ? Colors.amber.shade300
                                          : Colors.amber.shade700,
                                      size: 20,
                                    ),
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                  ),
                                  validator: (v) =>
                                      (v == null || v.length < 4)
                                          ? 'En az 4 karakter'
                                          : null,
                                ),
                                const SizedBox(height: 24),

                                // Giriş butonu
                                SizedBox(
                                  width: double.infinity,
                                  height: 52,
                                  child: ElevatedButton(
                                    onPressed: state.loading ? null : _submit,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: isDark
                                          ? Colors.amber.shade600
                                          : Colors.orange.shade700,
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: state.loading
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                _isLogin
                                                    ? Icons.wb_sunny_rounded
                                                    : Icons.person_add_rounded,
                                                size: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                _isLogin
                                                    ? 'Giriş Yap'
                                                    : 'Kayıt Ol',
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),

                                // Hata mesajı
                                if (state.error != null) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.red.withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.error_outline,
                                          color: Colors.red,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            state.error!,
                                            style: const TextStyle(
                                              color: Colors.red,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Google ile giriş
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: OutlinedButton(
                            onPressed: () => context.push('/google-login'),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: isDark
                                    ? Colors.amber.withValues(alpha: 0.3)
                                    : Colors.amber.shade300,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              backgroundColor: isDark
                                  ? Colors.white.withValues(alpha: 0.04)
                                  : Colors.white.withValues(alpha: 0.6),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Image.asset(
                                  'assets/images/google_logo.png',
                                  width: 20,
                                  height: 20,
                                  errorBuilder: (_, __, ___) => Icon(
                                    Icons.g_mobiledata_rounded,
                                    color: isDark
                                        ? Colors.amber.shade300
                                        : Colors.orange.shade700,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Google ile Giriş Yap',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: isDark
                                        ? Colors.amber.shade200
                                        : Colors.brown.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Yardımcı widget'lar ───────────────────────────────────────────────────

class _SunIcon extends StatelessWidget {
  final bool isDark;
  const _SunIcon({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            Colors.amber.shade200,
            Colors.amber.shade500,
            Colors.orange.shade600,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.amber.withValues(alpha: isDark ? 0.3 : 0.5),
            blurRadius: 24,
            spreadRadius: 4,
          ),
        ],
      ),
      child: const Icon(
        Icons.wb_sunny_rounded,
        size: 40,
        color: Colors.white,
      ),
    );
  }
}

class _DecorativeCircle extends StatelessWidget {
  final double size;
  final Color color;
  const _DecorativeCircle({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? (isDark ? Colors.amber.shade700 : Colors.orange.shade700)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight:
                  selected ? FontWeight.w600 : FontWeight.w400,
              color: selected
                  ? Colors.white
                  : (isDark
                      ? Colors.amber.shade200.withValues(alpha: 0.6)
                      : Colors.brown.shade400),
            ),
          ),
        ),
      ),
    );
  }
}

class _SunTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final bool isDark;
  final bool obscureText;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final Widget? suffixIcon;

  const _SunTextField({
    required this.controller,
    required this.label,
    required this.icon,
    required this.isDark,
    this.obscureText = false,
    this.keyboardType,
    this.validator,
    this.suffixIcon,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      validator: validator,
      style: TextStyle(
        color: isDark ? Colors.white : Colors.brown.shade900,
        fontSize: 15,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          color: isDark
              ? Colors.amber.shade300.withValues(alpha: 0.7)
              : Colors.brown.shade400,
          fontSize: 14,
        ),
        prefixIcon: Icon(
          icon,
          color: isDark ? Colors.amber.shade400 : Colors.amber.shade700,
          size: 20,
        ),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.amber.withValues(alpha: 0.06),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: isDark
                ? Colors.amber.withValues(alpha: 0.15)
                : Colors.amber.withValues(alpha: 0.25),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: isDark ? Colors.amber.shade400 : Colors.orange.shade600,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.red, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
    );
  }
}

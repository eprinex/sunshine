import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'auth_controller.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  bool _isLogin = true;
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _nameCtrl.dispose();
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
      ok = await auth.register(email, pass, name: _nameCtrl.text.trim().isEmpty ? null : _nameCtrl.text.trim());
    }
    if (!mounted) return;
    final st = ref.read(authControllerProvider);
    if (ok && st.isAuthenticated) {
      context.go('/');
    } else {
      final snack = SnackBar(content: Text(_isLogin ? 'Giriş başarısız' : 'Kayıt başarısız'));
      ScaffoldMessenger.of(context).showSnackBar(snack);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Hesap')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ChoiceChip(
                            label: const Text('Giriş'),
                            selected: _isLogin,
                            onSelected: (v) => setState(() => _isLogin = true),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('Kayıt'),
                            selected: !_isLogin,
                            onSelected: (v) => setState(() => _isLogin = false),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (!_isLogin)
                        TextFormField(
                          controller: _nameCtrl,
                          decoration: const InputDecoration(labelText: 'Ad (opsiyonel)'),
                        ),
                      TextFormField(
                        controller: _emailCtrl,
                        decoration: const InputDecoration(labelText: 'E-posta'),
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) => (v == null || !v.contains('@')) ? 'Geçerli e-posta girin' : null,
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _passCtrl,
                        decoration: InputDecoration(
                          labelText: 'Şifre',
                          suffixIcon: IconButton(
                            icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                            onPressed: () => setState(() => _obscure = !_obscure),
                          ),
                        ),
                        obscureText: _obscure,
                        validator: (v) => (v == null || v.length < 4) ? 'En az 4 karakter' : null,
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: state.loading ? null : _submit,
                          icon: state.loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login),
                          label: Text(_isLogin ? 'Giriş yap' : 'Kayıt ol'),
                        ),
                      ),
                      if (state.error != null) ...[
                        const SizedBox(height: 8),
                        Text(state.error!, style: const TextStyle(color: Colors.red)),
                      ]
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

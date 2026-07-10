import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sunshine_life_hub/core/auth/auth_session.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';
import 'package:sunshine_life_hub/features/auth/providers/auth_provider.dart';
import 'package:sunshine_life_hub/features/auth/services/user_profile_service.dart';

/// Profile Screen
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _usernameController = TextEditingController();
  String? _currentUsername;
  bool _loadingUsername = true;
  bool _saving = false;
  bool _editing = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadUsername());
  }

  Future<void> _loadUsername() async {
    setState(() {
      _loadingUsername = true;
      _loadError = null;
    });

    final uid = FirebaseAuth.instance.currentUser?.uid ??
        ref.read(authProvider).user?.id;
    if (uid == null) {
      setState(() => _loadingUsername = false);
      return;
    }

    try {
      final username = await UserProfileService.getUsername(uid);
      if (!mounted) return;
      setState(() {
        _currentUsername = username;
        _usernameController.text = username ?? '';
        _loadingUsername = false;
        _editing = username == null || username.isEmpty;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingUsername = false;
        _loadError = 'Kullanıcı adı okunamadı: $e';
        _editing = true;
      });
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  void _startEditing() {
    setState(() {
      _editing = true;
      _usernameController.text = _currentUsername ?? '';
    });
  }

  void _cancelEditing() {
    setState(() {
      _editing = false;
      _usernameController.text = _currentUsername ?? '';
    });
  }

  Future<void> _saveUsername() async {
    setState(() => _saving = true);
    final err = await UserProfileService.setUsername(_usernameController.text);
    if (!mounted) return;

    if (err != null) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: Colors.red.shade700),
      );
      return;
    }

    await ProjectShareService.registerCurrentUser().catchError((_) => null);
    await _loadUsername();
    if (!mounted) return;
    setState(() {
      _saving = false;
      _editing = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kullanıcı adı kaydedildi')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final user = authState.user;
    final hasUsername =
        _currentUsername != null && _currentUsername!.isNotEmpty;

    if (!authState.isAuthenticated || user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profil')),
        body: const Center(child: Text('Giriş yapılmadı')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: CircleAvatar(
              radius: 50,
              backgroundImage:
                  user.photoUrl != null ? NetworkImage(user.photoUrl!) : null,
              child: user.photoUrl == null
                  ? const Icon(Icons.person, size: 50)
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              user.displayName,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              user.email,
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
          ),
          const SizedBox(height: 24),
          Text('Kullanıcı adı', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_loadingUsername)
            const LinearProgressIndicator()
          else if (!_editing && hasUsername) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(context).dividerColor),
              ),
              child: Text(
                '@$_currentUsername',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Takım içi kişisel sohbet için kullanılır. Başka kullanıcılarla aynı olamaz.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _startEditing,
                icon: const Icon(Icons.edit_rounded),
                label: const Text('Düzenle'),
              ),
            ),
          ] else ...[
            if (_loadError != null) ...[
              Text(_loadError!, style: const TextStyle(color: Colors.orange)),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _usernameController,
              decoration: InputDecoration(
                prefixText: '@',
                hintText: 'ornek_kullanici',
                helperText:
                    '3-20 karakter (harf, rakam, _). Başka kullanıcılarla aynı olamaz.',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              autocorrect: false,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (hasUsername) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving ? null : _cancelEditing,
                      child: const Text('İptal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : _saveUsername,
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(hasUsername ? 'Kaydet' : 'Kullanıcı Adını Kaydet'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 32),
          ElevatedButton.icon(
            onPressed: () async {
              await performFullSignOut(ref);
              if (context.mounted) context.go('/cloud-auth');
            },
            icon: const Icon(Icons.logout),
            label: const Text('Çıkış Yap'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

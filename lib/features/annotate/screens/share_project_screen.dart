import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';

/// Proje paylaşım ekranı.
/// [selectionOnly] = true ise sadece kullanıcı seçer ve [ShareableUser] döndürür.
/// [selectionOnly] = false ise kullanıcı seçer ve projeyi gönderir.
class ShareProjectScreen extends StatefulWidget {
  final ProjectItem project;
  final List<Annotation> annotations;
  final bool isFolder;
  final int folderProjectCount;
  final bool selectionOnly; // Klasör paylaşımı için: sadece kullanıcı seç

  const ShareProjectScreen({
    super.key,
    required this.project,
    required this.annotations,
    this.isFolder = false,
    this.folderProjectCount = 0,
    this.selectionOnly = false,
  });

  @override
  State<ShareProjectScreen> createState() => _ShareProjectScreenState();
}

class _ShareProjectScreenState extends State<ShareProjectScreen> {
  final _searchCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  List<ShareableUser> _searchResults = [];
  ShareableUser? _selectedUser;
  bool _isSearching = false;
  bool _isSending = false;
  String? _statusMessage;
  String? _searchError;

  @override
  void dispose() {
    _searchCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    if (query.trim().length < 2) {
      setState(() {
        _searchResults = [];
        _searchError = null;
      });
      return;
    }
    setState(() {
      _isSearching = true;
      _searchError = null;
    });
    final result = await ProjectShareService.searchUsers(query);
    if (mounted) {
      setState(() {
        _isSearching = false;
        if (result.hasError) {
          _searchError = result.error;
          _searchResults = [];
        } else {
          _searchResults = result.users;
          _searchError = null;
        }
      });
    }
  }

  Future<void> _send() async {
    if (_selectedUser == null) return;

    // selectionOnly modunda: kullanıcıyı döndür, gönderme
    if (widget.selectionOnly) {
      Navigator.pop(context, _selectedUser);
      return;
    }

    setState(() {
      _isSending = true;
      _statusMessage = null;
    });

    final result = await ProjectShareService.shareProject(
      project: widget.project,
      annotations: widget.annotations,
      targetUserId: _selectedUser!.uid,
      message: _messageCtrl.text.trim().isEmpty
          ? null
          : _messageCtrl.text.trim(),
    );

    if (mounted) {
      setState(() => _isSending = false);
      if (result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Proje "${widget.project.name}" başarıyla gönderildi!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      } else {
        setState(() => _statusMessage = result.errorMessage);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.selectionOnly ? 'Alıcı Seç' : 'Proje Paylaş'),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Column(
        children: [
          // ─── PROJE BİLGİSİ ─────────────────────────────────────────
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    widget.isFolder
                        ? Icons.folder_shared_rounded
                        : widget.project.type == ProjectType.image
                            ? Icons.image_rounded
                            : Icons.draw_rounded,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.project.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        widget.isFolder
                            ? '${widget.folderProjectCount} proje • Klasör (her proje ayrı gönderilir)'
                            : '${widget.annotations.length} çizim • ${widget.project.type == ProjectType.image ? 'Resimli' : 'Kanvas'}',
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ─── KULLANICI ARAMA ────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              onChanged: _search,
              decoration: InputDecoration(
                hintText: 'Kullanıcı adı veya e-posta ile ara...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _isSearching
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() {
                                _searchResults = [];
                                _selectedUser = null;
                                _searchError = null;
                              });
                            },
                          )
                        : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                filled: true,
                fillColor: isDark ? const Color(0xFF1E293B) : Colors.grey[50],
              ),
            ),
          ),

          // ─── ARAMA HATASI ───────────────────────────────────────────
          if (_searchError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: Colors.orange, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _searchError!,
                        style: const TextStyle(
                            color: Colors.orange, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // ─── ARAMA SONUÇLARI ────────────────────────────────────────
          if (_searchResults.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? Colors.white12 : Colors.grey.shade200,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _searchResults.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: isDark ? Colors.white12 : Colors.grey.shade100,
                ),
                itemBuilder: (context, i) {
                  final user = _searchResults[i];
                  final isSelected = _selectedUser?.uid == user.uid;
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundImage: user.photoUrl != null
                          ? NetworkImage(user.photoUrl!)
                          : null,
                      backgroundColor: theme.colorScheme.primary
                          .withValues(alpha: 0.2),
                      child: user.photoUrl == null
                          ? Text(
                              user.displayName.isNotEmpty
                                  ? user.displayName[0].toUpperCase()
                                  : '?',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          : null,
                    ),
                    title: Text(
                      user.displayName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(user.email),
                    trailing: isSelected
                        ? Icon(Icons.check_circle,
                            color: theme.colorScheme.primary)
                        : null,
                    selected: isSelected,
                    selectedTileColor: theme.colorScheme.primary
                        .withValues(alpha: 0.08),
                    onTap: () => setState(() => _selectedUser = user),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  );
                },
              ),
            ),

          // ─── SEÇİLEN KULLANICI ──────────────────────────────────────
          if (_selectedUser != null) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Alıcı',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.grey[300] : Colors.grey[700],
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color:
                            theme.colorScheme.primary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundImage: _selectedUser!.photoUrl != null
                              ? NetworkImage(_selectedUser!.photoUrl!)
                              : null,
                          backgroundColor: theme.colorScheme.primary
                              .withValues(alpha: 0.2),
                          child: _selectedUser!.photoUrl == null
                              ? Text(
                                  _selectedUser!.displayName.isNotEmpty
                                      ? _selectedUser!.displayName[0]
                                          .toUpperCase()
                                      : '?',
                                  style: TextStyle(
                                      color: theme.colorScheme.primary),
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedUser!.displayName,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              Text(
                                _selectedUser!.email,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark
                                      ? Colors.grey[400]
                                      : Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () =>
                              setState(() => _selectedUser = null),
                        ),
                      ],
                    ),
                  ),
                  // Mesaj alanı sadece normal gönderimde göster
                  if (!widget.selectionOnly) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _messageCtrl,
                      decoration: InputDecoration(
                        hintText: 'Mesaj ekle (isteğe bağlı)',
                        prefixIcon: const Icon(Icons.message_outlined),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        filled: true,
                        fillColor:
                            isDark ? const Color(0xFF1E293B) : Colors.grey[50],
                      ),
                      maxLines: 2,
                    ),
                  ],
                ],
              ),
            ),
          ],

          // ─── HATA MESAJI ────────────────────────────────────────────
          if (_statusMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        color: Colors.red, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusMessage!,
                        style: const TextStyle(
                            color: Colors.red, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          const Spacer(),

          // ─── GÖNDER / DEVAM BUTONU ──────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: _selectedUser == null || _isSending ? null : _send,
                icon: _isSending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(widget.selectionOnly
                        ? Icons.arrow_forward_rounded
                        : Icons.send_rounded),
                label: Text(
                  _isSending
                      ? 'Gönderiliyor...'
                      : widget.selectionOnly
                          ? 'Devam Et'
                          : 'Gönder',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_model.dart';
import 'package:sunshine_life_hub/features/annotate/annotation_storage_service.dart';
import 'package:sunshine_life_hub/features/annotate/services/project_share_service.dart';
import 'package:sunshine_life_hub/features/team_collab/models/team_model.dart';
import 'package:sunshine_life_hub/features/team_collab/services/team_service.dart';

/// Kullanıcı veya takım paylaşım hedefi.
class ShareTarget {
  final ShareableUser? user;
  final Team? team;

  const ShareTarget.user(ShareableUser this.user) : team = null;
  const ShareTarget.team(Team this.team) : user = null;

  bool get isUser => user != null;
  bool get isTeam => team != null;
}

/// Proje paylaşım ekranı.
/// [selectionOnly] = true ise hedef seçer ve [ShareTarget] döndürür.
class ShareProjectScreen extends StatefulWidget {
  final ProjectItem project;
  final List<Annotation> annotations;
  final bool isFolder;
  final int folderProjectCount;
  final bool selectionOnly;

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

class _ShareProjectScreenState extends State<ShareProjectScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  final _teamSearchCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  final _teamService = TeamService();

  List<ShareableUser> _searchResults = [];
  ShareableUser? _selectedUser;
  Team? _selectedTeam;
  List<Team> _myTeams = [];
  bool _isSearching = false;
  bool _isSending = false;
  bool _teamsLoading = true;
  String? _statusMessage;
  String? _searchError;
  String _teamQuery = '';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging) setState(() {});
    });
    _loadTeams();
  }

  Future<void> _loadTeams() async {
    try {
      final teams = await _teamService.watchMyTeams().first;
      if (mounted) {
        setState(() {
          _myTeams = teams;
          _teamsLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _teamsLoading = false);
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    _teamSearchCtrl.dispose();
    _messageCtrl.dispose();
    super.dispose();
  }

  List<Team> get _filteredTeams {
    final q = _teamQuery.trim().toLowerCase();
    if (q.isEmpty) return _myTeams;
    return _myTeams
        .where((t) => t.name.toLowerCase().contains(q))
        .toList();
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
    if (_tabCtrl.index == 0) {
      await _sendToUser();
    } else {
      await _sendToTeam();
    }
  }

  Future<void> _sendToUser() async {
    if (_selectedUser == null) return;

    if (widget.selectionOnly) {
      Navigator.pop(context, ShareTarget.user(_selectedUser!));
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

    if (!mounted) return;
    setState(() => _isSending = false);
    if (result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Proje "${widget.project.name}" başarıyla gönderildi!'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } else {
      setState(() => _statusMessage = result.errorMessage);
    }
  }

  Future<void> _sendToTeam() async {
    if (_selectedTeam == null) return;

    if (widget.selectionOnly) {
      Navigator.pop(context, ShareTarget.team(_selectedTeam!));
      return;
    }

    setState(() {
      _isSending = true;
      _statusMessage = null;
    });

    final result = await ProjectShareService.shareProjectToTeam(
      project: widget.project,
      annotations: widget.annotations,
      teamId: _selectedTeam!.id,
    );

    if (!mounted) return;
    setState(() => _isSending = false);
    if (result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Proje "${widget.project.name}" "${_selectedTeam!.name}" takımına eklendi',
          ),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } else {
      setState(() => _statusMessage = result.errorMessage);
    }
  }

  bool get _canSend {
    if (_isSending) return false;
    if (_tabCtrl.index == 0) return _selectedUser != null;
    return _selectedTeam != null;
  }

  String _typeLabel() {
    switch (widget.project.type) {
      case ProjectType.image:
        return 'Resimli';
      case ProjectType.pdf:
        return 'PDF';
      case ProjectType.canvas:
        return 'Kanvas';
    }
  }

  IconData _typeIcon() {
    if (widget.isFolder) return Icons.folder_shared_rounded;
    switch (widget.project.type) {
      case ProjectType.image:
        return Icons.image_rounded;
      case ProjectType.pdf:
        return Icons.picture_as_pdf_rounded;
      case ProjectType.canvas:
        return Icons.draw_rounded;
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
        bottom: TabBar(
          controller: _tabCtrl,
          tabs: const [
            Tab(text: 'Kullanıcı', icon: Icon(Icons.person_outline)),
            Tab(text: 'Takımlarım', icon: Icon(Icons.groups_outlined)),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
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
                  child: Icon(_typeIcon(), color: theme.colorScheme.primary),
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
                            ? '${widget.folderProjectCount} proje • Klasör'
                            : '${widget.annotations.length} çizim • ${_typeLabel()}',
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
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                _buildUserTab(isDark, theme),
                _buildTeamTab(isDark, theme),
              ],
            ),
          ),
          if (_statusMessage != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusMessage!,
                        style: const TextStyle(color: Colors.red, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: _canSend ? _send : null,
                icon: _isSending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        widget.selectionOnly
                            ? Icons.arrow_forward_rounded
                            : _tabCtrl.index == 1
                                ? Icons.group_add_rounded
                                : Icons.send_rounded,
                      ),
                label: Text(
                  _isSending
                      ? 'Gönderiliyor...'
                      : widget.selectionOnly
                          ? 'Devam Et'
                          : _tabCtrl.index == 1
                              ? 'Takıma Ekle'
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

  Widget _buildUserTab(bool isDark, ThemeData theme) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      children: [
        TextField(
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
        if (_searchError != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
            ),
            child: Text(
              _searchError!,
              style: const TextStyle(color: Colors.orange, fontSize: 12),
            ),
          ),
        ],
        if (_searchResults.isNotEmpty) ...[
          const SizedBox(height: 8),
          ..._searchResults.map((user) {
            final isSelected = _selectedUser?.uid == user.uid;
            return ListTile(
              leading: CircleAvatar(
                backgroundImage:
                    user.photoUrl != null ? NetworkImage(user.photoUrl!) : null,
                backgroundColor:
                    theme.colorScheme.primary.withValues(alpha: 0.2),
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
                  ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                  : null,
              selected: isSelected,
              onTap: () => setState(() {
                _selectedUser = user;
                _selectedTeam = null;
              }),
            );
          }),
        ],
        if (_selectedUser != null && !widget.selectionOnly) ...[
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
              fillColor: isDark ? const Color(0xFF1E293B) : Colors.grey[50],
            ),
            maxLines: 2,
          ),
        ],
      ],
    );
  }

  Widget _buildTeamTab(bool isDark, ThemeData theme) {
    if (_teamsLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final teams = _filteredTeams;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      children: [
        TextField(
          controller: _teamSearchCtrl,
          onChanged: (v) => setState(() => _teamQuery = v),
          decoration: InputDecoration(
            hintText: 'Takım adı ile ara...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _teamQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _teamSearchCtrl.clear();
                      setState(() => _teamQuery = '');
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
        const SizedBox(height: 8),
        if (_myTeams.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Üye olduğunuz takım yok',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          )
        else if (teams.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Eşleşen takım bulunamadı',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          )
        else
          ...teams.map((team) {
            final isSelected = _selectedTeam?.id == team.id;
            return ListTile(
              leading: CircleAvatar(
                backgroundColor:
                    theme.colorScheme.primary.withValues(alpha: 0.2),
                child: Icon(
                  Icons.groups_rounded,
                  color: theme.colorScheme.primary,
                ),
              ),
              title: Text(
                team.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text('${team.members.length} üye'),
              trailing: isSelected
                  ? Icon(Icons.check_circle, color: theme.colorScheme.primary)
                  : null,
              selected: isSelected,
              onTap: () => setState(() {
                _selectedTeam = team;
                _selectedUser = null;
              }),
            );
          }),
      ],
    );
  }
}

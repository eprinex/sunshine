import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/team_creation_data.dart';
import 'package:sunshine_life_hub/features/team_collaboration/models/user_model.dart';
import 'package:sunshine_life_hub/features/team_collaboration/controllers/team_management_controller.dart';

class TeamCreationDialog extends ConsumerStatefulWidget {
  final Function(TeamCreationData) onTeamCreated;

  const TeamCreationDialog({
    super.key,
    required this.onTeamCreated,
  });

  @override
  ConsumerState<TeamCreationDialog> createState() => _TeamCreationDialogState();
}

class _TeamCreationDialogState extends ConsumerState<TeamCreationDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _departmentController = TextEditingController();
  
  String? _selectedCaptainId;
  final List<String> _selectedAdminIds = [];
  final List<String> _selectedMemberIds = [];
  
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _departmentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final availableUsers = ref.watch(availableUsersProvider);
    
    return Dialog(
      child: Container(
        width: MediaQuery.of(context).size.width * 0.9,
        height: MediaQuery.of(context).size.height * 0.8,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                const Icon(Icons.group_add, size: 28),
                const SizedBox(width: 12),
                const Text(
                  'Yeni Takım Oluştur',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            
            const SizedBox(height: 24),
            
            // Form
            Expanded(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Team Name
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Takım Adı *',
                          hintText: 'Örn: Frontend Geliştirme Takımı',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Takım adı gereklidir';
                          }
                          return null;
                        },
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Department
                      TextFormField(
                        controller: _departmentController,
                        decoration: const InputDecoration(
                          labelText: 'Bölüm/Departman *',
                          hintText: 'Örn: Yazılım Geliştirme',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Bölüm adı gereklidir';
                          }
                          return null;
                        },
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Team Captain Selection
                      const Text(
                        'Takım Kaptanı *',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Takım kaptanı en üst düzey yetkiye sahiptir ve gün içindeki tüm değişiklikleri geri alabilir.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: availableUsers.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: Text('Kullanıcılar yükleniyor...'),
                              )
                            : Column(
                                children: availableUsers.map((user) {
                                  return RadioListTile<String>(
                                    title: Text(user.displayName),
                                    subtitle: Text(user.email),
                                    value: user.id,
                                    groupValue: _selectedCaptainId,
                                    onChanged: (value) {
                                      setState(() {
                                        _selectedCaptainId = value;
                                        // Captain admin listesinde olamaz
                                        _selectedAdminIds.remove(value);
                                        _selectedMemberIds.remove(value);
                                      });
                                    },
                                  );
                                }).toList(),
                              ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Admins Selection
                      const Text(
                        'Adminler',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Adminler çizimleri ve tasarımları silme, ekleme, düzeltme işlemlerini yapabilir.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: availableUsers
                              .where((user) => user.id != _selectedCaptainId)
                              .map((user) {
                            return CheckboxListTile(
                              title: Text(user.displayName),
                              subtitle: Text(user.email),
                              value: _selectedAdminIds.contains(user.id),
                              onChanged: (value) {
                                setState(() {
                                  if (value == true) {
                                    _selectedAdminIds.add(user.id);
                                    _selectedMemberIds.remove(user.id);
                                  } else {
                                    _selectedAdminIds.remove(user.id);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Members Selection
                      const Text(
                        'Takım Üyeleri',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Takım üyeleri çizimlerdeki anlık değişiklikleri ve bültenleri görebilir.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),
                      
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          children: availableUsers
                              .where((user) => 
                                  user.id != _selectedCaptainId &&
                                  !_selectedAdminIds.contains(user.id))
                              .map((user) {
                            return CheckboxListTile(
                              title: Text(user.displayName),
                              subtitle: Text(user.email),
                              value: _selectedMemberIds.contains(user.id),
                              onChanged: (value) {
                                setState(() {
                                  if (value == true) {
                                    _selectedMemberIds.add(user.id);
                                  } else {
                                    _selectedMemberIds.remove(user.id);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isLoading ? null : () => Navigator.pop(context),
                    child: const Text('İptal'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _createTeam,
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Takım Oluştur'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _createTeam() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedCaptainId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Takım kaptanı seçilmelidir'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final teamData = TeamCreationData(
        name: _nameController.text.trim(),
        department: _departmentController.text.trim(),
        teamCaptainId: _selectedCaptainId!,
        adminIds: _selectedAdminIds,
        memberIds: _selectedMemberIds,
        settings: {
          'createdAt': DateTime.now().toIso8601String(),
          'autoTimestamp': true,
        },
      );

      await widget.onTeamCreated(teamData);
      
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${teamData.name} takımı başarıyla oluşturuldu'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
}
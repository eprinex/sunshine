import 'package:flutter/material.dart';
import '../services/chat_service.dart';

class ApiKeyDialog extends StatefulWidget {
  const ApiKeyDialog({super.key});

  @override
  State<ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<ApiKeyDialog> {
  final _apiKeyController = TextEditingController();
  final _chatService = ChatService.instance;
  String _selectedProvider = 'gemini';
  bool _obscureKey = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final apiKey = await _chatService.getApiKey();
    final provider = await _chatService.getProvider();
    
    if (mounted) {
      setState(() {
        _apiKeyController.text = apiKey ?? '';
        _selectedProvider = provider;
      });
    }
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _saveSettings() async {
    setState(() => _isLoading = true);

    try {
      await _chatService.setApiKey(_apiKeyController.text.trim());
      await _chatService.setProvider(_selectedProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ayarlar kaydedildi'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hata: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.settings_rounded, color: Color(0xFFFF8F00)),
          SizedBox(width: 8),
          Text('API Ayarları'),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'AI Sağlayıcı',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'gemini',
                  label: Text('Gemini'),
                  icon: Icon(Icons.auto_awesome),
                ),
                ButtonSegment(
                  value: 'openai',
                  label: Text('OpenAI'),
                  icon: Icon(Icons.lightbulb_outline),
                ),
              ],
              selected: {_selectedProvider},
              onSelectionChanged: (Set<String> selection) {
                setState(() {
                  _selectedProvider = selection.first;
                });
              },
            ),
            const SizedBox(height: 20),
            
            const Text(
              'API Anahtarı',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _apiKeyController,
              obscureText: _obscureKey,
              decoration: InputDecoration(
                hintText: _selectedProvider == 'gemini'
                    ? 'Gemini API Key'
                    : 'OpenAI API Key',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscureKey ? Icons.visibility : Icons.visibility_off),
                  onPressed: () {
                    setState(() => _obscureKey = !_obscureKey);
                  },
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // Instructions
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline, size: 18, color: Colors.blue[700]),
                      const SizedBox(width: 8),
                      Text(
                        'API Anahtarı Nasıl Alınır?',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.blue[700],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_selectedProvider == 'gemini') ...[
                    const Text(
                      '1. makersuite.google.com/app/apikey adresine gidin\n'
                      '2. "Create API Key" butonuna tıklayın\n'
                      '3. Oluşturulan anahtarı kopyalayıp buraya yapıştırın',
                      style: TextStyle(fontSize: 12),
                    ),
                  ] else ...[
                    const Text(
                      '1. platform.openai.com adresine gidin\n'
                      '2. API Keys bölümüne gidin\n'
                      '3. "Create new secret key" ile anahtar oluşturun\n'
                      '4. Anahtarı kopyalayıp buraya yapıştırın',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            
            const SizedBox(height: 12),
            
            // Privacy notice
            Row(
              children: [
                Icon(Icons.lock_outline, size: 16, color: Colors.grey[600]),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'API anahtarınız güvenli bir şekilde cihazınızda saklanır.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.grey[600],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _saveSettings,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFF8F00),
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Kaydet'),
        ),
      ],
    );
  }
}

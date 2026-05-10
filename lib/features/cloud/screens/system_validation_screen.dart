import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/system_validator.dart';

/// System validation and testing screen
class SystemValidationScreen extends ConsumerStatefulWidget {
  const SystemValidationScreen({super.key});

  @override
  ConsumerState<SystemValidationScreen> createState() => _SystemValidationScreenState();
}

class _SystemValidationScreenState extends ConsumerState<SystemValidationScreen> {
  SystemValidationResult? _validationResult;
  bool _isValidating = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sistem Doğrulama'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            onPressed: _isValidating ? null : _runValidation,
            icon: const Icon(Icons.play_arrow),
            tooltip: 'Doğrulama Başlat',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Card
            _buildHeaderCard(),
            
            const SizedBox(height: 16),
            
            // Validation Controls
            _buildControlsCard(),
            
            const SizedBox(height: 16),
            
            // Results
            if (_validationResult != null)
              _buildResultsCard(_validationResult!),
            
            if (_isValidating)
              _buildLoadingCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.verified_user,
                  color: Colors.blue[700],
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Sistem Doğrulama',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Bu araç, bulut tabanlı veri yönetimi sisteminin tüm bileşenlerini test eder ve '
              'sistem bütünlüğünü doğrular. Doğrulama işlemi şunları kontrol eder:',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                _buildFeatureChip('Kimlik Doğrulama', Icons.security),
                _buildFeatureChip('Bulut Depolama', Icons.cloud),
                _buildFeatureChip('Veri Senkronizasyonu', Icons.sync),
                _buildFeatureChip('Önbellek Sistemi', Icons.memory),
                _buildFeatureChip('Hata Kurtarma', Icons.healing),
                _buildFeatureChip('Güvenlik', Icons.lock),
                _buildFeatureChip('Versiyon Kontrolü', Icons.history),
                _buildFeatureChip('Performans', Icons.speed),
                _buildFeatureChip('Entegrasyon', Icons.integration_instructions),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureChip(String label, IconData icon) {
    return Chip(
      avatar: Icon(icon, size: 16),
      label: Text(
        label,
        style: const TextStyle(fontSize: 12),
      ),
      backgroundColor: Colors.blue[50],
      side: BorderSide(color: Colors.blue[200]!),
    );
  }

  Widget _buildControlsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Doğrulama Kontrolleri',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isValidating ? null : _runValidation,
                icon: _isValidating 
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.play_arrow),
                label: Text(_isValidating ? 'Doğrulama Yapılıyor...' : 'Sistem Doğrulaması Başlat'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            
            if (_validationResult != null) ...[
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _clearResults,
                  icon: const Icon(Icons.clear),
                  label: const Text('Sonuçları Temizle'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Sistem doğrulaması yapılıyor...',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Bu işlem birkaç saniye sürebilir.',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsCard(SystemValidationResult result) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Results Header
            Row(
              children: [
                Icon(
                  result.success ? Icons.check_circle : Icons.error,
                  color: result.success ? Colors.green : Colors.red,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Doğrulama Sonuçları',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: result.success ? Colors.green[100] : Colors.red[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    result.success ? 'BAŞARILI' : 'BAŞARISIZ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: result.success ? Colors.green[700] : Colors.red[700],
                    ),
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            // Summary Stats
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: result.success ? Colors.green[50] : Colors.red[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: result.success ? Colors.green[200]! : Colors.red[200]!,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildStatItem(
                      'Toplam Test',
                      '${result.totalTests}',
                      Icons.quiz,
                      Colors.blue[700]!,
                    ),
                  ),
                  Expanded(
                    child: _buildStatItem(
                      'Başarılı',
                      '${result.passedTests}',
                      Icons.check_circle,
                      Colors.green[700]!,
                    ),
                  ),
                  Expanded(
                    child: _buildStatItem(
                      'Başarısız',
                      '${result.failedTests}',
                      Icons.error,
                      Colors.red[700]!,
                    ),
                  ),
                  Expanded(
                    child: _buildStatItem(
                      'Süre',
                      '${result.duration.inMilliseconds}ms',
                      Icons.timer,
                      Colors.orange[700]!,
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 16),
            
            // Summary Text
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Text(
                result.summary,
                style: const TextStyle(fontSize: 14),
              ),
            ),
            
            if (result.error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red[200]!),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error, color: Colors.red),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Hata: ${result.error}',
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            
            const SizedBox(height: 16),
            
            // Detailed Test Results
            Text(
              'Detaylı Test Sonuçları',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            
            ...result.testResults.map((test) => _buildTestResultItem(test)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey[600],
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildTestResultItem(ValidationTest test) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: test.passed ? Colors.green[50] : Colors.red[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: test.passed ? Colors.green[200]! : Colors.red[200]!,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                test.passed ? Icons.check_circle : Icons.error,
                color: test.passed ? Colors.green : Colors.red,
                size: 16,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  test.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: test.passed ? Colors.green[700] : Colors.red[700],
                  ),
                ),
              ),
              Text(
                '${test.duration.inMilliseconds}ms',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
          if (test.issues.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...test.issues.map((issue) => Padding(
              padding: const EdgeInsets.only(left: 24, bottom: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '• ',
                    style: TextStyle(
                      color: Colors.red[600],
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      issue,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.red[600],
                      ),
                    ),
                  ),
                ],
              ),
            )),
          ],
        ],
      ),
    );
  }

  Future<void> _runValidation() async {
    setState(() {
      _isValidating = true;
      _validationResult = null;
    });

    try {
      final validator = ref.read(systemValidatorProvider);
      final result = await validator.validateSystem();
      
      if (mounted) {
        setState(() {
          _validationResult = result;
          _isValidating = false;
        });
        
        // Show completion snackbar
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.success 
                  ? 'Sistem doğrulaması başarıyla tamamlandı!'
                  : 'Sistem doğrulaması tamamlandı - ${result.failedTests} test başarısız',
            ),
            backgroundColor: result.success ? Colors.green : Colors.orange,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isValidating = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Doğrulama hatası: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _clearResults() {
    setState(() {
      _validationResult = null;
    });
  }
}
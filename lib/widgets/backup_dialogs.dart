import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/models/backup/backup_metadata.dart';
import 'package:sunshine_life_hub/models/backup/local_data_snapshot.dart';
import 'package:intl/intl.dart';

/// Geri yükleme onay dialog'u
class RestoreConfirmDialog extends StatelessWidget {
  final BackupMetadata? backupInfo;

  const RestoreConfirmDialog({
    super.key,
    this.backupInfo,
  });

  static Future<bool?> show(
    BuildContext context, {
    BackupMetadata? backupInfo,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (context) => RestoreConfirmDialog(backupInfo: backupInfo),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.cloud_download, color: Colors.green),
          SizedBox(width: 12),
          Text('Geri Yükle'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Buluttaki veriler geri yüklenecek. Bu işlem mevcut verilerinizi etkilemez.',
          ),
          if (backupInfo != null) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
            _buildInfoRow(
              context,
              Icons.calendar_today,
              'Yedekleme Tarihi',
              _formatDate(backupInfo!.timestamp),
            ),
            const SizedBox(height: 8),
            _buildInfoRow(
              context,
              Icons.folder,
              'Projeler',
              '${backupInfo!.projectCount} adet',
            ),
            const SizedBox(height: 8),
            _buildInfoRow(
              context,
              Icons.photo,
              'Fotoğraflar',
              '${backupInfo!.photoCount} adet',
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.cloud_download),
          label: const Text('Geri Yükle'),
          style: FilledButton.styleFrom(backgroundColor: Colors.green),
        ),
      ],
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      children: [
        Icon(icon, size: 16, color: Colors.grey[600]),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey[600],
              ),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return DateFormat('d MMMM yyyy, HH:mm', 'tr_TR').format(date);
  }
}

/// Bulut verilerini silme onay dialog'u
class DeleteCloudDataDialog extends StatelessWidget {
  const DeleteCloudDataDialog({super.key});

  static Future<bool?> show(BuildContext context) {
    return showDialog<bool>(
      context: context,
      builder: (context) => const DeleteCloudDataDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.warning, color: Colors.red),
          SizedBox(width: 12),
          Text('Emin misiniz?'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Buluttaki tüm yedekler kalıcı olarak silinecek.',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.red.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.red.withOpacity(0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 20, color: Colors.red),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Bu işlem geri alınamaz!',
                    style: TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Yerel verileriniz etkilenmeyecektir.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey[600],
                ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('İptal'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.delete_forever),
          label: const Text('Sil'),
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
        ),
      ],
    );
  }
}

/// İlk kurulum yedek bulundu dialog'u
class FirstTimeBackupFoundDialog extends StatelessWidget {
  final BackupMetadata backupInfo;

  const FirstTimeBackupFoundDialog({
    super.key,
    required this.backupInfo,
  });

  static Future<bool?> show(
    BuildContext context,
    BackupMetadata backupInfo,
  ) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => FirstTimeBackupFoundDialog(backupInfo: backupInfo),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.cloud_done, color: Colors.blue, size: 32),
          SizedBox(width: 12),
          Expanded(
            child: Text('Verileriniz Bulundu!'),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Bulutta yedeklenmiş verileriniz var. Geri yüklemek ister misiniz?',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Column(
              children: [
                _buildInfoRow(
                  context,
                  Icons.calendar_today,
                  'Yedekleme Tarihi',
                  _formatDate(backupInfo.timestamp),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatChip(
                      context,
                      Icons.folder,
                      '${backupInfo.projectCount}',
                      'Proje',
                    ),
                    _buildStatChip(
                      context,
                      Icons.photo,
                      '${backupInfo.photoCount}',
                      'Fotoğraf',
                    ),
                    _buildStatChip(
                      context,
                      Icons.note,
                      '${backupInfo.annotationCount}',
                      'Ölçüm',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Hayır, Boş Başla'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.cloud_download),
          label: const Text('Evet, Geri Yükle'),
          style: FilledButton.styleFrom(backgroundColor: Colors.blue),
        ),
      ],
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.blue),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.grey[700],
              ),
        ),
        Expanded(
          child: Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatChip(
    BuildContext context,
    IconData icon,
    String value,
    String label,
  ) {
    return Column(
      children: [
        Icon(icon, size: 24, color: Colors.blue),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.blue,
              ),
        ),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey[600],
              ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return DateFormat('d MMMM yyyy, HH:mm', 'tr_TR').format(date);
  }
}

class CloudBackupMismatchDialog extends StatelessWidget {
  final BackupMetadata cloudInfo;
  final LocalDataSnapshot localInfo;

  const CloudBackupMismatchDialog({
    super.key,
    required this.cloudInfo,
    required this.localInfo,
  });

  static Future<bool?> show(
    BuildContext context,
    BackupMetadata cloudInfo,
    LocalDataSnapshot localInfo,
  ) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => CloudBackupMismatchDialog(
        cloudInfo: cloudInfo,
        localInfo: localInfo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.sync_problem, color: Colors.orange, size: 32),
          SizedBox(width: 12),
          Expanded(child: Text('Veriler Uyuşmuyor')),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Telefondaki veriler bulut yedeği ile aynı değil. Buluttan geri yüklemek ister misiniz?',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 16),
          Text('Telefon: ${localInfo.projectCount} proje, ${localInfo.annotationCount} ölçüm'),
          Text(
            'Bulut: ${cloudInfo.projectCount} proje, ${cloudInfo.annotationCount} ölçüm',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Text(
            'Son yedek: ${DateFormat('d MMM yyyy, HH:mm', 'tr_TR').format(cloudInfo.timestamp)}',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Hayır, Telefonu Koru'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, true),
          icon: const Icon(Icons.cloud_download),
          label: const Text('Evet, Buluttan İndir'),
        ),
      ],
    );
  }
}

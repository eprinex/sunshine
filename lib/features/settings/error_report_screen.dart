import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sunshine_life_hub/services/diagnostics/app_error_reporter.dart';

class ErrorReportScreen extends StatelessWidget {
  const ErrorReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Hata Raporu')),
      body: ValueListenableBuilder<List<AppErrorEntry>>(
        valueListenable: AppErrorReporter.entries,
        builder: (context, entries, _) {
          final reversed = entries.reversed.toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${entries.length} kayıt',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Kopyala',
                      onPressed: entries.isEmpty
                          ? null
                          : () async {
                              final report = AppErrorReporter.buildTextReport();
                              await Clipboard.setData(
                                ClipboardData(text: report),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Rapor panoya kopyalandı'),
                                ),
                              );
                            },
                      icon: const Icon(Icons.copy),
                    ),
                    IconButton(
                      tooltip: 'Paylaş',
                      onPressed: entries.isEmpty
                          ? null
                          : () {
                              final report = AppErrorReporter.buildTextReport();
                              Share.share(report, subject: 'Hata Raporu');
                            },
                      icon: const Icon(Icons.share),
                    ),
                    IconButton(
                      tooltip: 'Temizle',
                      onPressed: entries.isEmpty
                          ? null
                          : () => AppErrorReporter.clear(),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: reversed.isEmpty
                    ? const Center(
                        child: Text('Henüz hata kaydı yok'),
                      )
                    : ListView.separated(
                        itemCount: reversed.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final e = reversed[index];
                          return ListTile(
                            leading: Icon(
                              e.fatal ? Icons.error : Icons.info_outline,
                              color: e.fatal ? Colors.red : Colors.orange,
                            ),
                            title: Text(e.message, maxLines: 2, overflow: TextOverflow.ellipsis),
                            subtitle: Text(
                              '${e.source} • ${e.timestamp.toLocal()}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => _showDetails(context, e),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDetails(BuildContext context, AppErrorEntry e) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hata Detayı'),
        content: SingleChildScrollView(
          child: SelectableText(
            [
              'Tarih: ${e.timestamp.toIso8601String()}',
              'Kaynak: ${e.source}',
              'Mesaj: ${e.message}',
              if (e.error != null) 'Hata: ${e.error}',
              if (e.stackTrace != null) 'Stack:\n${e.stackTrace}',
            ].join('\n\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Kapat'),
          ),
        ],
      ),
    );
  }
}

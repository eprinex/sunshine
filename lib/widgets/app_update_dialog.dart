import 'package:flutter/material.dart';
import 'package:sunshine_life_hub/services/updates/app_update_info.dart';
import 'package:sunshine_life_hub/services/updates/app_update_service.dart';

class AppUpdateDialog extends StatefulWidget {
  final AppUpdateInfo info;

  const AppUpdateDialog({super.key, required this.info});

  static Future<void> show(BuildContext context, AppUpdateInfo info) {
    return showDialog<void>(
      context: context,
      barrierDismissible: !info.forceUpdate,
      builder: (_) => AppUpdateDialog(info: info),
    );
  }

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> {
  bool _downloading = false;
  double _progress = 0;
  String? _error;

  Future<void> _startUpdate() async {
    setState(() {
      _downloading = true;
      _error = null;
      _progress = 0;
    });

    try {
      // İndirmeden hemen önce taze Storage / RC URL
      await AppUpdateService.instance.downloadAndInstall(
        widget.info.apkUrl,
        onProgress: (value) {
          if (!mounted) return;
          setState(() => _progress = value);
        },
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;

    return PopScope(
      canPop: !info.forceUpdate && !_downloading,
      child: AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.system_update_alt_rounded),
            const SizedBox(width: 8),
            Expanded(child: Text(info.title)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (info.message.trim().isNotEmpty) ...[
              Text(info.message),
              const SizedBox(height: 12),
            ],
            Text(
              'Mevcut: ${info.currentBuild}  →  Yeni: ${info.latestBuild}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            if (_downloading) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: _progress > 0 ? _progress : null),
              const SizedBox(height: 8),
              Text(
                _progress > 0
                    ? 'İndiriliyor %${(_progress * 100).round()}'
                    : 'İndirme başlıyor...',
                style: const TextStyle(fontSize: 13),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
        actions: [
          if (!info.forceUpdate && !_downloading)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Sonra'),
            ),
          FilledButton.icon(
            onPressed: _downloading ? null : _startUpdate,
            icon: const Icon(Icons.download_rounded),
            label: Text(info.forceUpdate ? 'Güncelle (zorunlu)' : 'Güncelle'),
          ),
        ],
      ),
    );
  }
}

class AppUpdateChecker {
  static bool _promptOpen = false;

  /// [forceRefresh] bildirim / Ayarlar için Remote Config’i zorla yeniler.
  static Future<void> maybePrompt(
    BuildContext context, {
    bool forceRefresh = false,
    bool showUpToDateSnack = false,
  }) async {
    if (_promptOpen) return;
    _promptOpen = true;
    try {
      final info = await AppUpdateService.instance.checkForUpdate(
        forceRefresh: forceRefresh,
      );
      if (!context.mounted) return;
      if (info == null) {
        if (showUpToDateSnack) {
          final status = await AppUpdateService.instance.statusSummary();
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Uygulama güncel (sürüm ${status.version}+${status.current}).',
              ),
            ),
          );
        }
        return;
      }
      await AppUpdateDialog.show(context, info);
    } finally {
      _promptOpen = false;
    }
  }
}

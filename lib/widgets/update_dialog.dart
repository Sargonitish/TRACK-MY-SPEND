import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:spendtrack/services/update_service.dart';
import 'package:spendtrack/theme/app_tokens.dart';

class UpdateDialog extends StatefulWidget {
  const UpdateDialog({
    super.key,
    required this.update,
  });

  final AppUpdateInfo update;

  static Future<void> show(
    BuildContext context, {
    required AppUpdateInfo update,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => UpdateDialog(update: update),
    );
  }

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  bool _isDownloading = false;
  double _progress = 0;
  File? _downloadedFile;
  String? _statusMessage;
  bool _isError = false;

  String _formatSize(int bytes) {
    if (bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  Future<void> _downloadAndInstall() async {
    setState(() {
      _isDownloading = true;
      _progress = 0;
      _statusMessage = 'Downloading update...';
      _isError = false;
    });

    try {
      final file = await UpdateService.downloadApk(
        widget.update,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _downloadedFile = file;
        _isDownloading = false;
      });
      await _triggerInstall();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _isError = true;
        _statusMessage = 'Download failed: $error';
      });
    }
  }

  Future<void> _triggerInstall() async {
    final file = _downloadedFile;
    if (file == null) return;

    final status = await UpdateService.installApk(file.path);
    if (!mounted) return;

    switch (status) {
      case ApkInstallStatus.launched:
        setState(() {
          _isError = false;
          _statusMessage =
              'Installer opened. Tap Update to install without losing your data.';
        });
      case ApkInstallStatus.needsPermission:
        setState(() {
          _isError = false;
          _statusMessage =
              'Allow SpendTrack to install unknown apps in Settings, then return and tap Install APK.';
        });
      case ApkInstallStatus.fileMissing:
      case ApkInstallStatus.error:
        setState(() {
          _isError = true;
          _statusMessage = 'Could not launch Android installer. Try again.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final sizeText = _formatSize(widget.update.apkSizeBytes);

    return AlertDialog(
      title: Text('Update available (${widget.update.displayVersion})'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Your expenses, categories, and budgets will be kept when updating.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (sizeText.isNotEmpty) ...<Widget>[
              const SizedBox(height: AppSpacing.xs),
              Text('Download size: $sizeText', style: theme.textTheme.bodySmall),
            ],
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: colors.surfaceTonal,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                widget.update.releaseNotes,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            if (_isDownloading) ...<Widget>[
              const SizedBox(height: AppSpacing.lg),
              LinearProgressIndicator(value: _progress > 0 ? _progress : null),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${(_progress * 100).round()}%',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (_statusMessage != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              Text(
                _statusMessage!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _isError ? colors.danger : colors.inkMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _isDownloading ? null : () => Navigator.of(context).pop(),
          child: const Text('Later'),
        ),
        if (_downloadedFile != null)
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: _isDownloading ? null : _triggerInstall,
            child: const Text('Install APK'),
          )
        else
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: _isDownloading ? null : _downloadAndInstall,
            child: const Text('Update now'),
          ),
      ],
    );
  }
}

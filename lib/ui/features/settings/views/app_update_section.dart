import 'package:flutter/material.dart';
import 'package:gutbook/data/services/update_service.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';

class AppUpdateSection extends StatefulWidget {
  const AppUpdateSection({
    super.key,
    this.updateService,
  });

  final UpdateService? updateService;

  @override
  State<AppUpdateSection> createState() => _AppUpdateSectionState();
}

class _AppUpdateSectionState extends State<AppUpdateSection> {
  late final UpdateService _service;
  AppVersion? _currentVersion;
  bool _isChecking = false;
  bool _isDownloading = false;
  double? _downloadProgress;
  ReleaseInfo? _availableRelease;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _service = widget.updateService ?? UpdateService();
    _loadCurrentVersion();
  }

  Future<void> _loadCurrentVersion() async {
    final version = await _service.getCurrentVersion();
    if (!mounted) return;
    setState(() => _currentVersion = version);
  }

  Future<void> _checkForUpdates() async {
    setState(() {
      _isChecking = true;
      _statusMessage = null;
      _isError = false;
    });

    final result = await _service.checkForUpdate();
    if (!mounted) return;

    setState(() {
      _currentVersion = result.currentVersion;
      _isChecking = false;
      switch (result.status) {
        case UpdateStatus.upToDate:
          _availableRelease = null;
          _statusMessage =
              "You're on the latest version (v${result.currentVersion}).";
          _isError = false;
        case UpdateStatus.updateAvailable:
          _availableRelease = result.release;
          _statusMessage = null;
          _isError = false;
        case UpdateStatus.error:
          _statusMessage = result.errorMessage;
          _isError = true;
      }
    });
  }

  Future<void> _downloadAndInstall(ReleaseInfo release) async {
    setState(() {
      _isDownloading = true;
      _downloadProgress = 0;
      _statusMessage = null;
      _isError = false;
    });

    try {
      final status = await _service.downloadAndInstall(
        release,
        onProgress: (progress) {
          if (!mounted) return;
          setState(() => _downloadProgress = progress);
        },
      );
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _downloadProgress = null;
        switch (status) {
          case InstallStatus.started:
            _statusMessage = 'Installer opened for v${release.version}.';
            _isError = false;
          case InstallStatus.permissionRequired:
            _statusMessage =
                'Allow "Install unknown apps" in Android settings, then tap Download & install again.';
            _isError = false;
          case InstallStatus.unsupported:
            _statusMessage =
                'In-app APK install is only supported on Android.';
            _isError = true;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _downloadProgress = null;
        _statusMessage = 'Could not download update: $e';
        _isError = true;
      });
    }
  }

  String _formatSize(int? bytes) {
    if (bytes == null || bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    return ' · ${mb.toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final versionLabel = _currentVersion != null ? 'v$_currentVersion' : '...';
    final release = _availableRelease;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('App updates', style: textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          'Current version: $versionLabel. Checks GitHub Releases for newer APKs.',
          style: textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        NeoCard(
          color: AppColors.surface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('GitHub Releases', style: textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(
                          release != null
                              ? 'v${release.version} is available${_formatSize(release.apkSizeBytes)}'
                              : 'Installed: $versionLabel',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  NeoPillButton(
                    key: const Key('check_updates_button'),
                    color: AppColors.breakfastYellow,
                    selected: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    shadowOffset: const Offset(2, 2.5),
                    onTap: (_isChecking || _isDownloading)
                        ? null
                        : _checkForUpdates,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_isChecking)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.ink,
                            ),
                          )
                        else
                          const Icon(
                            Icons.system_update_outlined,
                            size: 16,
                            color: AppColors.ink,
                          ),
                        const SizedBox(width: 6),
                        Text(
                          _isChecking ? 'Checking...' : 'Check',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (release != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.lunchMint.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.ink, width: 1.4),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        release.title,
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (release.releaseNotes.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          release.releaseNotes,
                          maxLines: 6,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.ink,
                            height: 1.35,
                          ),
                        ),
                      ],
                      if (_isDownloading) ...[
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: _downloadProgress,
                          backgroundColor: AppColors.surface,
                          color: AppColors.ink,
                          minHeight: 6,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _downloadProgress != null
                              ? 'Downloading ${(_downloadProgress! * 100).round()}%...'
                              : 'Downloading APK...',
                          style: textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (release.apkDownloadUrl != null)
                            Expanded(
                              child: NeoPillButton(
                                key: const Key('download_install_button'),
                                color: AppColors.breakfastYellow,
                                selected: true,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 11,
                                  horizontal: 12,
                                ),
                                onTap: _isDownloading
                                    ? null
                                    : () => _downloadAndInstall(release),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.download_outlined,
                                      size: 18,
                                      color: AppColors.ink,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      _isDownloading
                                          ? 'Downloading...'
                                          : 'Download & install',
                                      style: textTheme.labelLarge,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (release.apkDownloadUrl != null &&
                              release.htmlUrl.isNotEmpty)
                            const SizedBox(width: 8),
                          if (release.htmlUrl.isNotEmpty)
                            NeoPillButton(
                              key: const Key('view_release_github_button'),
                              color: AppColors.surface,
                              selected: true,
                              padding: const EdgeInsets.symmetric(
                                vertical: 11,
                                horizontal: 14,
                              ),
                              onTap: _isDownloading
                                  ? null
                                  : () => _service.openReleasePage(release.htmlUrl),
                              child: Text(
                                'GitHub',
                                style: textTheme.labelLarge,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (_statusMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _statusMessage!,
                  style: textTheme.bodySmall?.copyWith(
                    color: _isError ? AppColors.alertRed : AppColors.ink,
                    fontWeight: _isError ? FontWeight.w500 : FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> showUpdateAvailableDialog(
  BuildContext context, {
  required UpdateService updateService,
  required ReleaseInfo release,
  required AppVersion currentVersion,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateAvailableDialog(
      updateService: updateService,
      release: release,
      currentVersion: currentVersion,
    ),
  );
}

class _UpdateAvailableDialog extends StatefulWidget {
  const _UpdateAvailableDialog({
    required this.updateService,
    required this.release,
    required this.currentVersion,
  });

  final UpdateService updateService;
  final ReleaseInfo release;
  final AppVersion currentVersion;

  @override
  State<_UpdateAvailableDialog> createState() => _UpdateAvailableDialogState();
}

class _UpdateAvailableDialogState extends State<_UpdateAvailableDialog> {
  bool _isDownloading = false;
  double? _progress;
  String? _message;
  bool _isError = false;

  Future<void> _startInstall() async {
    setState(() {
      _isDownloading = true;
      _progress = 0;
      _message = null;
      _isError = false;
    });

    try {
      final status = await widget.updateService.downloadAndInstall(
        widget.release,
        onProgress: (p) {
          if (!mounted) return;
          setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      switch (status) {
        case InstallStatus.started:
          Navigator.of(context).pop();
        case InstallStatus.permissionRequired:
          setState(() {
            _isDownloading = false;
            _progress = null;
            _message =
                'Allow "Install unknown apps" in Android settings, then tap Update again.';
            _isError = false;
          });
        case InstallStatus.unsupported:
          setState(() {
            _isDownloading = false;
            _progress = null;
            _message = 'In-app APK install is only supported on Android.';
            _isError = true;
          });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _progress = null;
        _message = 'Could not download update: $e';
        _isError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final release = widget.release;

    return AlertDialog(
      backgroundColor: AppColors.canvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.ink, width: 1.8),
      ),
      title: Text(
        'Update available (v${release.version})',
        style: textTheme.titleLarge,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'You are currently on v${widget.currentVersion}.',
              style: textTheme.bodySmall,
            ),
            if (release.releaseNotes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                release.releaseNotes,
                maxLines: 8,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium?.copyWith(height: 1.35),
              ),
            ],
            if (_isDownloading) ...[
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: _progress,
                backgroundColor: AppColors.surface,
                color: AppColors.ink,
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 4),
              Text(
                _progress != null
                    ? 'Downloading ${(_progress! * 100).round()}%...'
                    : 'Downloading APK...',
                style: textTheme.bodySmall,
              ),
            ],
            if (_message != null) ...[
              const SizedBox(height: 10),
              Text(
                _message!,
                style: textTheme.bodySmall?.copyWith(
                  color: _isError ? AppColors.alertRed : AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (!_isDownloading)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Later'),
          ),
        if (!_isDownloading && release.htmlUrl.isNotEmpty)
          TextButton(
            onPressed: () => widget.updateService.openReleasePage(release.htmlUrl),
            child: const Text('GitHub'),
          ),
        if (release.apkDownloadUrl != null)
          FilledButton(
            onPressed: _isDownloading ? null : _startInstall,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.breakfastYellow,
              foregroundColor: AppColors.ink,
            ),
            child: Text(_isDownloading ? 'Downloading...' : 'Update'),
          ),
      ],
    );
  }
}

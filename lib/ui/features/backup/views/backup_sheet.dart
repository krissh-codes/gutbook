import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/data/services/backup_service.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';
import 'package:gutbook/ui/features/doctor/services/android_downloads_saver.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class BackupSheet extends StatefulWidget {
  const BackupSheet({
    super.key,
    required this.repository,
    this.jsonPicker,
  });

  final DiaryRepository repository;
  final Future<String?> Function()? jsonPicker;

  static Future<void> show(
    BuildContext context, {
    required DiaryRepository repository,
    Future<String?> Function()? jsonPicker,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 340),
        reverseDuration: Duration(milliseconds: 250),
      ),
      builder: (_) => BackupSheet(
        repository: repository,
        jsonPicker: jsonPicker,
      ),
    );
  }

  @override
  State<BackupSheet> createState() => _BackupSheetState();
}

class _BackupSheetState extends State<BackupSheet> {
  bool _isBusy = false;
  String? _statusMessage;
  bool _isError = false;

  String get _defaultFileName {
    final todayKey = DateKey.fromDate(DateTime.now());
    return 'gutbook_backup_$todayKey.json';
  }

  Future<void> _saveToDownloads() async {
    setState(() {
      _isBusy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final payload = await widget.repository.exportBackup();
      final jsonBytes = Uint8List.fromList(utf8.encode(payload.toPrettyJson()));
      final saved = await AndroidDownloadsSaver.saveFile(
        fileName: _defaultFileName,
        mimeType: 'application/json',
        bytes: jsonBytes,
      );
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Exported ${payload.meals.length} meals & ${payload.waterLogs.length} water days to ${saved.displayLocation}';
        _isError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Could not export backup: $e';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _shareBackup() async {
    setState(() {
      _isBusy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final payload = await widget.repository.exportBackup();
      final tempDir = await getTemporaryDirectory();
      final tempFile = File(p.join(tempDir.path, _defaultFileName));
      await tempFile.writeAsString(payload.toPrettyJson(), flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(tempFile.path, mimeType: 'application/json')],
          subject: 'GutBook Backup (${DateKey.fromDate(DateTime.now())})',
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Could not share backup: $e';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _importFromFile() async {
    setState(() {
      _isBusy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final picker = widget.jsonPicker ?? AndroidDownloadsSaver.pickBackupJson;
      final rawJson = await picker();
      if (rawJson == null || !mounted) {
        return;
      }

      final payload = BackupPayload.parse(rawJson);
      final mode = await _askImportMode(payload);
      if (mode == null || !mounted) return;

      final summary = await widget.repository.importBackup(payload, mode: mode);
      if (!mounted) return;

      final skippedNote = summary.skippedMeals > 0
          ? ' (${summary.skippedMeals} already present)'
          : '';
      setState(() {
        _statusMessage =
            'Imported ${summary.importedMeals} meals and ${summary.importedWaterDays} water days$skippedNote.';
        _isError = false;
      });
    } on BackupFormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = e.message;
        _isError = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Could not import backup: $e';
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<BackupImportMode?> _askImportMode(BackupPayload payload) {
    return showDialog<BackupImportMode>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.canvas,
        title: const Text('Restore GutBook backup?'),
        content: Text(
          'Found ${payload.meals.length} meals and ${payload.waterLogs.length} water days.\n\n'
          '• Merge adds missing entries and keeps your existing logs.\n'
          '• Replace clears current device logs and restores this file.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(BackupImportMode.replace),
            style: TextButton.styleFrom(foregroundColor: AppColors.alertRed),
            child: const Text('Replace all'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(BackupImportMode.merge),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.breakfastYellow,
              foregroundColor: AppColors.ink,
            ),
            child: const Text('Merge'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 16, 0),
            child: Row(
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: AppColors.ink, size: 28),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Backup & restore', style: textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text(
                    'Export your entire diary as a portable JSON file or restore one onto this phone.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.mutedInk,
                    ),
                  ),
                  const SizedBox(height: 20),
                  NeoCard(
                    color: AppColors.breakfastYellow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Export diary', style: textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          'Includes all meals, foods, portions, feelings, notes, and water logs.',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: NeoPillButton(
                                color: AppColors.surface,
                                selected: true,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                onTap: _isBusy ? null : _shareBackup,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.ios_share_outlined,
                                      size: 18,
                                      color: AppColors.ink,
                                    ),
                                    const SizedBox(width: 6),
                                    Text('Share', style: textTheme.labelLarge),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: NeoPillButton(
                                color: AppColors.coral,
                                selected: true,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                onTap: _isBusy ? null : _saveToDownloads,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.download_outlined,
                                      size: 19,
                                      color: AppColors.ink,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Save JSON',
                                      style: textTheme.labelLarge,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  NeoCard(
                    color: AppColors.lunchMint,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Import backup', style: textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          'Pick a GutBook .json file to merge with or replace your diary.',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: NeoPillButton(
                            color: AppColors.surface,
                            selected: true,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            onTap: _isBusy ? null : _importFromFile,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.upload_file_outlined,
                                  size: 19,
                                  color: AppColors.ink,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Choose backup file',
                                  style: textTheme.labelLarge,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 16),
                    NeoCard(
                      color: _isError
                          ? const Color(0xFFFCD0C7)
                          : AppColors.surface,
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _isError
                                ? Icons.error_outline
                                : Icons.check_circle_outline,
                            size: 20,
                            color: _isError ? AppColors.alertRed : AppColors.ink,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _statusMessage!,
                              style: textTheme.bodyMedium?.copyWith(
                                color: _isError
                                    ? AppColors.alertRed
                                    : AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

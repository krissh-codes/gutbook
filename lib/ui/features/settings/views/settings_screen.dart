import 'package:flutter/material.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';
import 'package:gutbook/ui/features/settings/view_models/settings_view_model.dart';
import 'package:gutbook/ui/features/settings/views/backup_restore_section.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.repository,
    this.onSyncReminders,
    this.jsonPicker,
  });

  final DiaryRepository repository;
  final ReminderSyncCallback? onSyncReminders;
  final Future<String?> Function()? jsonPicker;

  static Future<void> open(
    BuildContext context, {
    required DiaryRepository repository,
    ReminderSyncCallback? onSyncReminders,
    Future<String?> Function()? jsonPicker,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          repository: repository,
          onSyncReminders: onSyncReminders,
          jsonPicker: jsonPicker,
        ),
      ),
    );
  }

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final SettingsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = SettingsViewModel(
      repository: widget.repository,
      onSyncReminders: widget.onSyncReminders,
    )..load();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _openReminderEditor({NotificationSlot? slot}) async {
    final result = await showDialog<_ReminderEditorResult>(
      context: context,
      builder: (_) => _ReminderEditorDialog(existing: slot),
    );
    if (result == null) return;

    if (result.deleted && slot != null) {
      await _viewModel.deleteSlot(slot.id);
      return;
    }

    await _viewModel.saveSlot(
      id: slot?.id,
      hour: result.time.hour,
      minute: result.time.minute,
      title: result.title,
      body: result.body,
      enabled: slot?.enabled ?? true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 20, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back,
                      color: AppColors.ink,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text('Settings', style: textTheme.headlineMedium),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Daily reminders',
                            style: textTheme.titleLarge,
                          ),
                        ),
                        NeoPillButton(
                          key: const Key('add_reminder_button'),
                          color: AppColors.breakfastYellow,
                          selected: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          shadowOffset: const Offset(2, 2.5),
                          onTap: () => _openReminderEditor(),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.add,
                                size: 17,
                                color: AppColors.ink,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Add',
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
                    const SizedBox(height: 4),
                    Text(
                      'Tap any reminder to change its time or message, or toggle it off.',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    ListenableBuilder(
                      listenable: _viewModel,
                      builder: (context, _) {
                        if (_viewModel.isLoading) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (_viewModel.slots.isEmpty) {
                          return DashedBorderCard(
                            onTap: () => _openReminderEditor(),
                            child: Text(
                              'No daily reminders scheduled. Tap + Add to create one.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.mutedInk,
                              ),
                            ),
                          );
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            NeoCard(
                              color: AppColors.surface,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: Column(
                                children: [
                                  for (var i = 0;
                                      i < _viewModel.slots.length;
                                      i++) ...[
                                    _ReminderSlotRow(
                                      slot: _viewModel.slots[i],
                                      onTap: () => _openReminderEditor(
                                        slot: _viewModel.slots[i],
                                      ),
                                      onToggle: (value) =>
                                          _viewModel.toggleSlot(
                                        _viewModel.slots[i],
                                        value,
                                      ),
                                    ),
                                    if (i < _viewModel.slots.length - 1)
                                      Divider(
                                        height: 1,
                                        color: AppColors.mutedBorder
                                            .withValues(alpha: 0.45),
                                      ),
                                  ],
                                ],
                              ),
                            ),
                            if (_viewModel.syncWarning != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _viewModel.syncWarning!,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.alertRed,
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 26),
                    BackupRestoreSection(
                      repository: widget.repository,
                      jsonPicker: widget.jsonPicker,
                    ),
                    const SizedBox(height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.lock_outline,
                            size: 16,
                            color: AppColors.mutedInk,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '100% offline. Meals, water logs, and reminder schedules stay on this phone.',
                            style: textTheme.bodySmall?.copyWith(height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderSlotRow extends StatelessWidget {
  const _ReminderSlotRow({
    required this.slot,
    required this.onTap,
    required this.onToggle,
  });

  final NotificationSlot slot;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final formattedTime = DateKey.formatTimeLower(
      DateTime(2026, 1, 1, slot.hour, slot.minute),
    );

    return InkWell(
      key: Key('reminder_row_${slot.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: slot.enabled
                    ? AppColors.breakfastYellow
                    : AppColors.canvas,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: slot.enabled ? AppColors.ink : AppColors.mutedBorder,
                  width: 1.4,
                ),
              ),
              child: Text(
                formattedTime,
                style: textTheme.bodySmall?.copyWith(
                  color: slot.enabled ? AppColors.ink : AppColors.mutedInk,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slot.title,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: slot.enabled ? AppColors.ink : AppColors.mutedInk,
                    ),
                  ),
                  Text(
                    slot.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Switch.adaptive(
              key: Key('reminder_switch_${slot.id}'),
              value: slot.enabled,
              activeThumbColor: AppColors.ink,
              activeTrackColor: AppColors.lunchMint,
              onChanged: onToggle,
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderEditorResult {
  const _ReminderEditorResult({
    required this.time,
    required this.title,
    required this.body,
    this.deleted = false,
  });

  final TimeOfDay time;
  final String title;
  final String body;
  final bool deleted;
}

class _ReminderEditorDialog extends StatefulWidget {
  const _ReminderEditorDialog({this.existing});

  final NotificationSlot? existing;

  @override
  State<_ReminderEditorDialog> createState() => _ReminderEditorDialogState();
}

class _ReminderEditorDialogState extends State<_ReminderEditorDialog> {
  late TimeOfDay _time;
  late TextEditingController _titleController;
  late TextEditingController _bodyController;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _time = existing != null
        ? TimeOfDay(hour: existing.hour, minute: existing.minute)
        : const TimeOfDay(hour: 16, minute: 0);
    _titleController = TextEditingController(
      text: existing?.title ?? 'Diary check-in',
    );
    _bodyController = TextEditingController(
      text: existing?.body ?? 'Time to log what you ate or drank.',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
    );
    if (picked != null && mounted) {
      setState(() => _time = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final formatted = DateKey.formatTimeLower(
      DateTime(2026, 1, 1, _time.hour, _time.minute),
    );

    return AlertDialog(
      backgroundColor: AppColors.canvas,
      title: Text(
        widget.existing == null ? 'Add reminder' : 'Edit reminder',
        style: textTheme.titleLarge,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NeoPillButton(
              key: const Key('reminder_time_picker_button'),
              color: AppColors.breakfastYellow,
              selected: true,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              onTap: _pickTime,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.access_time, size: 18, color: AppColors.ink),
                  const SizedBox(width: 8),
                  Text(
                    formatted,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _titleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: AppColors.surface,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bodyController,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Message',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: AppColors.surface,
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.existing != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(
              _ReminderEditorResult(
                time: _time,
                title: _titleController.text,
                body: _bodyController.text,
                deleted: true,
              ),
            ),
            style: TextButton.styleFrom(foregroundColor: AppColors.alertRed),
            child: const Text('Delete'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            _ReminderEditorResult(
              time: _time,
              title: _titleController.text,
              body: _bodyController.text,
            ),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.coral,
            foregroundColor: AppColors.ink,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

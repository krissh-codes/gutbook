import 'package:flutter/material.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/data/services/update_service.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/widgets/diary_icons.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';
import 'package:gutbook/ui/core/widgets/water_target_dialog.dart';
import 'package:gutbook/ui/features/settings/view_models/settings_view_model.dart';
import 'package:gutbook/ui/features/settings/views/app_update_section.dart';
import 'package:gutbook/ui/features/settings/views/backup_restore_section.dart';

class YouScreen extends StatefulWidget {
  const YouScreen({
    super.key,
    required this.repository,
    this.viewModel,
    this.onSyncReminders,
    this.jsonPicker,
    this.updateService,
  });

  final DiaryRepository repository;
  final SettingsViewModel? viewModel;
  final ReminderSyncCallback? onSyncReminders;
  final Future<String?> Function()? jsonPicker;
  final UpdateService? updateService;

  @override
  State<YouScreen> createState() => _YouScreenState();
}

class _YouScreenState extends State<YouScreen> {
  late final SettingsViewModel _viewModel;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    if (widget.viewModel != null) {
      _viewModel = widget.viewModel!;
      _ownsViewModel = false;
    } else {
      _viewModel = SettingsViewModel(
        repository: widget.repository,
        onSyncReminders: widget.onSyncReminders,
      )..load();
      _ownsViewModel = true;
    }
  }

  @override
  void dispose() {
    if (_ownsViewModel) {
      _viewModel.dispose();
    }
    super.dispose();
  }

  Future<void> _openProfileEditor(UserProfile current) async {
    final updated = await showDialog<UserProfile>(
      context: context,
      builder: (_) => _UserProfileDialog(initial: current),
    );
    if (updated == null) return;
    await _viewModel.saveUserProfile(updated);
  }

  Future<void> _openWaterTargetEditor(int currentTarget) async {
    final updated = await showWaterTargetDialog(
      context,
      initialTarget: currentTarget,
    );
    if (updated == null) return;
    await _viewModel.setWaterTarget(updated);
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

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You', style: textTheme.headlineLarge),
            const SizedBox(height: 16),
            ListenableBuilder(
              listenable: _viewModel,
              builder: (context, _) {
                final profile = _viewModel.userProfile;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Your details',
                            style: textTheme.titleLarge,
                          ),
                        ),
                        NeoPillButton(
                          key: const Key('edit_profile_button'),
                          color: AppColors.surface,
                          selected: true,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          shadowOffset: const Offset(2, 2.5),
                          onTap: () => _openProfileEditor(profile),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: AppColors.ink,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Edit',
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
                    const SizedBox(height: 10),
                    _UserDetailsCard(
                      profile: profile,
                      onTap: () => _openProfileEditor(profile),
                    ),
                    const SizedBox(height: 16),
                    _WaterGoalCard(
                      targetGlasses: profile.waterTarget,
                      onTap: () => _openWaterTargetEditor(profile.waterTarget),
                    ),
                    const SizedBox(height: 26),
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
                    if (_viewModel.isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_viewModel.slots.isEmpty)
                      DashedBorderCard(
                        onTap: () => _openReminderEditor(),
                        child: Text(
                          'No daily reminders scheduled. Tap + Add to create one.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.mutedInk,
                          ),
                        ),
                      )
                    else
                      Column(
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
                                    onToggle: (value) => _viewModel.toggleSlot(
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
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 26),
            BackupRestoreSection(
              repository: widget.repository,
              jsonPicker: widget.jsonPicker,
            ),
            const SizedBox(height: 26),
            AppUpdateSection(
              updateService: widget.updateService,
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
                    '100% offline. Your details, meals, water logs, and reminders stay on this phone.',
                    style: textTheme.bodySmall?.copyWith(height: 1.4),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WaterGoalCard extends StatelessWidget {
  const _WaterGoalCard({
    required this.targetGlasses,
    required this.onTap,
  });

  final int targetGlasses;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return NeoCard(
      key: const Key('you_water_goal_card'),
      color: AppColors.waterBlue,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 1.5),
            ),
            child: const Center(
              child: WaterGlassIcon(
                filled: true,
                width: 16,
                height: 22,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily water goal',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$targetGlasses ${targetGlasses == 1 ? 'glass' : 'glasses'} a day',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.ink.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right,
            color: AppColors.ink,
          ),
        ],
      ),
    );
  }
}

class _UserDetailsCard extends StatelessWidget {
  const _UserDetailsCard({
    required this.profile,
    required this.onTap,
  });

  final UserProfile profile;
  final VoidCallback onTap;

  String? _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return null;
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasName = profile.name.trim().isNotEmpty;
    final hasAge = profile.age.trim().isNotEmpty;
    final hasNotes = profile.notes.trim().isNotEmpty;
    final initials = _initials(profile.name);

    return NeoCard(
      key: const Key('user_details_card'),
      color: AppColors.surface,
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.breakfastYellow,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 1.6),
            ),
            child: Center(
              child: initials != null
                  ? Text(
                      initials,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    )
                  : const Icon(
                      Icons.person_outline,
                      size: 24,
                      color: AppColors.ink,
                    ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        hasName ? profile.name.trim() : 'Add your name',
                        style: textTheme.titleMedium?.copyWith(
                          color: hasName ? AppColors.ink : AppColors.mutedInk,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (hasAge) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.canvas,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppColors.ink,
                            width: 1.2,
                          ),
                        ),
                        child: Text(
                          'Age ${profile.age.trim()}',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  hasNotes
                      ? profile.notes.trim()
                      : 'Add dietary notes, sensitivities, or gut goals.',
                  style: textTheme.bodySmall?.copyWith(
                    color: hasNotes ? AppColors.ink : AppColors.mutedInk,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserProfileDialog extends StatefulWidget {
  const _UserProfileDialog({required this.initial});

  final UserProfile initial;

  @override
  State<_UserProfileDialog> createState() => _UserProfileDialogState();
}

class _UserProfileDialogState extends State<_UserProfileDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _ageController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initial.name);
    _ageController = TextEditingController(text: widget.initial.age);
    _notesController = TextEditingController(text: widget.initial.notes);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      backgroundColor: AppColors.canvas,
      title: Text('Your details', style: textTheme.titleLarge),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('profile_name_field'),
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: AppColors.surface,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('profile_age_field'),
              controller: _ageController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Age (optional)',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: AppColors.surface,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('profile_notes_field'),
              controller: _notesController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Dietary & gut notes (optional)',
                hintText: 'e.g. Lactose sensitive, IBS-D, low FODMAP',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: AppColors.surface,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('save_profile_button'),
          onPressed: () => Navigator.of(context).pop(
            widget.initial.copyWith(
              name: _nameController.text,
              age: _ageController.text,
              notes: _notesController.text,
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

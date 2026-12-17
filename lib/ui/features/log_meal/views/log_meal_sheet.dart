import 'package:flutter/material.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/widgets/diary_icons.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';

enum LogEntryMode {
  meal,
  feeling,
}

class LogMealSheet extends StatefulWidget {
  const LogMealSheet({
    super.key,
    required this.repository,
    this.initialMode = LogEntryMode.meal,
    this.initialMealType,
    this.initialDate,
    this.existingMeal,
    this.existingFeeling,
    this.nowProvider,
  });

  final DiaryRepository repository;
  final LogEntryMode initialMode;
  final MealType? initialMealType;
  final DateTime? initialDate;
  final MealEntry? existingMeal;
  final FeelingEntry? existingFeeling;
  final DateTime Function()? nowProvider;

  static Future<void> show(
    BuildContext context, {
    required DiaryRepository repository,
    LogEntryMode initialMode = LogEntryMode.meal,
    MealType? initialMealType,
    DateTime? initialDate,
    MealEntry? existingMeal,
    FeelingEntry? existingFeeling,
    DateTime Function()? nowProvider,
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
      builder: (_) => LogMealSheet(
        repository: repository,
        initialMode: initialMode,
        initialMealType: initialMealType,
        initialDate: initialDate,
        existingMeal: existingMeal,
        existingFeeling: existingFeeling,
        nowProvider: nowProvider,
      ),
    );
  }

  @override
  State<LogMealSheet> createState() => _LogMealSheetState();
}

class _FoodRowControllers {
  _FoodRowControllers({String name = '', String portion = ''})
      : nameController = TextEditingController(text: name),
        portionController = TextEditingController(text: portion),
        nameFocus = FocusNode();

  final TextEditingController nameController;
  final TextEditingController portionController;
  final FocusNode nameFocus;

  void dispose() {
    nameController.dispose();
    portionController.dispose();
    nameFocus.dispose();
  }
}

class _LogMealSheetState extends State<LogMealSheet> {
  late LogEntryMode _mode;
  late MealType _selectedMealType;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  FeelingType? _selectedFeeling;
  int? _editingMealId;
  int? _editingFeelingId;
  bool _isSaving = false;
  bool _hasCustomTime = false;

  final List<_FoodRowControllers> _foodRows = [];
  late final TextEditingController _notesController;
  List<FoodItemDraft> _recentSuggestions = const [];
  List<NotificationSlot> _notificationSlots = const [];

  DateTime _now() => (widget.nowProvider ?? DateTime.now)();

  bool get _isEditing => _editingMealId != null || _editingFeelingId != null;

  @override
  void initState() {
    super.initState();
    final existingMeal = widget.existingMeal;
    final existingFeeling = widget.existingFeeling;
    final now = _now();

    if (existingFeeling != null) {
      _mode = LogEntryMode.feeling;
      _editingFeelingId = existingFeeling.id;
      _selectedMealType = _guessMealTypeForTime(existingFeeling.loggedAt);
      _selectedDate = DateKey.parse(existingFeeling.dateKey);
      _selectedTime = TimeOfDay.fromDateTime(existingFeeling.loggedAt);
      _selectedFeeling = existingFeeling.feeling;
      _notesController = TextEditingController(text: existingFeeling.notes ?? '');
      _foodRows.add(_FoodRowControllers());
    } else if (existingMeal != null) {
      _mode = LogEntryMode.meal;
      _editingMealId = existingMeal.id;
      _selectedMealType = existingMeal.mealType;
      _selectedDate = DateKey.parse(existingMeal.dateKey);
      _selectedTime = TimeOfDay.fromDateTime(existingMeal.loggedAt);
      _selectedFeeling = existingMeal.feeling;
      _notesController = TextEditingController(text: existingMeal.notes ?? '');
      if (existingMeal.foods.isEmpty) {
        _foodRows.add(_FoodRowControllers());
      } else {
        for (final food in existingMeal.foods) {
          _foodRows.add(
            _FoodRowControllers(name: food.name, portion: food.portion),
          );
        }
      }
    } else {
      _mode = widget.initialMode;
      _selectedDate = widget.initialDate ?? DateTime(now.year, now.month, now.day);
      _selectedMealType = widget.initialMealType ?? _guessMealTypeForTime(now);
      _selectedTime = _mode == LogEntryMode.meal
          ? _defaultTimeForMealType(_selectedMealType)
          : TimeOfDay.fromDateTime(now);
      _notesController = TextEditingController();
      _foodRows.add(_FoodRowControllers());
      if (_mode == LogEntryMode.meal && widget.initialMealType == null) {
        _selectFirstUnloggedSlotIfNeeded();
      }
    }

    _loadNotificationSlots();
    _loadSuggestions();
  }

  TimeOfDay _defaultTimeForMealType(MealType mealType) {
    final targetSlotId = switch (mealType) {
      MealType.breakfast => 101,
      MealType.lunch => 103,
      MealType.snack => 104,
      MealType.dinner => 105,
    };

    for (final slot in _notificationSlots) {
      if (slot.id == targetSlotId) {
        return TimeOfDay(hour: slot.hour, minute: slot.minute);
      }
    }

    for (final slot in _notificationSlots) {
      if (slot.title.toLowerCase().contains(mealType.key)) {
        return TimeOfDay(hour: slot.hour, minute: slot.minute);
      }
    }

    return switch (mealType) {
      MealType.breakfast => const TimeOfDay(hour: 10, minute: 0),
      MealType.lunch => const TimeOfDay(hour: 14, minute: 0),
      MealType.snack => const TimeOfDay(hour: 18, minute: 0),
      MealType.dinner => const TimeOfDay(hour: 22, minute: 0),
    };
  }

  Future<void> _loadNotificationSlots() async {
    final slots = await widget.repository.getNotificationSlots();
    if (!mounted) return;
    setState(() {
      _notificationSlots = slots;
      if (!_isEditing && !_hasCustomTime && _mode == LogEntryMode.meal) {
        _selectedTime = _defaultTimeForMealType(_selectedMealType);
      }
    });
  }

  MealType _guessMealTypeForTime(DateTime dt) {
    final hour = dt.hour;
    if (hour >= 5 && hour < 11) return MealType.breakfast;
    if (hour >= 12 && hour < 15) return MealType.lunch;
    if (hour >= 19 && hour < 23) return MealType.dinner;
    return MealType.snack;
  }

  Future<void> _loadSuggestions() async {
    final list = await widget.repository.getRecentFoodSuggestions();
    if (!mounted) return;
    setState(() {
      _recentSuggestions = list;
    });
  }

  Future<void> _selectFirstUnloggedSlotIfNeeded() async {
    if (_selectedMealType == MealType.snack) return;
    final diary = await widget.repository.getDayDiary(
      DateKey.fromDate(_selectedDate),
    );
    if (!mounted) return;
    if (diary.singleMealForType(_selectedMealType) == null) return;

    setState(() {
      _selectedMealType = MealType.snack;
      if (!_isEditing && !_hasCustomTime && _mode == LogEntryMode.meal) {
        _selectedTime = _defaultTimeForMealType(_selectedMealType);
      }
    });
  }

  @override
  void dispose() {
    for (final row in _foodRows) {
      row.dispose();
    }
    _notesController.dispose();
    super.dispose();
  }

  void _addFoodRow() {
    final row = _FoodRowControllers();
    setState(() {
      _foodRows.add(row);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) row.nameFocus.requestFocus();
    });
  }

  void _removeFoodRow(int index) {
    if (_foodRows.length == 1) {
      _foodRows[0].nameController.clear();
      _foodRows[0].portionController.clear();
      return;
    }
    setState(() {
      final removed = _foodRows.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _pickDate() async {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(today) ? today : _selectedDate,
      firstDate: DateTime(2020),
      lastDate: today,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = picked;
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedTime = picked;
      _hasCustomTime = true;
    });
  }

  Future<void> _save() async {
    final dateKey = DateKey.fromDate(_selectedDate);
    final loggedAt = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    if (_mode == LogEntryMode.feeling) {
      final feeling = _selectedFeeling;
      if (feeling == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Select how you feel before saving.'),
          ),
        );
        return;
      }

      setState(() => _isSaving = true);
      try {
        await widget.repository.saveFeeling(
          dateKey: dateKey,
          loggedAt: loggedAt,
          feeling: feeling,
          notes: _notesController.text,
          existingFeelingId: _editingFeelingId,
        );
        if (mounted) Navigator.of(context).pop();
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
      return;
    }

    final drafts = _foodRows
        .map(
          (r) => FoodItemDraft(
            name: r.nameController.text.trim(),
            portion: r.portionController.text.trim(),
          ),
        )
        .where((d) => d.name.isNotEmpty)
        .toList();

    if (drafts.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one food before saving.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await widget.repository.saveMeal(
        dateKey: dateKey,
        mealType: _selectedMealType,
        loggedAt: loggedAt,
        foods: drafts,
        feeling: _selectedFeeling,
        notes: _notesController.text,
        existingMealId: _editingMealId,
      );
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _confirmDelete() async {
    final mealId = _editingMealId;
    final feelingId = _editingFeelingId;
    if (mealId == null && feelingId == null) return;

    final isFeeling = feelingId != null;
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.canvas,
        title: Text(isFeeling ? 'Remove this check-in?' : 'Remove this meal?'),
        content: Text(
          isFeeling
              ? 'This will remove this feeling check-in from ${DateKey.formatHeaderChip(_selectedDate)}.'
              : 'This will remove ${_selectedMealType.label} from ${DateKey.formatHeaderChip(_selectedDate)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.alertRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (shouldDelete == true) {
      if (feelingId != null) {
        await widget.repository.deleteFeeling(feelingId);
      } else if (mealId != null) {
        await widget.repository.deleteMeal(mealId);
      }
      if (mounted) Navigator.of(context).pop();
    }
  }

  String _formatSelectedDate() {
    final now = _now();
    final todayKey = DateKey.fromDate(now);
    final selectedKey = DateKey.fromDate(_selectedDate);
    final short = DateKey.formatDayMonthShort(_selectedDate);
    if (selectedKey == todayKey) {
      return 'Today, $short';
    }
    return DateKey.formatHeaderChip(_selectedDate);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final selectedDateTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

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
                const Spacer(),
                if (_isEditing)
                  TextButton.icon(
                    onPressed: _confirmDelete,
                    icon: const Icon(
                      Icons.delete_outline,
                      color: AppColors.alertRed,
                      size: 20,
                    ),
                    label: const Text(
                      'Delete',
                      style: TextStyle(
                        color: AppColors.alertRed,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
                  if (!_isEditing) ...[
                    Row(
                      children: [
                        Expanded(
                          child: NeoPillButton(
                            key: const Key('mode_meal_button'),
                            color: _mode == LogEntryMode.meal
                                ? AppColors.breakfastYellow
                                : AppColors.surface,
                            selected: _mode == LogEntryMode.meal,
                            shadowOffset: _mode == LogEntryMode.meal
                                ? const Offset(2, 2.5)
                                : Offset.zero,
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            onTap: () => setState(() {
                              _mode = LogEntryMode.meal;
                              if (!_isEditing && !_hasCustomTime) {
                                _selectedTime = _defaultTimeForMealType(
                                  _selectedMealType,
                                );
                              }
                            }),
                            child: Center(
                              child: Text(
                                'Meal',
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: _mode == LogEntryMode.meal
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: NeoPillButton(
                            key: const Key('mode_feeling_button'),
                            color: _mode == LogEntryMode.feeling
                                ? AppColors.breakfastYellow
                                : AppColors.surface,
                            selected: _mode == LogEntryMode.feeling,
                            shadowOffset: _mode == LogEntryMode.feeling
                                ? const Offset(2, 2.5)
                                : Offset.zero,
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            onTap: () => setState(() {
                              _mode = LogEntryMode.feeling;
                              if (!_isEditing && !_hasCustomTime) {
                                _selectedTime = TimeOfDay.fromDateTime(_now());
                              }
                            }),
                            child: Center(
                              child: Text(
                                'How you feel',
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: _mode == LogEntryMode.feeling
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  Text(
                    _mode == LogEntryMode.feeling
                        ? 'How do you feel?'
                        : 'What did you eat?',
                    style: textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 16),
                  if (_mode == LogEntryMode.meal) ...[
                    Text(
                      'Meal',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.mutedInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: MealType.values.map((type) {
                        final isSelected = type == _selectedMealType;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: type == MealType.dinner ? 0 : 8,
                            ),
                            child: _MealTypeTile(
                              mealType: type,
                              selected: isSelected,
                              onTap: () {
                                setState(() {
                                  _selectedMealType = type;
                                  if (!_isEditing && !_hasCustomTime) {
                                    _selectedTime = _defaultTimeForMealType(type);
                                  }
                                });
                              },
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: NeoPillButton(
                          color: AppColors.surface,
                          selected: true,
                          shadowOffset: Offset.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          onTap: _pickDate,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 17,
                                color: AppColors.ink,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _formatSelectedDate(),
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: NeoPillButton(
                          color: AppColors.surface,
                          selected: true,
                          shadowOffset: Offset.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          onTap: _pickTime,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.access_time,
                                size: 18,
                                color: AppColors.ink,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                DateKey.formatTimeLower(selectedDateTime),
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_mode == LogEntryMode.meal) ...[
                    const SizedBox(height: 20),
                    Text(
                      'Foods',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.mutedInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < _foodRows.length; i++) ...[
                      _FoodInputRow(
                        controllers: _foodRows[i],
                        suggestions: _recentSuggestions,
                        onRemove: () => _removeFoodRow(i),
                      ),
                      const SizedBox(height: 10),
                    ],
                    DashedBorderCard(
                      borderRadius: 999,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                      onTap: _addFoodRow,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.add, size: 19, color: AppColors.ink),
                          const SizedBox(width: 6),
                          Text(
                            'Add another food',
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    _mode == LogEntryMode.feeling
                        ? 'How are you feeling?'
                        : 'How did you feel after?',
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.mutedInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 10,
                    children: FeelingType.values.map((feeling) {
                      final isSelected = _selectedFeeling == feeling;
                      return NeoPillButton(
                        selected: isSelected,
                        color: isSelected
                            ? AppColors.breakfastYellow
                            : AppColors.surface,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 9,
                        ),
                        shadowOffset: const Offset(2, 2.5),
                        onTap: () {
                          setState(() {
                            _selectedFeeling = isSelected ? null : feeling;
                          });
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FeelingFaceIcon(feeling: feeling, size: 19),
                            const SizedBox(width: 7),
                            Text(
                              feeling.label,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.ink, width: 1.8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: TextField(
                      controller: _notesController,
                      minLines: 1,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      style: textTheme.bodyMedium,
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: _mode == LogEntryMode.feeling
                            ? 'Any notes? e.g. mild bloating after walk'
                            : 'Any notes? e.g. ate late',
                        hintStyle: textTheme.bodyMedium?.copyWith(
                          color: AppColors.mutedInk.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: NeoPillButton(
                      color: AppColors.coral,
                      selected: true,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      onTap: _isSaving ? null : _save,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.check,
                            size: 20,
                            color: AppColors.ink,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isSaving ? 'Saving...' : 'Save to diary',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MealTypeTile extends StatelessWidget {
  const _MealTypeTile({
    required this.mealType,
    required this.selected,
    required this.onTap,
  });

  final MealType mealType;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: selected ? AppColors.forMealType(mealType) : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? AppColors.ink : AppColors.mutedBorder,
          width: selected ? 1.8 : 1.4,
        ),
        boxShadow: selected
            ? const [
                BoxShadow(
                  color: AppColors.ink,
                  offset: Offset(2, 3),
                  blurRadius: 0,
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MealTypeIcon(mealType: mealType, size: 24),
                const SizedBox(height: 6),
                Text(
                  mealType.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.ink,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FoodInputRow extends StatelessWidget {
  const _FoodInputRow({
    required this.controllers,
    required this.suggestions,
    required this.onRemove,
  });

  final _FoodRowControllers controllers;
  final List<FoodItemDraft> suggestions;
  final VoidCallback onRemove;

  Iterable<FoodItemDraft> _buildOptions(TextEditingValue textEditingValue) {
    final query = textEditingValue.text.trim().toLowerCase();
    if (query.isEmpty || suggestions.isEmpty) {
      return const Iterable<FoodItemDraft>.empty();
    }
    final prefixMatches = <FoodItemDraft>[];
    final substringMatches = <FoodItemDraft>[];
    for (final item in suggestions) {
      final lower = item.name.toLowerCase();
      if (lower.startsWith(query)) {
        prefixMatches.add(item);
      } else if (lower.contains(query)) {
        substringMatches.add(item);
      }
    }
    return [...prefixMatches, ...substringMatches];
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.ink, width: 1.8),
      ),
      padding: const EdgeInsets.only(left: 16, right: 4),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return RawAutocomplete<FoodItemDraft>(
                  textEditingController: controllers.nameController,
                  focusNode: controllers.nameFocus,
                  displayStringForOption: (option) => option.name,
                  optionsBuilder: _buildOptions,
                  onSelected: (selection) {
                    if (controllers.portionController.text.trim().isEmpty &&
                        selection.portion.isNotEmpty) {
                      controllers.portionController.text = selection.portion;
                    }
                  },
                  fieldViewBuilder: (
                    context,
                    textEditingController,
                    focusNode,
                    onFieldSubmitted,
                  ) {
                    return TextField(
                      controller: textEditingController,
                      focusNode: focusNode,
                      textCapitalization: TextCapitalization.sentences,
                      style: textTheme.bodyLarge,
                      onSubmitted: (_) => onFieldSubmitted(),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Chapati',
                        hintStyle: textTheme.bodyMedium?.copyWith(
                          color: AppColors.mutedBorder,
                        ),
                      ),
                    );
                  },
                  optionsViewBuilder: (context, onSelected, options) {
                    final optionList = options.toList();
                    return Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        color: Colors.transparent,
                        child: Container(
                          width: constraints.maxWidth,
                          margin: const EdgeInsets.only(top: 6),
                          constraints: const BoxConstraints(maxHeight: 200),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.ink, width: 1.8),
                            boxShadow: const [
                              BoxShadow(
                                color: AppColors.ink,
                                offset: Offset(2, 3),
                                blurRadius: 0,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: ListView.separated(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              shrinkWrap: true,
                              itemCount: optionList.length,
                              separatorBuilder: (_, _) => const Divider(
                                height: 1,
                                thickness: 1,
                                color: Color(0xFFEEE6DC),
                              ),
                              itemBuilder: (context, index) {
                                final option = optionList[index];
                                final highlight =
                                    AutocompleteHighlightedOption.of(context) ==
                                        index;
                                return InkWell(
                                  onTap: () => onSelected(option),
                                  child: Container(
                                    color: highlight
                                        ? AppColors.canvas
                                        : Colors.transparent,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            option.name,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                textTheme.bodyMedium?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.ink,
                                            ),
                                          ),
                                        ),
                                        if (option.portion.isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            option.portion,
                                            style:
                                                textTheme.bodySmall?.copyWith(
                                              color: AppColors.mutedInk,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Container(
            width: 1.2,
            height: 24,
            color: const Color(0xFFDCD3C8),
            margin: const EdgeInsets.symmetric(horizontal: 10),
          ),
          Expanded(
            flex: 2,
            child: TextField(
              controller: controllers.portionController,
              style: textTheme.bodyMedium?.copyWith(color: AppColors.mutedInk),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: '1 bowl',
                hintStyle: textTheme.bodyMedium?.copyWith(
                  color: AppColors.mutedBorder,
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.close, size: 19, color: AppColors.ink),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

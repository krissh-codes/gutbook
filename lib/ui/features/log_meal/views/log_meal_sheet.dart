import 'package:flutter/material.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/widgets/diary_icons.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';

class LogMealSheet extends StatefulWidget {
  const LogMealSheet({
    super.key,
    required this.repository,
    this.initialMealType,
    this.initialDate,
    this.existingMeal,
    this.nowProvider,
  });

  final DiaryRepository repository;
  final MealType? initialMealType;
  final DateTime? initialDate;
  final MealEntry? existingMeal;
  final DateTime Function()? nowProvider;

  static Future<void> show(
    BuildContext context, {
    required DiaryRepository repository,
    MealType? initialMealType,
    DateTime? initialDate,
    MealEntry? existingMeal,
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
        initialMealType: initialMealType,
        initialDate: initialDate,
        existingMeal: existingMeal,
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
  late MealType _selectedMealType;
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  FeelingType? _selectedFeeling;
  int? _editingMealId;
  bool _isSaving = false;

  final List<_FoodRowControllers> _foodRows = [];
  late final TextEditingController _notesController;
  List<FoodItemDraft> _recentSuggestions = const [];

  DateTime _now() => (widget.nowProvider ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    final existing = widget.existingMeal;
    final now = _now();

    if (existing != null) {
      _editingMealId = existing.id;
      _selectedMealType = existing.mealType;
      _selectedDate = DateKey.parse(existing.dateKey);
      _selectedTime = TimeOfDay.fromDateTime(existing.loggedAt);
      _selectedFeeling = existing.feeling;
      _notesController = TextEditingController(text: existing.notes ?? '');
      if (existing.foods.isEmpty) {
        _foodRows.add(_FoodRowControllers());
      } else {
        for (final food in existing.foods) {
          _foodRows.add(
            _FoodRowControllers(name: food.name, portion: food.portion),
          );
        }
      }
    } else {
      _selectedDate = widget.initialDate ?? DateTime(now.year, now.month, now.day);
      _selectedMealType = widget.initialMealType ?? _guessMealTypeForTime(now);
      _selectedTime = TimeOfDay.fromDateTime(now);
      _notesController = TextEditingController();
      _foodRows.add(_FoodRowControllers());
      if (widget.initialMealType == null) {
        _selectFirstUnloggedSlotIfNeeded();
      }
    }

    _loadSuggestions();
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

  void _applySuggestion(FoodItemDraft suggestion) {
    final emptyIndex = _foodRows.indexWhere(
      (r) => r.nameController.text.trim().isEmpty,
    );
    if (emptyIndex != -1) {
      setState(() {
        _foodRows[emptyIndex].nameController.text = suggestion.name;
        _foodRows[emptyIndex].portionController.text = suggestion.portion;
      });
    } else {
      setState(() {
        _foodRows.add(
          _FoodRowControllers(
            name: suggestion.name,
            portion: suggestion.portion,
          ),
        );
      });
    }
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
    });
  }

  Future<void> _save() async {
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
      final dateKey = DateKey.fromDate(_selectedDate);
      final loggedAt = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );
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
    if (mealId == null) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.canvas,
        title: const Text('Remove this meal?'),
        content: Text(
          'This will remove ${_selectedMealType.label} from ${DateKey.formatHeaderChip(_selectedDate)}.',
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
      await widget.repository.deleteMeal(mealId);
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
                if (_editingMealId != null)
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
                  Text('What did you eat?', style: textTheme.headlineMedium),
                  const SizedBox(height: 16),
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
                              });
                            },
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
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
                  if (_recentSuggestions.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 34,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _recentSuggestions.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final s = _recentSuggestions[index];
                          final label = s.portion.isEmpty
                              ? s.name
                              : '${s.name} · ${s.portion}';
                          return ActionChip(
                            label: Text(
                              label,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.ink,
                              ),
                            ),
                            backgroundColor: AppColors.surface,
                            side: const BorderSide(color: AppColors.mutedBorder),
                            shape: const StadiumBorder(),
                            onPressed: () => _applySuggestion(s),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(
                    'How did you feel after?',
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
                        hintText: 'Any notes? e.g. ate late',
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
    required this.onRemove,
  });

  final _FoodRowControllers controllers;
  final VoidCallback onRemove;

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
            child: TextField(
              controller: controllers.nameController,
              focusNode: controllers.nameFocus,
              textCapitalization: TextCapitalization.sentences,
              style: textTheme.bodyLarge,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Chapati',
                hintStyle: textTheme.bodyMedium?.copyWith(
                  color: AppColors.mutedBorder,
                ),
              ),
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

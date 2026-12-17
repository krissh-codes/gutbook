import 'package:flutter/material.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/features/doctor/view_models/doctor_view_model.dart';
import 'package:gutbook/ui/features/doctor/views/doctor_screen.dart';
import 'package:gutbook/ui/features/history/view_models/history_view_model.dart';
import 'package:gutbook/ui/features/history/views/history_screen.dart';
import 'package:gutbook/ui/features/log_meal/views/log_meal_sheet.dart';
import 'package:gutbook/ui/features/settings/view_models/settings_view_model.dart';
import 'package:gutbook/ui/features/today/view_models/today_view_model.dart';
import 'package:gutbook/ui/features/today/views/today_screen.dart';
import 'package:gutbook/ui/features/you/views/you_screen.dart';

class GutBookShell extends StatefulWidget {
  const GutBookShell({
    super.key,
    required this.repository,
    this.nowProvider,
    this.onSyncReminders,
  });

  final DiaryRepository repository;
  final DateTime Function()? nowProvider;
  final ReminderSyncCallback? onSyncReminders;

  @override
  State<GutBookShell> createState() => _GutBookShellState();
}

class _GutBookShellState extends State<GutBookShell> {
  int _currentTab = 0;
  late final PageController _pageController;
  late final TodayViewModel _todayVm;
  late final HistoryViewModel _historyVm;
  late final DoctorViewModel _doctorVm;
  late final SettingsViewModel _youVm;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _todayVm = TodayViewModel(
      repository: widget.repository,
      nowProvider: widget.nowProvider,
    )..load();
    _historyVm = HistoryViewModel(
      repository: widget.repository,
      nowProvider: widget.nowProvider,
    )..load();
    _doctorVm = DoctorViewModel(
      repository: widget.repository,
      nowProvider: widget.nowProvider,
    )..load();
    _youVm = SettingsViewModel(
      repository: widget.repository,
      onSyncReminders: widget.onSyncReminders,
    )..load();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _todayVm.dispose();
    _historyVm.dispose();
    _doctorVm.dispose();
    _youVm.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == _currentTab) return;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  void _openAddMeal({
    MealType? mealType,
    DateTime? date,
    MealEntry? existingMeal,
  }) {
    LogMealSheet.show(
      context,
      repository: widget.repository,
      initialMealType: mealType,
      initialDate: date,
      existingMeal: existingMeal,
      nowProvider: widget.nowProvider,
    );
  }

  void _openExport() {
    DoctorScreen.open(context, viewModel: _doctorVm);
  }

  double get _currentPageValue {
    if (_pageController.hasClients &&
        _pageController.position.hasContentDimensions) {
      return (_pageController.page ?? _currentTab.toDouble()).clamp(0.0, 2.0);
    }
    return _currentTab.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: PageView(
        key: const Key('tab_page_view'),
        controller: _pageController,
        physics: const PageScrollPhysics(parent: BouncingScrollPhysics()),
        onPageChanged: (index) {
          if (_currentTab != index) {
            setState(() => _currentTab = index);
          }
        },
        children: [
          TodayScreen(
            viewModel: _todayVm,
            onAddMealForType: (type) => _openAddMeal(
              mealType: type,
              date: _todayVm.today,
            ),
            onEditMeal: (meal) => _openAddMeal(existingMeal: meal),
          ),
          HistoryScreen(
            viewModel: _historyVm,
            onEditMeal: (meal) => _openAddMeal(existingMeal: meal),
            onAddMealForDate: (date) => _openAddMeal(date: date),
            onOpenExport: _openExport,
          ),
          YouScreen(
            repository: widget.repository,
            viewModel: _youVm,
            onSyncReminders: widget.onSyncReminders,
          ),
        ],
      ),
      bottomNavigationBar: ColoredBox(
        color: AppColors.canvas,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: AnimatedBuilder(
              animation: _pageController,
              builder: (context, _) {
                return _FloatingBottomBar(
                  pageOffset: _currentPageValue,
                  onSelectTab: _selectTab,
                  onTapAdd: () {
                    final initialDate = _currentTab == 1
                        ? DateTime.parse(_historyVm.selectedDateKey)
                        : _todayVm.today;
                    _openAddMeal(date: initialDate);
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingBottomBar extends StatelessWidget {
  const _FloatingBottomBar({
    required this.pageOffset,
    required this.onSelectTab,
    required this.onTapAdd,
  });

  final double pageOffset;
  final void Function(int index) onSelectTab;
  final VoidCallback onTapAdd;

  static const double _centerSlotWidth = 66;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(38),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.2),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = (constraints.maxWidth - _centerSlotWidth) / 3;
          final double pillLeft;
          if (pageOffset <= 1.0) {
            pillLeft = tabWidth * pageOffset;
          } else {
            pillLeft = tabWidth + (tabWidth + _centerSlotWidth) * (pageOffset - 1.0);
          }

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                key: const Key('nav_active_pill'),
                left: pillLeft,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.breakfastYellow,
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
              ),
              Row(
                children: [
                  SizedBox(
                    width: tabWidth,
                    child: _NavTabButton(
                      icon: Icons.menu_book_outlined,
                      label: 'Today',
                      activeFactor: (1.0 - pageOffset).clamp(0.0, 1.0),
                      onTap: () => onSelectTab(0),
                    ),
                  ),
                  SizedBox(
                    width: tabWidth,
                    child: _NavTabButton(
                      icon: Icons.calendar_today_outlined,
                      label: 'History',
                      activeFactor: (1.0 - (pageOffset - 1.0).abs()).clamp(0.0, 1.0),
                      onTap: () => onSelectTab(1),
                    ),
                  ),
                  SizedBox(
                    width: _centerSlotWidth,
                    child: Center(
                      child: _AnimatedAddButton(onTap: onTapAdd),
                    ),
                  ),
                  SizedBox(
                    width: tabWidth,
                    child: _NavTabButton(
                      icon: Icons.person_outline,
                      label: 'You',
                      activeFactor: (pageOffset - 1.0).clamp(0.0, 1.0),
                      onTap: () => onSelectTab(2),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AnimatedAddButton extends StatefulWidget {
  const _AnimatedAddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_AnimatedAddButton> createState() => _AnimatedAddButtonState();
}

class _AnimatedAddButtonState extends State<_AnimatedAddButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutBack,
        child: SizedBox(
          width: 54,
          height: 54,
          child: Material(
            color: AppColors.coral,
            shape: const CircleBorder(
              side: BorderSide(color: AppColors.surface, width: 2.2),
            ),
            child: InkWell(
              key: const Key('nav_add_button'),
              onTap: widget.onTap,
              customBorder: const CircleBorder(),
              child: const Center(
                child: Icon(Icons.add, size: 28, color: AppColors.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabButton extends StatelessWidget {
  const _NavTabButton({
    required this.icon,
    required this.label,
    required this.activeFactor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final double activeFactor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final resolvedColor = Color.lerp(
      AppColors.surface,
      AppColors.ink,
      activeFactor,
    )!;
    final scale = 0.96 + (0.09 * activeFactor);
    final selected = activeFactor >= 0.5;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        splashColor: AppColors.breakfastYellow.withValues(alpha: 0.16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          child: Transform.scale(
            scale: scale,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 21, color: resolvedColor),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Fredoka',
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: resolvedColor,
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

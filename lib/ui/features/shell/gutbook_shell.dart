import 'package:flutter/material.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/features/doctor/view_models/doctor_view_model.dart';
import 'package:gutbook/ui/features/doctor/views/doctor_screen.dart';
import 'package:gutbook/ui/features/history/view_models/history_view_model.dart';
import 'package:gutbook/ui/features/history/views/history_screen.dart';
import 'package:gutbook/ui/features/log_meal/views/log_meal_sheet.dart';
import 'package:gutbook/ui/features/today/view_models/today_view_model.dart';
import 'package:gutbook/ui/features/today/views/today_screen.dart';

class GutBookShell extends StatefulWidget {
  const GutBookShell({
    super.key,
    required this.repository,
    this.nowProvider,
  });

  final DiaryRepository repository;
  final DateTime Function()? nowProvider;

  @override
  State<GutBookShell> createState() => _GutBookShellState();
}

class _GutBookShellState extends State<GutBookShell> {
  int _currentTab = 0;
  late final TodayViewModel _todayVm;
  late final HistoryViewModel _historyVm;
  late final DoctorViewModel _doctorVm;

  @override
  void initState() {
    super.initState();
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
  }

  @override
  void dispose() {
    _todayVm.dispose();
    _historyVm.dispose();
    _doctorVm.dispose();
    super.dispose();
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Stack(
        children: [
          IndexedStack(
            index: _currentTab,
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
              ),
              DoctorScreen(viewModel: _doctorVm),
            ],
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 14 + MediaQuery.paddingOf(context).bottom,
            child: _FloatingBottomBar(
              currentTab: _currentTab,
              onSelectTab: (index) => setState(() => _currentTab = index),
              onTapAdd: () {
                final initialDate = _currentTab == 1
                    ? DateTime.parse(_historyVm.selectedDateKey)
                    : _todayVm.today;
                _openAddMeal(date: initialDate);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingBottomBar extends StatelessWidget {
  const _FloatingBottomBar({
    required this.currentTab,
    required this.onSelectTab,
    required this.onTapAdd,
  });

  final int currentTab;
  final void Function(int index) onSelectTab;
  final VoidCallback onTapAdd;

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
      child: Row(
        children: [
          Expanded(
            child: _NavTabButton(
              icon: Icons.menu_book_outlined,
              label: 'Today',
              selected: currentTab == 0,
              onTap: () => onSelectTab(0),
            ),
          ),
          Expanded(
            child: _NavTabButton(
              icon: Icons.calendar_today_outlined,
              label: 'History',
              selected: currentTab == 1,
              onTap: () => onSelectTab(1),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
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
                  onTap: onTapAdd,
                  customBorder: const CircleBorder(),
                  child: const Center(
                    child: Icon(Icons.add, size: 28, color: AppColors.ink),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _NavTabButton(
              icon: Icons.ios_share_outlined,
              label: 'Doctor',
              selected: currentTab == 2,
              onTap: () => onSelectTab(2),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTabButton extends StatelessWidget {
  const _NavTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.ink : AppColors.surface;

    return Material(
      color: selected ? AppColors.breakfastYellow : Colors.transparent,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 21, color: fg),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

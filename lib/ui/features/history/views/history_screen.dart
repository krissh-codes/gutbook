import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';
import 'package:gutbook/ui/features/history/view_models/history_view_model.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    super.key,
    required this.viewModel,
    required this.onEditMeal,
    required this.onEditFeeling,
    required this.onAddMealForDate,
    required this.onOpenExport,
  });

  final HistoryViewModel viewModel;
  final void Function(MealEntry meal) onEditMeal;
  final void Function(FeelingEntry feeling) onEditFeeling;
  final void Function(DateTime date) onAddMealForDate;
  final VoidCallback onOpenExport;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final textTheme = Theme.of(context).textTheme;
        final selectedDate = DateKey.parse(viewModel.selectedDateKey);
        final dayDiary = viewModel.selectedDayDiary;

        return SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('History', style: textTheme.headlineLarge),
                    ),
                    NeoPillButton(
                      key: const Key('history_export_button'),
                      color: AppColors.surface,
                      selected: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      shadowOffset: const Offset(2, 2.5),
                      onTap: onOpenExport,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.ios_share_outlined,
                            size: 16,
                            color: AppColors.ink,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Export',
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
                const SizedBox(height: 16),
                _CalendarCard(viewModel: viewModel),
                const SizedBox(height: 18),
                _DaySummaryCard(
                  date: selectedDate,
                  diary: dayDiary,
                  onEditMeal: onEditMeal,
                  onEditFeeling: onEditFeeling,
                  onAddMeal: () => onAddMealForDate(selectedDate),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({required this.viewModel});

  final HistoryViewModel viewModel;

  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final month = viewModel.focusedMonth;
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final firstWeekdayOffset = (month.weekday - 1) % 7;

    return NeoCard(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                DateKey.formatMonthYear(month),
                style: textTheme.titleLarge,
              ),
              const Spacer(),
              NeoCircleButton(
                size: 36,
                color: AppColors.surface,
                onTap: viewModel.previousMonth,
                child: const Icon(
                  Icons.chevron_left,
                  size: 20,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(width: 8),
              NeoCircleButton(
                size: 36,
                color: AppColors.surface,
                enabled: viewModel.canGoToNextMonth,
                onTap: viewModel.nextMonth,
                child: Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: viewModel.canGoToNextMonth
                      ? AppColors.ink
                      : AppColors.mutedBorder,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: _weekdays.map((day) {
              return Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: firstWeekdayOffset + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 6,
            ),
            itemBuilder: (context, index) {
              if (index < firstWeekdayOffset) {
                return const SizedBox.shrink();
              }
              final dayNum = index - firstWeekdayOffset + 1;
              final date = DateTime(month.year, month.month, dayNum);
              final key = DateKey.fromDate(date);
              final isSelected = key == viewModel.selectedDateKey;
              final isToday = key == viewModel.todayKey;
              final isLogged = viewModel.loggedDateKeys.contains(key);
              final isMissed = viewModel.isMissedDay(key);
              final isFuture = date.isAfter(viewModel.todayDate);

              return _CalendarDayCell(
                day: dayNum,
                isSelected: isSelected,
                isToday: isToday,
                isLogged: isLogged,
                isMissed: isMissed,
                isFuture: isFuture,
                onTap: isFuture ? null : () => viewModel.selectDate(date),
              );
            },
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 15,
                height: 15,
                decoration: BoxDecoration(
                  color: AppColors.lunchMint,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.ink, width: 1.3),
                ),
              ),
              const SizedBox(width: 7),
              Text('Logged', style: textTheme.bodySmall),
              const SizedBox(width: 20),
              SizedBox(
                width: 15,
                height: 15,
                child: CustomPaint(
                  painter: _DashedCirclePainter(
                    color: AppColors.mutedInk,
                    strokeWidth: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Text('Missed', style: textTheme.bodySmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.day,
    required this.isSelected,
    required this.isToday,
    required this.isLogged,
    required this.isMissed,
    required this.isFuture,
    required this.onTap,
  });

  final int day;
  final bool isSelected;
  final bool isToday;
  final bool isLogged;
  final bool isMissed;
  final bool isFuture;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Color? fillColor;
    Border? border;
    Color textColor = AppColors.ink;

    if (isSelected) {
      fillColor = AppColors.ink;
      textColor = AppColors.surface;
      if (isToday) {
        border = Border.all(color: AppColors.breakfastYellow, width: 2.2);
      }
    } else if (isToday) {
      fillColor = AppColors.breakfastYellow;
      border = Border.all(color: AppColors.ink, width: 1.8);
    } else if (isLogged) {
      fillColor = AppColors.lunchMint;
    } else if (isFuture) {
      textColor = AppColors.mutedInk.withValues(alpha: 0.7);
    }

    Widget content = Container(
      decoration: BoxDecoration(
        color: fillColor,
        shape: BoxShape.circle,
        border: border,
      ),
      child: Center(
        child: Text(
          '$day',
          style: textTheme.bodyMedium?.copyWith(
            color: textColor,
            fontWeight: (isSelected || isToday || isLogged || isMissed)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
    );

    if (!isSelected && !isToday && isMissed) {
      content = CustomPaint(
        painter: _DashedCirclePainter(
          color: AppColors.ink,
          strokeWidth: 1.5,
        ),
        child: content,
      );
    }

    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: content,
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter({
    required this.color,
    required this.strokeWidth,
  });

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: math.min(size.width, size.height) / 2 - strokeWidth,
    );
    const dashCount = 12;
    const sweep = (2 * math.pi) / dashCount;
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(rect, i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCirclePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

class _DaySummaryCard extends StatelessWidget {
  const _DaySummaryCard({
    required this.date,
    required this.diary,
    required this.onEditMeal,
    required this.onEditFeeling,
    required this.onAddMeal,
  });

  final DateTime date;
  final DayDiary? diary;
  final void Function(MealEntry meal) onEditMeal;
  final void Function(FeelingEntry feeling) onEditFeeling;
  final VoidCallback onAddMeal;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final meals = diary?.orderedMeals ?? const <MealEntry>[];
    final feelings = diary?.orderedFeelings ?? const <FeelingEntry>[];
    final waterGlasses = diary?.waterLog.glasses ?? 0;
    final target = diary?.waterLog.targetGlasses ?? WaterLog.defaultTarget;
    final hasAnyData =
        meals.isNotEmpty || feelings.isNotEmpty || waterGlasses > 0;

    return NeoCard(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateKey.formatFullDay(date),
                  style: textTheme.titleLarge,
                ),
              ),
              TextButton.icon(
                onPressed: onAddMeal,
                icon: const Icon(Icons.add, size: 17, color: AppColors.ink),
                label: Text(
                  'Log',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!hasAnyData)
            Text(
              'Nothing logged on this day yet.',
              style: textTheme.bodyMedium?.copyWith(color: AppColors.mutedInk),
            )
          else ...[
            for (final meal in meals) ...[
              InkWell(
                onTap: () => onEditMeal(meal),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: AppColors.forMealType(meal.mealType),
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.ink, width: 1.3),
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
                                Text(
                                  meal.mealType == MealType.snack
                                      ? '${meal.mealType.label} (${DateKey.formatTimeLower(meal.loggedAt)})'
                                      : meal.mealType.label,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.mutedInk,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (meal.feeling != null) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    '· ${meal.feeling!.label}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: meal.feeling!.isDiscomfort
                                          ? AppColors.alertRed
                                          : AppColors.mutedInk,
                                      fontWeight: meal.feeling!.isDiscomfort
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              meal.summaryFoods,
                              style: textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            for (final entry in feelings) ...[
              InkWell(
                onTap: () => onEditFeeling(entry),
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: entry.feeling.isDiscomfort
                                ? AppColors.coral
                                : AppColors.breakfastYellow,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.ink, width: 1.3),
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
                                Text(
                                  'How you feel (${DateKey.formatTimeLower(entry.loggedAt)})',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.mutedInk,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '· ${entry.feeling.label}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: entry.feeling.isDiscomfort
                                        ? AppColors.alertRed
                                        : AppColors.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            if (entry.notes != null &&
                                entry.notes!.trim().isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                '"${entry.notes!.trim()}"',
                                style: textTheme.bodyMedium?.copyWith(
                                  fontStyle: FontStyle.italic,
                                  color: AppColors.mutedInk,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (waterGlasses > 0) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: AppColors.waterBlue,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.ink, width: 1.3),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Water',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.mutedInk,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$waterGlasses of $target glasses',
                          style: textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

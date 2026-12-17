import 'package:flutter/material.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/widgets/diary_icons.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';
import 'package:gutbook/ui/features/today/view_models/today_view_model.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({
    super.key,
    required this.viewModel,
    required this.onAddMealForType,
    required this.onEditMeal,
    required this.onAddFeeling,
    required this.onEditFeeling,
  });

  final TodayViewModel viewModel;
  final void Function(MealType mealType) onAddMealForType;
  final void Function(MealEntry meal) onEditMeal;
  final VoidCallback onAddFeeling;
  final void Function(FeelingEntry feeling) onEditFeeling;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final diary = viewModel.diary;
        final textTheme = Theme.of(context).textTheme;

        return SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: AppColors.ink,
                              width: 1.4,
                            ),
                          ),
                          child: Text(
                            DateKey.formatHeaderChip(viewModel.today),
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text('Today', style: textTheme.headlineLarge),
                      ],
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: NeoPillButton(
                        color: AppColors.breakfastYellow,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shadowOffset: const Offset(2, 3),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const StreakFlameIcon(size: 17),
                            const SizedBox(width: 6),
                            Text(
                              '${viewModel.streak}-day streak',
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _WaterCard(
                  glasses: diary?.waterLog.glasses ?? 0,
                  targetGlasses:
                      diary?.waterLog.targetGlasses ?? WaterLog.defaultTarget,
                  onDecrement: viewModel.decrementWater,
                  onIncrement: viewModel.incrementWater,
                  onTapGlass: (index) {
                    final current = diary?.waterLog.glasses ?? 0;
                    final tappedCount = index + 1;
                    viewModel.setWaterGlasses(
                      current == tappedCount ? index : tappedCount,
                    );
                  },
                ),
                const SizedBox(height: 16),
                for (final type in MealType.values) ...[
                  if ((diary?.mealsForType(type) ?? const <MealEntry>[]).isNotEmpty) ...[
                    for (final meal in diary!.mealsForType(type)) ...[
                      _LoggedMealCard(
                        meal: meal,
                        onTap: () => onEditMeal(meal),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (type == MealType.snack) ...[
                      _AddAnotherSnackCard(
                        onTap: () => onAddMealForType(MealType.snack),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ] else ...[
                    _UnloggedMealCard(
                      mealType: type,
                      onTap: () => onAddMealForType(type),
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
                if ((diary?.orderedFeelings ?? const <FeelingEntry>[]).isNotEmpty) ...[
                  for (final entry in diary!.orderedFeelings) ...[
                    _LoggedFeelingCard(
                      entry: entry,
                      onTap: () => onEditFeeling(entry),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _AddFeelingCard(onTap: onAddFeeling),
                  const SizedBox(height: 16),
                ] else ...[
                  _EmptyFeelingCard(onTap: onAddFeeling),
                  const SizedBox(height: 16),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WaterCard extends StatelessWidget {
  const _WaterCard({
    required this.glasses,
    required this.targetGlasses,
    required this.onDecrement,
    required this.onIncrement,
    required this.onTapGlass,
  });

  final int glasses;
  final int targetGlasses;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final void Function(int index) onTapGlass;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return NeoCard(
      color: AppColors.waterBlue,
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Water', style: textTheme.titleLarge),
              const SizedBox(width: 10),
              Text(
                '$glasses of $targetGlasses glasses',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.ink.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(targetGlasses, (index) {
                    return GestureDetector(
                      onTap: () => onTapGlass(index),
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 1,
                          vertical: 2,
                        ),
                        child: WaterGlassIcon(
                          filled: index < glasses,
                          width: 18,
                          height: 25,
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(width: 10),
              NeoCircleButton(
                key: const Key('water_decrement_button'),
                size: 40,
                color: AppColors.surface,
                enabled: glasses > 0,
                onTap: onDecrement,
                child: Icon(
                  Icons.remove,
                  size: 20,
                  color: glasses > 0 ? AppColors.ink : AppColors.mutedBorder,
                ),
              ),
              const SizedBox(width: 10),
              NeoCircleButton(
                key: const Key('water_increment_button'),
                size: 40,
                color: AppColors.coral,
                onTap: onIncrement,
                child: const Icon(
                  Icons.add,
                  size: 20,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoggedMealCard extends StatelessWidget {
  const _LoggedMealCard({
    required this.meal,
    required this.onTap,
  });

  final MealEntry meal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final feeling = meal.feeling;

    return NeoCard(
      color: AppColors.forMealType(meal.mealType),
      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(meal.mealType.label, style: textTheme.titleLarge),
              const SizedBox(width: 10),
              Text(
                DateKey.formatTimeLower(meal.loggedAt),
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.ink.withValues(alpha: 0.72),
                ),
              ),
              const Spacer(),
              if (feeling != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FeelingFaceIcon(feeling: feeling, size: 17),
                      const SizedBox(width: 6),
                      Text(
                        feeling.label,
                        style: textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: feeling.isDiscomfort
                              ? FontWeight.w700
                              : FontWeight.w600,
                          color: feeling.isDiscomfort
                              ? AppColors.alertRed
                              : AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (meal.foods.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: meal.foods.map((food) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.ink, width: 1.4),
                  ),
                  child: Text(
                    food.displayLabel,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      fontSize: 13.5,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          if (meal.notes != null && meal.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              '"${meal.notes!.trim()}"',
              style: textTheme.bodyMedium?.copyWith(
                fontStyle: FontStyle.italic,
                color: AppColors.ink.withValues(alpha: 0.72),
                fontSize: 13.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _UnloggedMealCard extends StatelessWidget {
  const _UnloggedMealCard({
    required this.mealType,
    required this.onTap,
  });

  final MealType mealType;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      width: double.infinity,
      child: DashedBorderCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(mealType.label, style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              mealType == MealType.snack
                  ? 'Nothing yet. Tap + for snacks or random foods.'
                  : 'Nothing yet. Tap + when you eat.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.mutedInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddAnotherSnackCard extends StatelessWidget {
  const _AddAnotherSnackCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      width: double.infinity,
      child: DashedBorderCard(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        onTap: onTap,
        child: Row(
          children: [
            const Icon(Icons.add, size: 19, color: AppColors.mutedInk),
            const SizedBox(width: 8),
            Text(
              'Add another snack or random food',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.mutedInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoggedFeelingCard extends StatelessWidget {
  const _LoggedFeelingCard({
    required this.entry,
    required this.onTap,
  });

  final FeelingEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final feeling = entry.feeling;

    return NeoCard(
      color: feeling.isDiscomfort
          ? const Color(0xFFFFE5DF)
          : AppColors.surface,
      padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('How you feel', style: textTheme.titleMedium),
              const SizedBox(width: 10),
              Text(
                DateKey.formatTimeLower(entry.loggedAt),
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.ink.withValues(alpha: 0.72),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: feeling.isDiscomfort
                      ? AppColors.surface
                      : AppColors.breakfastYellow,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.ink, width: 1.2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FeelingFaceIcon(feeling: feeling, size: 17),
                    const SizedBox(width: 6),
                    Text(
                      feeling.label,
                      style: textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: feeling.isDiscomfort
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: feeling.isDiscomfort
                            ? AppColors.alertRed
                            : AppColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (entry.notes != null && entry.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '"${entry.notes!.trim()}"',
              style: textTheme.bodyMedium?.copyWith(
                fontStyle: FontStyle.italic,
                color: AppColors.ink.withValues(alpha: 0.72),
                fontSize: 13.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyFeelingCard extends StatelessWidget {
  const _EmptyFeelingCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      width: double.infinity,
      child: DashedBorderCard(
        key: const Key('today_log_feeling_card'),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('How you feel', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Nothing yet. Tap to log how you feel anytime.',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.mutedInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddFeelingCard extends StatelessWidget {
  const _AddFeelingCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      width: double.infinity,
      child: DashedBorderCard(
        key: const Key('today_add_feeling_card'),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        onTap: onTap,
        child: Row(
          children: [
            const Icon(Icons.add, size: 19, color: AppColors.mutedInk),
            const SizedBox(width: 8),
            Text(
              'Log how you feel again',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.mutedInk,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

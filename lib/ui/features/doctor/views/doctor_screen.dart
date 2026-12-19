import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';
import 'package:gutbook/ui/features/doctor/services/android_downloads_saver.dart';
import 'package:gutbook/ui/features/doctor/services/doctor_pdf_builder.dart';
import 'package:gutbook/ui/features/doctor/view_models/doctor_view_model.dart';
import 'package:share_plus/share_plus.dart';

class DoctorScreen extends StatelessWidget {
  const DoctorScreen({
    super.key,
    required this.viewModel,
  });

  final DoctorViewModel viewModel;

  static Future<void> open(
    BuildContext context, {
    required DoctorViewModel viewModel,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => DoctorScreen(viewModel: viewModel),
      ),
    );
  }

  Future<void> _sharePdf(BuildContext context, DoctorReportData report) async {
    viewModel.setExporting(true);
    try {
      final bytes = await DoctorPdfBuilder.build(report);
      final fileName = _buildFileName(report);
      final shareFile = await AndroidDownloadsSaver.createShareFile(
        fileName: fileName,
        mimeType: 'application/pdf',
        bytes: bytes,
      );

      await SharePlus.instance.share(
        ShareParams(
          files: [shareFile],
          subject: 'GutBook Food Diary (${report.rangeLabel})',
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not share PDF: $e')),
        );
      }
    } finally {
      viewModel.setExporting(false);
    }
  }

  Future<void> _savePdf(BuildContext context, DoctorReportData report) async {
    viewModel.setExporting(true);
    try {
      final bytes = await DoctorPdfBuilder.build(report);
      final fileName = _buildFileName(report);
      final saved = await AndroidDownloadsSaver.savePdf(
        fileName: fileName,
        bytes: bytes,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved to ${saved.displayLocation}'),
          action: kIsWeb
              ? null
              : SnackBarAction(
                  label: 'Open',
                  onPressed: () {
                    AndroidDownloadsSaver.openSavedPdf(saved);
                  },
                ),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save PDF: $e')),
        );
      }
    } finally {
      viewModel.setExporting(false);
    }
  }

  String _buildFileName(DoctorReportData report) {
    final endKey = DateKey.fromDate(report.endDate);
    return 'GutBook_${report.lookbackDays}d_$endKey.pdf';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final textTheme = Theme.of(context).textTheme;
        final report = viewModel.report;

        return Scaffold(
          backgroundColor: AppColors.canvas,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 36,
                          minHeight: 36,
                        ),
                        icon: const Icon(
                          Icons.arrow_back,
                          color: AppColors.ink,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Show your doctor',
                          style: textTheme.headlineMedium,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 16),
                Text(
                  'How far back?',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.mutedInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [7, 14, 30].map((days) {
                    final selected = viewModel.lookbackDays == days;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: days == 30 ? 0 : 10),
                        child: NeoPillButton(
                          selected: selected,
                          color: selected
                              ? AppColors.breakfastYellow
                              : AppColors.surface,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          onTap: () => viewModel.setLookbackDays(days),
                          child: Center(
                            child: Text(
                              '$days days',
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Text(
                  'Include',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.mutedInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _IncludeChip(
                      label: 'Portions',
                      selected: viewModel.includePortions,
                      onTap: viewModel.togglePortions,
                    ),
                    _IncludeChip(
                      label: 'How I felt',
                      selected: viewModel.includeFeeling,
                      onTap: viewModel.toggleFeeling,
                    ),
                    _IncludeChip(
                      label: 'Water',
                      selected: viewModel.includeWater,
                      onTap: viewModel.toggleWater,
                    ),
                    _IncludeChip(
                      label: 'Notes',
                      selected: viewModel.includeNotes,
                      onTap: viewModel.toggleNotes,
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                if (report != null) _DoctorPaperPreview(report: report),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: NeoPillButton(
                        color: AppColors.surface,
                        selected: true,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        onTap: (report == null || viewModel.isExporting)
                            ? null
                            : () => _sharePdf(context, report),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.ios_share_outlined,
                              size: 19,
                              color: AppColors.ink,
                            ),
                            const SizedBox(width: 8),
                            Text('Share', style: textTheme.labelLarge),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: NeoPillButton(
                        color: AppColors.coral,
                        selected: true,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        onTap: (report == null || viewModel.isExporting)
                            ? null
                            : () => _savePdf(context, report),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.download_outlined,
                              size: 20,
                              color: AppColors.ink,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              viewModel.isExporting ? 'Saving...' : 'Save PDF',
                              style: textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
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
                        'Your diary lives only on this phone. Nothing leaves it until you tap Save or Share.',
                        style: textTheme.bodySmall?.copyWith(height: 1.4),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      },
    );
  }
}

class _IncludeChip extends StatelessWidget {
  const _IncludeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return NeoPillButton(
      selected: selected,
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      shadowOffset: const Offset(2, 2.5),
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              color: selected ? AppColors.checkMint : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.ink, width: 1.4),
            ),
            child: selected
                ? const Icon(Icons.check, size: 12, color: AppColors.ink)
                : null,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: textTheme.bodyMedium?.copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorPaperPreview extends StatelessWidget {
  const _DoctorPaperPreview({required this.report});

  final DoctorReportData report;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final previewSection =
        report.sections.isNotEmpty ? report.sections.first : null;
    final remainingDays =
        report.sections.length > 1 ? report.sections.length - 1 : 0;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Transform.rotate(
            angle: -0.012,
            child: NeoCard(
              color: AppColors.surface,
              borderRadius: 12,
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('My food diary', style: textTheme.titleLarge),
                  const SizedBox(height: 2),
                  Text(
                    '${report.rangeLabel} · ${report.loggedDaysCount} of ${report.lookbackDays} days logged',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  if (previewSection == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'Log a meal on Today or History to preview your diary summary here.',
                        style: textTheme.bodySmall,
                      ),
                    )
                  else ...[
                    _PreviewTableHeader(report: report),
                    const Divider(height: 10, color: AppColors.ink, thickness: 1),
                    _PreviewDayRows(
                      section: previewSection,
                      report: report,
                    ),
                  ],
                  if (report.includeWater &&
                      report.averageWaterGlasses != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Water: average ${_formatAvg(report.averageWaterGlasses!)} of ${report.waterTargetGlasses} glasses a day',
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.doctorBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (remainingDays > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      height: 1,
                      color: AppColors.mutedBorder.withValues(alpha: 0.6),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '+ $remainingDays earlier ${remainingDays == 1 ? 'day' : 'days'} in the full file',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          child: Container(
            width: 82,
            height: 22,
            decoration: BoxDecoration(
              color: AppColors.tapeYellow,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ],
    );
  }

  String _formatAvg(double value) {
    final rounded = value.toStringAsFixed(1);
    return rounded.endsWith('.0')
        ? rounded.substring(0, rounded.length - 2)
        : rounded;
  }
}

class _PreviewTableHeader extends StatelessWidget {
  const _PreviewTableHeader({required this.report});

  final DoctorReportData report;

  @override
  Widget build(BuildContext context) {
    const headerStyle = TextStyle(
      fontFamily: 'Fredoka',
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: AppColors.mutedInk,
    );

    return Row(
      children: [
        const Expanded(flex: 14, child: Text('Date', style: headerStyle)),
        const Expanded(flex: 18, child: Text('Meal', style: headerStyle)),
        const Expanded(flex: 26, child: Text('Food', style: headerStyle)),
        if (report.includePortions)
          const Expanded(flex: 16, child: Text('Portion', style: headerStyle)),
        if (report.includeFeeling)
          const Expanded(flex: 16, child: Text('Felt', style: headerStyle)),
      ],
    );
  }
}

class _PreviewDayRows extends StatelessWidget {
  const _PreviewDayRows({
    required this.section,
    required this.report,
  });

  final DoctorDaySection section;
  final DoctorReportData report;

  @override
  Widget build(BuildContext context) {
    final dateText = DateKey.formatDayMonthShort(section.date);
    final rows = <Widget>[];
    var isFirstDayRow = true;
    final hasMultipleSnacks =
        section.meals.where((m) => m.mealType == MealType.snack).length > 1;

    for (final meal in section.meals) {
      final mealLabel = (hasMultipleSnacks && meal.mealType == MealType.snack)
          ? '${meal.mealType.label}\n${DateKey.formatTimeLower(meal.loggedAt)}'
          : meal.mealType.label;
      final foods = meal.foods.isEmpty
          ? [const FoodItem(id: 0, name: '-', portion: '', sortOrder: 0)]
          : meal.foods;

      for (var i = 0; i < foods.length; i++) {
        final food = foods[i];
        final isFirstMealRow = i == 0;
        final feeling = isFirstMealRow ? meal.feeling : null;

        rows.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 14,
                  child: Text(
                    isFirstDayRow ? dateText : '',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Expanded(
                  flex: 18,
                  child: Text(
                    isFirstMealRow ? mealLabel : '',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.mutedInk,
                    ),
                  ),
                ),
                Expanded(
                  flex: 26,
                  child: Text(
                    food.name,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                if (report.includePortions)
                  Expanded(
                    flex: 16,
                    child: Text(
                      food.portion,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.mutedInk,
                      ),
                    ),
                  ),
                if (report.includeFeeling)
                  Expanded(
                    flex: 16,
                    child: Text(
                      feeling?.label ?? '',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: (feeling?.isDiscomfort ?? false)
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: (feeling?.isDiscomfort ?? false)
                            ? AppColors.alertRed
                            : AppColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        isFirstDayRow = false;
      }

      if (report.includeNotes &&
          meal.notes != null &&
          meal.notes!.trim().isNotEmpty) {
        rows.add(
          Padding(
            padding: const EdgeInsets.only(left: 24, bottom: 4),
            child: Text(
              '"${meal.notes!.trim()}"',
              style: const TextStyle(
                fontSize: 10.5,
                fontStyle: FontStyle.italic,
                color: AppColors.mutedInk,
              ),
            ),
          ),
        );
      }
    }

    if (report.includeFeeling) {
      for (final entry in section.feelings) {
        rows.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 14,
                  child: Text(
                    isFirstDayRow ? dateText : '',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                Expanded(
                  flex: 18,
                  child: Text(
                    'Check-in\n${DateKey.formatTimeLower(entry.loggedAt)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.mutedInk,
                    ),
                  ),
                ),
                const Expanded(
                  flex: 26,
                  child: Text(
                    '—',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.mutedInk,
                    ),
                  ),
                ),
                if (report.includePortions)
                  const Expanded(flex: 16, child: SizedBox.shrink()),
                Expanded(
                  flex: 16,
                  child: Text(
                    entry.feeling.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: entry.feeling.isDiscomfort
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: entry.feeling.isDiscomfort
                          ? AppColors.alertRed
                          : AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        isFirstDayRow = false;

        if (report.includeNotes &&
            entry.notes != null &&
            entry.notes!.trim().isNotEmpty) {
          rows.add(
            Padding(
              padding: const EdgeInsets.only(left: 24, bottom: 4),
              child: Text(
                '"${entry.notes!.trim()}"',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontStyle: FontStyle.italic,
                  color: AppColors.mutedInk,
                ),
              ),
            ),
          );
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows,
    );
  }
}

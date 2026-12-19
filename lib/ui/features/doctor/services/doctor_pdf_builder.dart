import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/features/doctor/view_models/doctor_view_model.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class DoctorPdfBuilder {
  DoctorPdfBuilder._();

  static Future<Uint8List> build(
    DoctorReportData report, {
    bool useBundledFonts = true,
  }) async {
    pw.ThemeData? theme;
    if (useBundledFonts) {
      final regularData = await rootBundle.load('assets/fonts/Fredoka-Regular.ttf');
      final boldData = await rootBundle.load('assets/fonts/Fredoka-Bold.ttf');
      final italicData = await rootBundle.load('assets/fonts/Nunito-Italic.ttf');
      theme = pw.ThemeData.withFont(
        base: pw.Font.ttf(regularData),
        bold: pw.Font.ttf(boldData),
        italic: pw.Font.ttf(italicData),
      );
    }

    final doc = pw.Document(
      title: 'GutBook Food Diary',
      author: 'GutBook',
      theme: theme,
    );

    const ink = PdfColor.fromInt(0xFF241B13);
    const muted = PdfColor.fromInt(0xFF6B5F52);
    const alertRed = PdfColor.fromInt(0xFFB94435);
    const waterBlue = PdfColor.fromInt(0xFF2F73B5);
    const dividerColor = PdfColor.fromInt(0xFFDAD0C4);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          final widgets = <pw.Widget>[
            pw.Text(
              'My food diary',
              style: pw.TextStyle(
                fontSize: 22,
                fontWeight: pw.FontWeight.bold,
                color: ink,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              '${report.rangeLabel} · ${report.loggedDaysCount} of ${report.lookbackDays} days logged',
              style: const pw.TextStyle(fontSize: 11, color: muted),
            ),
            if (report.includeWater && report.averageWaterGlasses != null) ...[
              pw.SizedBox(height: 6),
              pw.Text(
                'Water: average ${_formatAvg(report.averageWaterGlasses!)} of ${report.waterTargetGlasses} glasses a day',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: waterBlue,
                ),
              ),
            ],
            pw.SizedBox(height: 16),
          ];

          if (report.sections.isEmpty) {
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.all(16),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: dividerColor),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Text(
                  'No meals logged during this date range.',
                  style: const pw.TextStyle(fontSize: 11, color: muted),
                ),
              ),
            );
            return widgets;
          }

          final rows = <pw.TableRow>[
            pw.TableRow(
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: ink, width: 1.2),
                ),
              ),
              children: [
                _headerCell('Date', muted),
                _headerCell('Meal', muted),
                _headerCell('Food', muted),
                if (report.includePortions) _headerCell('Portion', muted),
                if (report.includeFeeling) _headerCell('Felt', muted),
                if (report.includeNotes) _headerCell('Notes', muted),
              ],
            ),
          ];

          for (final section in report.sections) {
            final dateLabel = DateKey.formatDayMonthShort(section.date);
            var isFirstRowOfDay = true;
            final hasMultipleSnacks =
                section.meals.where((m) => m.mealType == MealType.snack).length > 1;

            for (final meal in section.meals) {
              final mealLabel = (hasMultipleSnacks && meal.mealType == MealType.snack)
                  ? '${meal.mealType.label} (${DateKey.formatTimeLower(meal.loggedAt)})'
                  : meal.mealType.label;
              final foods = meal.foods.isEmpty
                  ? [const FoodItem(id: 0, name: '-', portion: '', sortOrder: 0)]
                  : meal.foods;

              for (var i = 0; i < foods.length; i++) {
                final food = foods[i];
                final isFirstFoodOfMeal = i == 0;
                final feeling = isFirstFoodOfMeal ? meal.feeling : null;
                final feelingColor =
                    feeling != null && feeling.isDiscomfort ? alertRed : ink;

                rows.add(
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      border: pw.Border(
                        top: isFirstRowOfDay
                            ? const pw.BorderSide(color: dividerColor, width: 0.7)
                            : pw.BorderSide.none,
                      ),
                    ),
                    children: [
                      _bodyCell(
                        isFirstRowOfDay ? dateLabel : '',
                        ink,
                        bold: isFirstRowOfDay,
                      ),
                      _bodyCell(
                        isFirstFoodOfMeal ? mealLabel : '',
                        muted,
                      ),
                      _bodyCell(food.name, ink),
                      if (report.includePortions)
                        _bodyCell(
                          food.portion.isEmpty ? '—' : food.portion,
                          muted,
                        ),
                      if (report.includeFeeling)
                        _bodyCell(
                          feeling?.label ?? '',
                          feelingColor,
                          bold: feeling?.isDiscomfort ?? false,
                        ),
                      if (report.includeNotes)
                        _bodyCell(
                          isFirstFoodOfMeal ? (meal.notes ?? '') : '',
                          muted,
                          italic: true,
                        ),
                    ],
                  ),
                );
                isFirstRowOfDay = false;
              }
            }

            if (report.includeFeeling) {
              for (final entry in section.feelings) {
                final feelingColor =
                    entry.feeling.isDiscomfort ? alertRed : ink;
                rows.add(
                  pw.TableRow(
                    decoration: pw.BoxDecoration(
                      border: pw.Border(
                        top: isFirstRowOfDay
                            ? const pw.BorderSide(color: dividerColor, width: 0.7)
                            : pw.BorderSide.none,
                      ),
                    ),
                    children: [
                      _bodyCell(
                        isFirstRowOfDay ? dateLabel : '',
                        ink,
                        bold: isFirstRowOfDay,
                      ),
                      _bodyCell(
                        'Check-in (${DateKey.formatTimeLower(entry.loggedAt)})',
                        muted,
                      ),
                      _bodyCell('—', muted),
                      if (report.includePortions) _bodyCell('', muted),
                      _bodyCell(
                        entry.feeling.label,
                        feelingColor,
                        bold: entry.feeling.isDiscomfort,
                      ),
                      if (report.includeNotes)
                        _bodyCell(
                          entry.notes ?? '',
                          muted,
                          italic: true,
                        ),
                    ],
                  ),
                );
                isFirstRowOfDay = false;
              }
            }

            if (report.includeWater && section.waterGlasses > 0) {
              rows.add(
                pw.TableRow(
                  children: [
                    _bodyCell('', ink),
                    _bodyCell('Water', waterBlue, bold: true),
                    _bodyCell(
                      '${section.waterGlasses} of ${section.waterTargetGlasses} glasses',
                      waterBlue,
                    ),
                    if (report.includePortions) _bodyCell('', muted),
                    if (report.includeFeeling) _bodyCell('', muted),
                    if (report.includeNotes) _bodyCell('', muted),
                  ],
                ),
              );
            }
          }

          final columnWidths = <int, pw.TableColumnWidth>{
            0: const pw.FlexColumnWidth(1.2),
            1: const pw.FlexColumnWidth(1.3),
            2: const pw.FlexColumnWidth(2.4),
          };
          var colIndex = 3;
          if (report.includePortions) {
            columnWidths[colIndex++] = const pw.FlexColumnWidth(1.3);
          }
          if (report.includeFeeling) {
            columnWidths[colIndex++] = const pw.FlexColumnWidth(1.3);
          }
          if (report.includeNotes) {
            columnWidths[colIndex++] = const pw.FlexColumnWidth(2.0);
          }

          widgets.add(
            pw.Table(
              columnWidths: columnWidths,
              children: rows,
            ),
          );

          return widgets;
        },
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Generated offline by GutBook · Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: muted),
          ),
        ),
      ),
    );

    return doc.save();
  }

  static String _formatAvg(double value) {
    final rounded = value.toStringAsFixed(1);
    return rounded.endsWith('.0')
        ? rounded.substring(0, rounded.length - 2)
        : rounded;
  }

  static pw.Widget _headerCell(String text, PdfColor color) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  static pw.Widget _bodyCell(
    String text,
    PdfColor color, {
    bool bold = false,
    bool italic = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 10,
          color: color,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          fontStyle: italic ? pw.FontStyle.italic : pw.FontStyle.normal,
        ),
      ),
    );
  }
}

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/features/doctor/services/doctor_pdf_builder.dart';
import 'package:gutbook/ui/features/doctor/view_models/doctor_view_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('builds valid non-empty PDF bytes using bundled Fredoka fonts', () async {
    final report = DoctorReportData(
      lookbackDays: 7,
      startDate: DateTime(2026, 12, 2),
      endDate: DateTime(2026, 12, 8),
      loggedDaysCount: 1,
      sections: [
        DoctorDaySection(
          dateKey: '2026-12-08',
          date: DateTime(2026, 12, 8),
          waterGlasses: 5,
          meals: [
            MealEntry(
              id: 1,
              dateKey: '2026-12-08',
              mealType: MealType.lunch,
              loggedAt: DateTime(2026, 12, 8, 13, 30),
              foods: const [
                FoodItem(id: 1, name: 'Rice', portion: '1 cup', sortOrder: 0),
                FoodItem(id: 2, name: 'Dal', portion: '1 bowl', sortOrder: 1),
              ],
              feeling: FeelingType.bloated,
              notes: 'Ate quickly at my desk',
            ),
          ],
        ),
      ],
      averageWaterGlasses: 5.0,
      includePortions: true,
      includeFeeling: true,
      includeWater: true,
      includeNotes: true,
    );

    final bytes = await DoctorPdfBuilder.build(report);
    expect(bytes.length, greaterThan(500));
    final header = utf8.decode(bytes.sublist(0, 5));
    expect(header, '%PDF-');
  });
}

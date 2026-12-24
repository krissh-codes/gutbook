import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/ui/features/history/view_models/history_view_model.dart';
import 'package:gutbook/ui/features/history/views/history_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late GutBookDatabase db;
  late DiaryRepository repo;
  late HistoryViewModel viewModel;

  setUp(() async {
    db = GutBookDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    await db.database;
    repo = DiaryRepository(database: db);
    // December 2026: Dec 1 is Tuesday, Dec 6 is Sunday.
    viewModel = HistoryViewModel(
      repository: repo,
      nowProvider: () => DateTime(2026, 12, 10, 12, 0),
    );
    await viewModel.load();
  });

  tearDown(() async {
    viewModel.dispose();
    await db.close();
  });

  testWidgets('calendar weeks start from Sunday', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HistoryScreen(
            viewModel: viewModel,
            onEditMeal: (_) {},
            onEditFeeling: (_) {},
            onAddMealForDate: (_) {},
            onOpenExport: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Weekday headers should be S, M, T, W, T, F, S in left-to-right order.
    final sundayHeader = tester.getCenter(find.text('S').first);
    final mondayHeader = tester.getCenter(find.text('M'));
    final tuesdayHeader = tester.getCenter(find.text('T').first);
    final saturdayHeader = tester.getCenter(find.text('S').last);

    expect(sundayHeader.dx, lessThan(mondayHeader.dx));
    expect(mondayHeader.dx, lessThan(tuesdayHeader.dx));
    expect(tuesdayHeader.dx, lessThan(saturdayHeader.dx));

    // Dec 1, 2026 is Tuesday -> aligns with the Tuesday column (and Dec 8).
    final dec1Center = tester.getCenter(find.text('1'));
    final dec8Center = tester.getCenter(find.text('8'));
    expect(dec1Center.dx, closeTo(tuesdayHeader.dx, 4.0));
    expect(dec1Center.dx, closeTo(dec8Center.dx, 0.5));

    // Dec 6, 2026 is Sunday -> aligns with the Sunday (first) column (and Dec 13).
    final dec6Center = tester.getCenter(find.text('6'));
    final dec13Center = tester.getCenter(find.text('13'));
    expect(dec6Center.dx, closeTo(sundayHeader.dx, 4.0));
    expect(dec6Center.dx, closeTo(dec13Center.dx, 0.5));
    expect(dec6Center.dx, lessThan(dec1Center.dx));
  });
}

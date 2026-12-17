import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late GutBookDatabase db;
  late DiaryRepository repo;
  final fixedNow = DateTime(2026, 12, 8, 15, 30);

  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      if (finder.evaluate().isNotEmpty) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    await tester.pumpAndSettle();
  }

  setUp(() async {
    db = GutBookDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    await db.database;
    repo = DiaryRepository(database: db);
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('logs, edits, and displays standalone How you feel check-ins',
      (tester) async {
    await tester.pumpWidget(
      GutBookApp(
        repository: repo,
        nowProvider: () => fixedNow,
      ),
    );
    await pumpUntilFound(tester, find.text('Tue, 8 Dec'));
    await tester.pumpAndSettle();

    // Tap the "How you feel" card on TodayScreen
    await tester.ensureVisible(find.byKey(const Key('today_log_feeling_card')));
    await tester.tap(find.byKey(const Key('today_log_feeling_card')));
    await tester.pumpAndSettle();

    expect(find.text('How do you feel?'), findsOneWidget);
    expect(find.text('How are you feeling?'), findsOneWidget);
    expect(find.text('Foods'), findsNothing);

    await tester.tap(find.text('Bloated'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'After a walk');
    await tester.ensureVisible(find.text('Save to diary'));
    await tester.tap(find.text('Save to diary'));

    await pumpUntilFound(tester, find.text('1-day streak'));
    await tester.pumpAndSettle();

    expect(find.text('3:30 pm'), findsOneWidget);
    expect(find.text('Bloated'), findsOneWidget);
    expect(find.text('"After a walk"'), findsOneWidget);
    expect(find.byKey(const Key('today_add_feeling_card')), findsOneWidget);
    await tester.ensureVisible(find.text('1-day streak'));
    expect(find.text('1-day streak'), findsOneWidget);

    // Also verify it appears in History tab
    await tester.tap(find.text('History'));
    await pumpUntilFound(tester, find.text('How you feel (3:30 pm)'));
    expect(find.text('How you feel (3:30 pm)'), findsOneWidget);
    expect(find.text('· Bloated'), findsOneWidget);

    // Verify repository persisted it cleanly
    final day = await tester.runAsync(() => repo.getDayDiary('2026-12-08'));
    expect(day!.feelings.length, 1);
    expect(day.feelings.first.feeling, FeelingType.bloated);
    expect(day.feelings.first.notes, 'After a walk');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('supports switching to How you feel mode from + add button',
      (tester) async {
    await tester.pumpWidget(
      GutBookApp(
        repository: repo,
        nowProvider: () => fixedNow,
      ),
    );
    await pumpUntilFound(tester, find.text('Tue, 8 Dec'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_add_button')));
    await tester.pumpAndSettle();

    expect(find.text('What did you eat?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('mode_feeling_button')));
    await tester.pumpAndSettle();

    expect(find.text('How do you feel?'), findsOneWidget);
    await tester.tap(find.text('Good'));
    await tester.pump();
    await tester.ensureVisible(find.text('Save to diary'));
    await tester.tap(find.text('Save to diary'));

    await pumpUntilFound(tester, find.byKey(const Key('today_add_feeling_card')));
    await tester.pumpAndSettle();

    final day = await tester.runAsync(() => repo.getDayDiary('2026-12-08'));
    expect(day!.feelings.length, 1);
    expect(day.feelings.first.feeling, FeelingType.good);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  });
}

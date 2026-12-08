import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late GutBookDatabase db;
  late DiaryRepository repo;
  final fixedNow = DateTime(2026, 12, 8, 19, 0);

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

  testWidgets('Today water tracking, meal logging, History, and Doctor tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      GutBookApp(
        repository: repo,
        nowProvider: () => fixedNow,
      ),
    );
    await pumpUntilFound(tester, find.text('0 of 8 glasses'));

    // Today screen initial state
    expect(find.text('Tue, 8 Dec'), findsOneWidget);
    expect(find.text('Today'), findsWidgets);
    expect(find.text('0-day streak'), findsOneWidget);
    expect(find.text('0 of 8 glasses'), findsOneWidget);
    expect(find.text('Nothing yet. Tap + when you eat.'), findsNWidgets(4));

    // Increment water
    await tester.tap(find.byKey(const Key('water_increment_button')));
    await pumpUntilFound(tester, find.text('1 of 8 glasses'));
    expect(find.text('1 of 8 glasses'), findsOneWidget);

    // Open Add Meal modal via bottom nav + button
    await tester.tap(find.byKey(const Key('nav_add_button')));
    await tester.pumpAndSettle();
    expect(find.text('What did you eat?'), findsOneWidget);

    // Enter food & portion, select Good feeling, and save
    await tester.enterText(find.byType(TextField).at(0), 'Chapati');
    await tester.enterText(find.byType(TextField).at(1), '2');
    await tester.ensureVisible(find.text('Good'));
    await tester.tap(find.text('Good'));
    await tester.pump();
    await tester.ensureVisible(find.text('Save to diary'));
    await tester.tap(find.text('Save to diary'));
    await pumpUntilFound(tester, find.text('Chapati · 2'));
    await tester.pumpAndSettle();

    // Verify Today updated with logged meal and 1-day streak
    expect(find.text('Chapati · 2'), findsOneWidget);
    expect(find.text('1-day streak'), findsOneWidget);

    // Switch to History tab
    await tester.tap(find.text('History'));
    await pumpUntilFound(tester, find.text('Tuesday, 8 December'));
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Tuesday, 8 December'), findsOneWidget);
    expect(find.text('Chapati'), findsAtLeastNWidgets(1));

    // Switch to Doctor tab
    await tester.tap(find.text('Doctor'));
    await pumpUntilFound(tester, find.text('My food diary'));
    expect(find.text('Show your doctor'), findsOneWidget);
    expect(find.text('My food diary'), findsOneWidget);
    expect(find.text('Save PDF'), findsOneWidget);
  });
}

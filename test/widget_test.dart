import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/main.dart';
import 'package:gutbook/ui/core/widgets/neo_widgets.dart';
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

  testWidgets('Today water tracking, meal logging, History export, and You tab',
      (tester) async {
    await tester.pumpWidget(
      GutBookApp(
        repository: repo,
        nowProvider: () => fixedNow,
      ),
    );
    await pumpUntilFound(tester, find.text('0 of 8 glasses'));

    // Today screen initial state
    expect(find.text('Tue, 8 Dec'), findsNothing);
    expect(find.text('Good evening'), findsOneWidget);
    expect(find.text('0-day streak'), findsOneWidget);
    expect(find.text('0 of 8 glasses'), findsOneWidget);
    expect(find.text('Nothing yet. Tap + when you eat.'), findsNWidgets(3));
    expect(
      find.text('Nothing yet. Tap + for snacks or random foods.'),
      findsOneWidget,
    );

    // At 19:00, Dinner is the featured meal card and should be taller than Breakfast
    final dinnerCardHeight = tester
        .getSize(
          find.ancestor(
            of: find.text('Dinner'),
            matching: find.byType(DashedBorderCard),
          ),
        )
        .height;
    final breakfastCardHeight = tester
        .getSize(
          find.ancestor(
            of: find.text('Breakfast'),
            matching: find.byType(DashedBorderCard),
          ),
        )
        .height;
    expect(dinnerCardHeight, greaterThan(breakfastCardHeight));

    // Verify bottom navbar stays pinned to bottom while scrolling Today
    final navRectBefore = tester.getRect(find.byKey(const Key('nav_add_button')));
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -250));
    await tester.pumpAndSettle();
    final navRectAfter = tester.getRect(find.byKey(const Key('nav_add_button')));
    expect(navRectAfter, navRectBefore);
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, 250));
    await tester.pumpAndSettle();

    // Increment water (no target editor button on Today's Water card)
    expect(find.byKey(const Key('water_target_button')), findsNothing);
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

    // Log two snacks on the same day and verify both remain visible
    await tester.tap(find.text('Snack'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Almonds');
    await tester.enterText(find.byType(TextField).at(1), '10');
    await tester.ensureVisible(find.text('Save to diary'));
    await tester.tap(find.text('Save to diary'));
    await pumpUntilFound(tester, find.text('Almonds · 10'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Add another snack or random food'));
    await tester.tap(find.text('Add another snack or random food'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Banana');
    await tester.enterText(find.byType(TextField).at(1), '1');
    await tester.ensureVisible(find.text('Save to diary'));
    await tester.tap(find.text('Save to diary'));
    await pumpUntilFound(tester, find.text('Banana · 1'));
    await tester.pumpAndSettle();

    expect(find.text('Almonds · 10'), findsOneWidget);
    expect(find.text('Banana · 1'), findsOneWidget);

    // Switch to History tab and verify sliding navbar pill moves right
    final pillToday = tester.getRect(find.byKey(const Key('nav_active_pill')));
    await tester.tap(find.text('History'));
    await pumpUntilFound(tester, find.text('Tuesday, 8 December'));
    await tester.pumpAndSettle();
    final pillHistory = tester.getRect(find.byKey(const Key('nav_active_pill')));
    expect(pillHistory.left, greaterThan(pillToday.left));
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('Tuesday, 8 December'), findsOneWidget);
    expect(find.text('Chapati'), findsAtLeastNWidgets(1));

    // Open Export (Doctor PDF) from History calendar view and navigate back
    expect(find.byKey(const Key('history_export_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('history_export_button')));
    await pumpUntilFound(tester, find.text('My food diary'));
    await tester.pumpAndSettle();
    expect(find.text('Show your doctor'), findsOneWidget);
    expect(find.text('My food diary'), findsOneWidget);
    expect(find.text('Save PDF'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);

    // Switch to You tab and verify sliding navbar pill hops past + button
    await tester.tap(find.text('You'));
    await pumpUntilFound(tester, find.text('Your details'));
    await tester.pumpAndSettle();
    final pillYou = tester.getRect(find.byKey(const Key('nav_active_pill')));
    expect(pillYou.left, greaterThan(pillHistory.left));
    expect(find.text('Your details'), findsOneWidget);
    expect(find.text('Daily water goal'), findsOneWidget);
    expect(find.text('8 glasses a day'), findsOneWidget);
    expect(find.text('Daily reminders'), findsOneWidget);
    expect(find.text('Backup & restore'), findsOneWidget);

    // Customize water target from You tab and verify Today updates too
    await tester.tap(find.byKey(const Key('you_water_goal_card')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('6 glasses'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('save_water_target_button')));
    await pumpUntilFound(tester, find.text('6 glasses a day'));
    expect(find.text('6 glasses a day'), findsOneWidget);

    // Flick right-to-left back toward History, then swipe back to Today
    await tester.fling(
      find.byKey(const Key('tab_page_view')),
      const Offset(250, 0),
      1200,
    );
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const Key('nav_active_pill'))).left,
      lessThan(pillYou.left),
    );

    await tester.fling(
      find.byKey(const Key('tab_page_view')),
      const Offset(250, 0),
      1200,
    );
    await tester.pumpAndSettle();
    expect(find.text('Good evening'), findsOneWidget);
    await pumpUntilFound(tester, find.text('1 of 6 glasses'));
    expect(find.text('1 of 6 glasses'), findsOneWidget);
    expect(
      tester.getRect(find.byKey(const Key('nav_active_pill'))).left,
      equals(pillToday.left),
    );
  });
}

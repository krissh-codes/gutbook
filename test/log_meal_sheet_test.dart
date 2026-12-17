import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/features/log_meal/views/log_meal_sheet.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late GutBookDatabase db;
  late DiaryRepository repo;
  final fixedNow = DateTime(2026, 12, 8, 12, 30);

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

  testWidgets('autocompletes food input from previously eaten foods without pills',
      (tester) async {
    await tester.runAsync(() async {
      await repo.saveMeal(
        dateKey: '2026-12-07',
        mealType: MealType.breakfast,
        loggedAt: DateTime(2026, 12, 7, 8, 0),
        foods: const [
          FoodItemDraft(name: 'Oatmeal', portion: '150 g'),
          FoodItemDraft(name: 'Masala Chai', portion: '1 cup'),
        ],
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LogMealSheet(
            repository: repo,
            nowProvider: () => fixedNow,
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    // No suggestion pills rendered
    expect(find.byType(ActionChip), findsNothing);
    expect(find.text('Oatmeal · 1 bowl'), findsNothing);

    // Typing 'oat' shows Oatmeal suggestion with its portion
    await tester.enterText(find.byType(TextField).at(0), 'oat');
    await tester.pumpAndSettle();

    expect(find.text('Oatmeal'), findsOneWidget);
    expect(find.text('150 g'), findsOneWidget);
    expect(find.text('Masala Chai'), findsNothing);

    // Selecting suggestion fills both food name and portion
    await tester.tap(find.text('Oatmeal'));
    await tester.pumpAndSettle();

    final nameField = tester.widget<TextField>(find.byType(TextField).at(0));
    final portionField = tester.widget<TextField>(find.byType(TextField).at(1));
    expect(nameField.controller?.text, 'Oatmeal');
    expect(portionField.controller?.text, '150 g');
  });

  testWidgets('defaults meal time to alarm times and updates on meal type change',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LogMealSheet(
            repository: repo,
            initialMealType: MealType.lunch,
            nowProvider: () => DateTime(2026, 12, 8, 23, 34),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    // Seeded lunch alarm is 2:00 pm, not current time (11:34 pm)
    expect(find.text('2:00 pm'), findsOneWidget);
    expect(find.text('11:34 pm'), findsNothing);

    // Switching meal type updates default time to that meal's alarm time
    await tester.tap(find.text('Breakfast'));
    await tester.pumpAndSettle();
    expect(find.text('10:00 am'), findsOneWidget);

    await tester.tap(find.text('Snack'));
    await tester.pumpAndSettle();
    expect(find.text('6:00 pm'), findsOneWidget);

    await tester.tap(find.text('Dinner'));
    await tester.pumpAndSettle();
    expect(find.text('10:00 pm'), findsOneWidget);
  });

  testWidgets('uses customized alarm slot time for meal default',
      (tester) async {
    await tester.runAsync(() async {
      await repo.saveNotificationSlot(
        id: 103,
        hour: 13,
        minute: 30,
        title: 'Lunch diary',
        body: 'Log what you had for lunch.',
        enabled: true,
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LogMealSheet(
            repository: repo,
            initialMealType: MealType.lunch,
            nowProvider: () => fixedNow,
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('1:30 pm'), findsOneWidget);
  });

  testWidgets('preserves existing meal time when editing and uses current time for feelings',
      (tester) async {
    final existingMeal = MealEntry(
      id: 1,
      dateKey: '2026-12-08',
      mealType: MealType.lunch,
      loggedAt: DateTime(2026, 12, 8, 13, 15),
      foods: const [FoodItem(id: 1, name: 'Rice', portion: '1 bowl', sortOrder: 0)],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LogMealSheet(
            repository: repo,
            existingMeal: existingMeal,
            nowProvider: () => fixedNow,
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('1:15 pm'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LogMealSheet(
            key: const ValueKey('feeling_sheet'),
            repository: repo,
            initialMode: LogEntryMode.feeling,
            nowProvider: () => DateTime(2026, 12, 8, 15, 45),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('3:45 pm'), findsOneWidget);
  });
}

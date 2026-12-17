import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/data/services/backup_service.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/features/you/views/you_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late GutBookDatabase db;
  late DiaryRepository repo;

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

  test('exports and re-imports meals, snacks, and water logs cleanly', () async {
    await repo.saveMeal(
      dateKey: '2026-12-07',
      mealType: MealType.breakfast,
      loggedAt: DateTime(2026, 12, 7, 8, 15),
      foods: const [FoodItemDraft(name: 'Poha', portion: '1 bowl')],
      feeling: FeelingType.fine,
      notes: 'Quick bite',
    );
    await repo.saveMeal(
      dateKey: '2026-12-07',
      mealType: MealType.snack,
      loggedAt: DateTime(2026, 12, 7, 16, 30),
      foods: const [FoodItemDraft(name: 'Banana', portion: '1')],
      feeling: FeelingType.good,
    );
    await repo.setWaterGlasses('2026-12-07', 6);
    await repo.saveFeeling(
      dateKey: '2026-12-07',
      loggedAt: DateTime(2026, 12, 7, 15, 0),
      feeling: FeelingType.bloated,
      notes: 'Mild discomfort',
    );

    final exported = await repo.exportBackup();
    final jsonString = exported.toPrettyJson();

    // Parse & import into a fresh database via replace
    final parsed = BackupPayload.parse(jsonString);
    expect(parsed.meals.length, 2);
    expect(parsed.waterLogs.length, 1);
    expect(parsed.feelings.length, 1);
    expect(parsed.feelings.first.feeling, FeelingType.bloated);

    // Add a conflicting local meal & water log first
    await repo.saveMeal(
      dateKey: '2026-12-07',
      mealType: MealType.breakfast,
      loggedAt: DateTime(2026, 12, 7, 9, 0),
      foods: const [FoodItemDraft(name: 'Toast', portion: '2')],
    );
    await repo.setWaterGlasses('2026-12-07', 2);

    // Merge keeps existing Toast & water=2, skips duplicate snack, imports nothing extra
    final mergeSummary = await repo.importBackup(
      parsed,
      mode: BackupImportMode.merge,
    );
    expect(mergeSummary.skippedMeals, 2);
    var day = await repo.getDayDiary('2026-12-07');
    expect(day.singleMealForType(MealType.breakfast)!.foods.first.name, 'Toast');
    expect(day.waterLog.glasses, 2);

    // Replace restores Poha, Banana, and water=6
    final replaceSummary = await repo.importBackup(
      parsed,
      mode: BackupImportMode.replace,
    );
    expect(replaceSummary.importedMeals, 2);
    expect(replaceSummary.importedWaterDays, 1);
    day = await repo.getDayDiary('2026-12-07');
    expect(day.singleMealForType(MealType.breakfast)!.foods.first.name, 'Poha');
    expect(day.singleMealForType(MealType.breakfast)!.notes, 'Quick bite');
    expect(day.mealsForType(MealType.snack).first.foods.first.name, 'Banana');
    expect(day.waterLog.glasses, 6);
  });

  test('rejects invalid JSON or non-GutBook backup files', () {
    expect(
      () => BackupPayload.parse('not json'),
      throwsA(isA<BackupFormatException>()),
    );
    expect(
      () => BackupPayload.parse('{"app":"OtherApp","schemaVersion":1}'),
      throwsA(isA<BackupFormatException>()),
    );
  });

  testWidgets('YouScreen manages user details, daily reminders, and imports JSON backup', (tester) async {
    final syncedBatches = <List<NotificationSlot>>[];
    final backupJson = BackupPayload(
      schemaVersion: 1,
      exportedAtIso: '2026-12-08T10:00:00.000',
      meals: [
        BackupMealRecord(
          dateKey: '2026-12-06',
          mealType: MealType.lunch,
          loggedAtMs: DateTime(2026, 12, 6, 13, 0).millisecondsSinceEpoch,
          foods: const [FoodItemDraft(name: 'Khichdi', portion: '1 bowl')],
          feeling: FeelingType.good,
        ),
      ],
      waterLogs: const [
        BackupWaterRecord(dateKey: '2026-12-06', glasses: 7, targetGlasses: 8),
      ],
    ).toPrettyJson();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: YouScreen(
            repository: repo,
            onSyncReminders: (slots) async => syncedBatches.add(slots),
            jsonPicker: () async => backupJson,
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pumpAndSettle();

    // Wait until reminders load
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      if (find.text('10:00 am').evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    await tester.pumpAndSettle();

    // Verify seeded 5 daily reminders are listed
    expect(find.text('10:00 am'), findsOneWidget);
    expect(find.text('10:00 pm'), findsOneWidget);

    // Edit user details
    await tester.tap(find.byKey(const Key('edit_profile_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('profile_name_field')),
      'Asha Rao',
    );
    await tester.enterText(find.byKey(const Key('profile_age_field')), '29');
    await tester.enterText(
      find.byKey(const Key('profile_notes_field')),
      'Lactose sensitive',
    );
    await tester.tap(find.byKey(const Key('save_profile_button')));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      if (find.text('AR').evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('Asha Rao'), findsOneWidget);
    expect(find.text('AR'), findsOneWidget);
    expect(find.text('Age 29'), findsOneWidget);
    expect(find.text('Lactose sensitive'), findsOneWidget);

    // Toggle first reminder off and verify sync callback fired
    await tester.ensureVisible(find.byKey(const Key('reminder_switch_101')));
    await tester.tap(find.byKey(const Key('reminder_switch_101')));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      if (syncedBatches.isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    await tester.pumpAndSettle();
    expect(syncedBatches.length, 1);
    expect(syncedBatches.last.firstWhere((s) => s.id == 101).enabled, isFalse);

    // Add a custom reminder
    await tester.ensureVisible(find.byKey(const Key('add_reminder_button')));
    await tester.tap(find.byKey(const Key('add_reminder_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Afternoon tea');
    await tester.tap(find.text('Save'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      if (syncedBatches.length >= 2) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('Afternoon tea'), findsOneWidget);
    expect(syncedBatches.length, 2);
    expect(syncedBatches.last.length, 6);

    // Import JSON backup in the Backup & restore section
    await tester.ensureVisible(find.text('Choose backup file'));
    await tester.tap(find.text('Choose backup file'));
    await tester.pumpAndSettle();
    expect(find.text('Restore GutBook backup?'), findsOneWidget);

    await tester.tap(find.text('Merge'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      if (find.text('Imported 1 meals and 1 water days.').evaluate().isNotEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
    }
    await tester.pumpAndSettle();

    expect(
      find.text('Imported 1 meals and 1 water days.'),
      findsOneWidget,
    );
  });
}

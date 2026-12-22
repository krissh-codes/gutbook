import 'package:flutter_test/flutter_test.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/core/notifications/notification_service.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  sqfliteFfiInit();

  late GutBookDatabase db;
  late DiaryRepository repo;

  setUp(() async {
    db = GutBookDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    repo = DiaryRepository(database: db);
  });

  tearDown(() async {
    await db.close();
  });

  test('saves, retrieves, updates, and deletes meals with foods', () async {
    const dateKey = '2026-12-08';
    final mealId = await repo.saveMeal(
      dateKey: dateKey,
      mealType: MealType.breakfast,
      loggedAt: DateTime(2026, 12, 8, 8, 15),
      foods: const [
        FoodItemDraft(name: 'Poha', portion: '1 bowl'),
        FoodItemDraft(name: 'Masala chai', portion: '1 cup'),
      ],
      feeling: FeelingType.fine,
      notes: 'Light breakfast',
    );

    final day = await repo.getDayDiary(dateKey);
    expect(day.isLogged, isTrue);
    final breakfast = day.singleMealForType(MealType.breakfast)!;
    expect(breakfast.id, mealId);
    expect(breakfast.foods.length, 2);
    expect(breakfast.foods[0].displayLabel, 'Poha · 1 bowl');
    expect(breakfast.feeling, FeelingType.fine);
    expect(breakfast.notes, 'Light breakfast');

    // Updating the same slot replaces foods cleanly
    await repo.saveMeal(
      dateKey: dateKey,
      mealType: MealType.breakfast,
      loggedAt: DateTime(2026, 12, 8, 8, 30),
      foods: const [FoodItemDraft(name: 'Idli', portion: '3')],
      feeling: FeelingType.good,
      existingMealId: mealId,
    );

    final updated = await repo.getDayDiary(dateKey);
    final updatedBreakfast = updated.singleMealForType(MealType.breakfast)!;
    expect(updatedBreakfast.foods.length, 1);
    expect(updatedBreakfast.foods.first.name, 'Idli');
    expect(updatedBreakfast.feeling, FeelingType.good);

    await repo.deleteMeal(mealId);
    final afterDelete = await repo.getDayDiary(dateKey);
    expect(afterDelete.isLogged, isFalse);
  });

  test('allows multiple snacks / random foods on the same day without overwriting', () async {
    const dateKey = '2026-12-08';
    final snack1Id = await repo.saveMeal(
      dateKey: dateKey,
      mealType: MealType.snack,
      loggedAt: DateTime(2026, 12, 8, 11, 15),
      foods: const [FoodItemDraft(name: 'Almonds', portion: '10')],
      feeling: FeelingType.good,
    );
    final snack2Id = await repo.saveMeal(
      dateKey: dateKey,
      mealType: MealType.snack,
      loggedAt: DateTime(2026, 12, 8, 17, 0),
      foods: const [FoodItemDraft(name: 'Banana', portion: '1')],
      feeling: FeelingType.fine,
    );

    expect(snack1Id, isNot(snack2Id));
    final day = await repo.getDayDiary(dateKey);
    final snacks = day.mealsForType(MealType.snack);
    expect(snacks.length, 2);
    expect(snacks[0].foods.first.name, 'Almonds');
    expect(snacks[1].foods.first.name, 'Banana');

    // Editing first snack updates only first snack
    await repo.saveMeal(
      dateKey: dateKey,
      mealType: MealType.snack,
      loggedAt: DateTime(2026, 12, 8, 11, 15),
      foods: const [FoodItemDraft(name: 'Walnuts', portion: '6')],
      feeling: FeelingType.good,
      existingMealId: snack1Id,
    );

    final afterEdit = await repo.getDayDiary(dateKey);
    final editedSnacks = afterEdit.mealsForType(MealType.snack);
    expect(editedSnacks.length, 2);
    expect(editedSnacks[0].foods.first.name, 'Walnuts');
    expect(editedSnacks[1].foods.first.name, 'Banana');
  });

  test('logs water glasses and clamps range', () async {
    const dateKey = '2026-12-08';
    await repo.setWaterGlasses(dateKey, 5);
    var day = await repo.getDayDiary(dateKey);
    expect(day.waterLog.glasses, 5);

    await repo.setWaterGlasses(dateKey, -2);
    day = await repo.getDayDiary(dateKey);
    expect(day.waterLog.glasses, 0);

    await repo.setWaterGlasses(dateKey, 25);
    day = await repo.getDayDiary(dateKey);
    expect(day.waterLog.glasses, 20);
  });

  test('customizes water target glasses, clamps range, and preserves profile',
      () async {
    expect(await repo.getWaterTarget(), WaterLog.defaultTarget);

    await repo.setWaterTarget(0);
    expect(await repo.getWaterTarget(), WaterLog.minTarget);

    await repo.setWaterTarget(25);
    expect(await repo.getWaterTarget(), WaterLog.maxTarget);

    await repo.setWaterTarget(10);
    expect(await repo.getWaterTarget(), 10);

    // Unlogged day picks up the customized target.
    const todayKey = '2026-12-09';
    var today = await repo.getDayDiary(todayKey);
    expect(today.waterLog.glasses, 0);
    expect(today.waterLog.targetGlasses, 10);

    // Logging water uses the customized target.
    await repo.setWaterGlasses(todayKey, 4);
    today = await repo.getDayDiary(todayKey);
    expect(today.waterLog.glasses, 4);
    expect(today.waterLog.targetGlasses, 10);

    // Updating target for today updates today's row, while past days stay intact.
    const pastKey = '2026-12-08';
    await repo.setWaterGlasses(pastKey, 6);
    await repo.setWaterTarget(12, dateKey: todayKey);
    today = await repo.getDayDiary(todayKey);
    final past = await repo.getDayDiary(pastKey);
    expect(today.waterLog.targetGlasses, 12);
    expect(past.waterLog.targetGlasses, 10);

    // Saving profile details preserves the customized water target.
    final currentProfile = await repo.getUserProfile();
    await repo.saveUserProfile(currentProfile.copyWith(name: 'Asha'));
    expect(await repo.getWaterTarget(), 12);
  });

  test('seeds 5 daily notification slots and supports CRUD updates', () async {
    var slots = await repo.getNotificationSlots();
    expect(slots.length, 5);
    expect(slots.map((s) => s.hour).toList(), [10, 12, 14, 18, 22]);
    expect(slots.every((s) => s.enabled && s.minute == 0), isTrue);

    await repo.setNotificationSlotEnabled(101, false);
    slots = await repo.getNotificationSlots();
    expect(slots.firstWhere((s) => s.id == 101).enabled, isFalse);

    final newId = await repo.saveNotificationSlot(
      hour: 16,
      minute: 30,
      title: 'Tea time',
      body: 'Drink water too',
      enabled: true,
    );
    slots = await repo.getNotificationSlots();
    expect(slots.length, 6);
    expect(slots.any((s) => s.id == newId && s.hour == 16 && s.minute == 30), isTrue);

    await repo.deleteNotificationSlot(newId);
    slots = await repo.getNotificationSlots();
    expect(slots.length, 5);
  });

  test('StreakCalculator handles active streaks and pre-breakfast continuation', () {
    expect(
      StreakCalculator.calculate(
        loggedDateKeys: {'2026-12-05', '2026-12-06', '2026-12-07', '2026-12-08'},
        todayKey: '2026-12-08',
      ),
      4,
    );

    // Not yet logged today, but logged through yesterday -> still active
    expect(
      StreakCalculator.calculate(
        loggedDateKeys: {'2026-12-05', '2026-12-06', '2026-12-07'},
        todayKey: '2026-12-08',
      ),
      3,
    );

    // Missed yesterday -> streak broken
    expect(
      StreakCalculator.calculate(
        loggedDateKeys: {'2026-12-05', '2026-12-06'},
        todayKey: '2026-12-08',
      ),
      0,
    );
  });

  test('NotificationService.nextInstanceOfTime schedules today or tomorrow', () {
    tz_data.initializeTimeZones();
    final loc = tz.getLocation('Asia/Kolkata');
    final now = tz.TZDateTime(loc, 2026, 12, 8, 13, 30);

    final tenAm = NotificationService.nextInstanceOfTime(10, 0, now: now);
    expect(tenAm.day, 9);
    expect(tenAm.hour, 10);

    final twoPm = NotificationService.nextInstanceOfTime(14, 0, now: now);
    expect(twoPm.day, 8);
    expect(twoPm.hour, 14);
  });

  test('getAllCompleteMealDateKeys requires breakfast, lunch, and dinner',
      () async {
    // Only dinner logged -> not complete
    await repo.saveMeal(
      dateKey: '2026-12-05',
      mealType: MealType.dinner,
      loggedAt: DateTime(2026, 12, 5, 20, 0),
      foods: const [FoodItemDraft(name: 'Rice', portion: '1 bowl')],
    );

    // Breakfast + lunch + snack (missing dinner) -> not complete
    await repo.saveMeal(
      dateKey: '2026-12-06',
      mealType: MealType.breakfast,
      loggedAt: DateTime(2026, 12, 6, 8, 30),
      foods: const [FoodItemDraft(name: 'Idli', portion: '2')],
    );
    await repo.saveMeal(
      dateKey: '2026-12-06',
      mealType: MealType.lunch,
      loggedAt: DateTime(2026, 12, 6, 13, 0),
      foods: const [FoodItemDraft(name: 'Dal', portion: '1 bowl')],
    );
    await repo.saveMeal(
      dateKey: '2026-12-06',
      mealType: MealType.snack,
      loggedAt: DateTime(2026, 12, 6, 17, 0),
      foods: const [FoodItemDraft(name: 'Apple', portion: '1')],
    );

    // Only feeling check-in -> not complete
    await repo.saveFeeling(
      dateKey: '2026-12-07',
      loggedAt: DateTime(2026, 12, 7, 12, 0),
      feeling: FeelingType.good,
    );

    // All three main meals -> complete
    await repo.saveMeal(
      dateKey: '2026-12-08',
      mealType: MealType.breakfast,
      loggedAt: DateTime(2026, 12, 8, 8, 30),
      foods: const [FoodItemDraft(name: 'Oats', portion: '1 bowl')],
    );
    await repo.saveMeal(
      dateKey: '2026-12-08',
      mealType: MealType.lunch,
      loggedAt: DateTime(2026, 12, 8, 13, 0),
      foods: const [FoodItemDraft(name: 'Roti', portion: '2')],
    );
    await repo.saveMeal(
      dateKey: '2026-12-08',
      mealType: MealType.dinner,
      loggedAt: DateTime(2026, 12, 8, 20, 0),
      foods: const [FoodItemDraft(name: 'Soup', portion: '1 bowl')],
    );

    expect(await repo.getAllCompleteMealDateKeys(), {'2026-12-08'});
    expect(
      await repo.getAllLoggedDateKeys(),
      {'2026-12-05', '2026-12-06', '2026-12-07', '2026-12-08'},
    );
  });
}

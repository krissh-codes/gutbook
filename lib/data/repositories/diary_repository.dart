import 'package:flutter/foundation.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:sqflite/sqflite.dart';

class DiaryRepository extends ChangeNotifier {
  DiaryRepository({required this._database});

  final GutBookDatabase _database;

  Future<DayDiary> getDayDiary(String dateKey) async {
    final meals = await getMealsInRange(dateKey, dateKey);
    final waterMap = await getWaterLogsInRange(dateKey, dateKey);

    return DayDiary(
      dateKey: dateKey,
      meals: meals,
      waterLog: waterMap[dateKey] ?? WaterLog(dateKey: dateKey, glasses: 0),
    );
  }

  Future<MealEntry?> getMealByDateAndType(
    String dateKey,
    MealType mealType,
  ) async {
    final db = await _database.database;
    final rows = await db.query(
      'meals',
      where: 'date_key = ? AND meal_type = ?',
      whereArgs: [dateKey, mealType.key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final meals = await _hydrateMeals(db, rows);
    return meals.firstOrNull;
  }

  Future<List<MealEntry>> getMealsInRange(
    String startDateKey,
    String endDateKey,
  ) async {
    final db = await _database.database;
    final mealRows = await db.query(
      'meals',
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startDateKey, endDateKey],
      orderBy: 'date_key DESC, logged_at ASC',
    );
    if (mealRows.isEmpty) return [];
    return _hydrateMeals(db, mealRows);
  }

  Future<List<MealEntry>> _hydrateMeals(
    DatabaseExecutor db,
    List<Map<String, Object?>> mealRows,
  ) async {
    final mealIds = mealRows.map((row) => row['id']! as int).toList();
    final placeholders = List.filled(mealIds.length, '?').join(',');
    final foodRows = await db.query(
      'food_items',
      where: 'meal_id IN ($placeholders)',
      whereArgs: mealIds,
      orderBy: 'meal_id ASC, sort_order ASC',
    );

    final foodsByMealId = <int, List<FoodItem>>{};
    for (final row in foodRows) {
      final mealId = row['meal_id']! as int;
      foodsByMealId.putIfAbsent(mealId, () => []).add(
            FoodItem(
              id: row['id']! as int,
              name: row['name']! as String,
              portion: row['portion']! as String,
              sortOrder: row['sort_order']! as int,
            ),
          );
    }

    return mealRows.map((row) {
      final id = row['id']! as int;
      return MealEntry(
        id: id,
        dateKey: row['date_key']! as String,
        mealType: MealType.fromKey(row['meal_type']! as String),
        loggedAt: DateTime.fromMillisecondsSinceEpoch(row['logged_at']! as int),
        foods: foodsByMealId[id] ?? const [],
        feeling: FeelingType.fromKey(row['feeling'] as String?),
        notes: row['notes'] as String?,
      );
    }).toList();
  }

  Future<Map<String, WaterLog>> getWaterLogsInRange(
    String startDateKey,
    String endDateKey,
  ) async {
    final db = await _database.database;
    final rows = await db.query(
      'water_logs',
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startDateKey, endDateKey],
    );
    return {
      for (final row in rows)
        row['date_key']! as String: WaterLog(
          dateKey: row['date_key']! as String,
          glasses: row['glasses']! as int,
          targetGlasses: row['target_glasses']! as int,
        ),
    };
  }

  Future<Set<String>> getAllLoggedDateKeys() async {
    final db = await _database.database;
    final rows = await db.rawQuery('SELECT DISTINCT date_key FROM meals');
    return {for (final row in rows) row['date_key']! as String};
  }

  Future<String?> getEarliestLoggedDateKey() async {
    final db = await _database.database;
    final rows = await db.rawQuery('SELECT MIN(date_key) AS min_date FROM meals');
    if (rows.isEmpty) return null;
    return rows.first['min_date'] as String?;
  }

  Future<int> saveMeal({
    required String dateKey,
    required MealType mealType,
    required DateTime loggedAt,
    required List<FoodItemDraft> foods,
    FeelingType? feeling,
    String? notes,
    int? existingMealId,
  }) async {
    final db = await _database.database;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cleanedNotes = notes?.trim();
    final noteValue =
        (cleanedNotes == null || cleanedNotes.isEmpty) ? null : cleanedNotes;

    final cleanedFoods = foods
        .where((f) => f.name.trim().isNotEmpty)
        .map(
          (f) => FoodItemDraft(
            name: f.name.trim(),
            portion: f.portion.trim(),
          ),
        )
        .toList();

    final savedId = await db.transaction((txn) async {
      // Breakfast, Lunch, and Dinner stay single-slot per day; Snacks allow multiple entries.
      final isSingleSlotType = mealType != MealType.snack;
      int? conflictId;
      if (isSingleSlotType) {
        final conflictRows = await txn.query(
          'meals',
          columns: ['id'],
          where: 'date_key = ? AND meal_type = ?',
          whereArgs: [dateKey, mealType.key],
          limit: 1,
        );
        conflictId =
            conflictRows.isNotEmpty ? conflictRows.first['id']! as int : null;
      }

      int targetMealId;
      if (existingMealId != null) {
        if (conflictId != null && conflictId != existingMealId) {
          // Moving edited meal onto an occupied single-slot meal: replace conflict
          await txn.delete('meals', where: 'id = ?', whereArgs: [conflictId]);
        }
        await txn.update(
          'meals',
          {
            'date_key': dateKey,
            'meal_type': mealType.key,
            'logged_at': loggedAt.millisecondsSinceEpoch,
            'feeling': feeling?.key,
            'notes': noteValue,
            'updated_at': nowMs,
          },
          where: 'id = ?',
          whereArgs: [existingMealId],
        );
        targetMealId = existingMealId;
        await txn.delete(
          'food_items',
          where: 'meal_id = ?',
          whereArgs: [targetMealId],
        );
      } else if (conflictId != null) {
        await txn.update(
          'meals',
          {
            'logged_at': loggedAt.millisecondsSinceEpoch,
            'feeling': feeling?.key,
            'notes': noteValue,
            'updated_at': nowMs,
          },
          where: 'id = ?',
          whereArgs: [conflictId],
        );
        targetMealId = conflictId;
        await txn.delete(
          'food_items',
          where: 'meal_id = ?',
          whereArgs: [targetMealId],
        );
      } else {
        targetMealId = await txn.insert('meals', {
          'date_key': dateKey,
          'meal_type': mealType.key,
          'logged_at': loggedAt.millisecondsSinceEpoch,
          'feeling': feeling?.key,
          'notes': noteValue,
          'created_at': nowMs,
          'updated_at': nowMs,
        });
      }

      for (var i = 0; i < cleanedFoods.length; i++) {
        await txn.insert('food_items', {
          'meal_id': targetMealId,
          'name': cleanedFoods[i].name,
          'portion': cleanedFoods[i].portion,
          'sort_order': i,
        });
      }
      return targetMealId;
    });

    notifyListeners();
    return savedId;
  }

  Future<void> deleteMeal(int mealId) async {
    final db = await _database.database;
    await db.delete('meals', where: 'id = ?', whereArgs: [mealId]);
    notifyListeners();
  }

  Future<void> setWaterGlasses(String dateKey, int glasses) async {
    final clamped = glasses.clamp(0, 20);
    final db = await _database.database;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.insert(
      'water_logs',
      {
        'date_key': dateKey,
        'glasses': clamped,
        'target_glasses': WaterLog.defaultTarget,
        'updated_at': nowMs,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    notifyListeners();
  }

  Future<List<FoodItemDraft>> getRecentFoodSuggestions() async {
    final db = await _database.database;
    final rows = await db.rawQuery('''
      SELECT name, portion, MAX(id) AS latest_id
      FROM food_items
      GROUP BY LOWER(name)
      ORDER BY latest_id DESC
      LIMIT 40
    ''');
    return rows
        .map(
          (row) => FoodItemDraft(
            name: row['name']! as String,
            portion: row['portion']! as String,
          ),
        )
        .toList();
  }

  Future<List<NotificationSlot>> getNotificationSlots() async {
    final db = await _database.database;
    final rows = await db.query(
      'notification_slots',
      orderBy: 'hour ASC, minute ASC',
    );
    return rows
        .map(
          (row) => NotificationSlot(
            id: row['id']! as int,
            hour: row['hour']! as int,
            minute: row['minute']! as int,
            title: row['title']! as String,
            body: row['body']! as String,
            enabled: (row['enabled']! as int) == 1,
          ),
        )
        .toList();
  }
}

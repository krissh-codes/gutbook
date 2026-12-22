import 'package:flutter/foundation.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/data/services/backup_service.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:sqflite/sqflite.dart';

class DiaryRepository extends ChangeNotifier {
  DiaryRepository({required this._database});

  final GutBookDatabase _database;

  Future<DayDiary> getDayDiary(String dateKey) async {
    final meals = await getMealsInRange(dateKey, dateKey);
    final feelings = await getFeelingsInRange(dateKey, dateKey);
    final waterMap = await getWaterLogsInRange(dateKey, dateKey);
    final waterLog = waterMap[dateKey] ??
        WaterLog(
          dateKey: dateKey,
          glasses: 0,
          targetGlasses: await getWaterTarget(),
        );

    return DayDiary(
      dateKey: dateKey,
      meals: meals,
      waterLog: waterLog,
      feelings: feelings,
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

  Future<List<FeelingEntry>> getFeelingsInRange(
    String startDateKey,
    String endDateKey,
  ) async {
    final db = await _database.database;
    final rows = await db.query(
      'feeling_logs',
      where: 'date_key >= ? AND date_key <= ?',
      whereArgs: [startDateKey, endDateKey],
      orderBy: 'date_key DESC, logged_at ASC',
    );
    final entries = <FeelingEntry>[];
    for (final row in rows) {
      final feeling = FeelingType.fromKey(row['feeling'] as String?);
      if (feeling == null) continue;
      entries.add(
        FeelingEntry(
          id: row['id']! as int,
          dateKey: row['date_key']! as String,
          loggedAt: DateTime.fromMillisecondsSinceEpoch(row['logged_at']! as int),
          feeling: feeling,
          notes: row['notes'] as String?,
        ),
      );
    }
    return entries;
  }

  Future<int> saveFeeling({
    required String dateKey,
    required DateTime loggedAt,
    required FeelingType feeling,
    String? notes,
    int? existingFeelingId,
  }) async {
    final db = await _database.database;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cleanedNotes = notes?.trim();
    final noteValue =
        (cleanedNotes == null || cleanedNotes.isEmpty) ? null : cleanedNotes;

    final int savedId;
    if (existingFeelingId != null) {
      await db.update(
        'feeling_logs',
        {
          'date_key': dateKey,
          'logged_at': loggedAt.millisecondsSinceEpoch,
          'feeling': feeling.key,
          'notes': noteValue,
          'updated_at': nowMs,
        },
        where: 'id = ?',
        whereArgs: [existingFeelingId],
      );
      savedId = existingFeelingId;
    } else {
      savedId = await db.insert('feeling_logs', {
        'date_key': dateKey,
        'logged_at': loggedAt.millisecondsSinceEpoch,
        'feeling': feeling.key,
        'notes': noteValue,
        'created_at': nowMs,
        'updated_at': nowMs,
      });
    }

    notifyListeners();
    return savedId;
  }

  Future<void> deleteFeeling(int feelingId) async {
    final db = await _database.database;
    await db.delete('feeling_logs', where: 'id = ?', whereArgs: [feelingId]);
    notifyListeners();
  }

  Future<Set<String>> getAllLoggedDateKeys() async {
    final db = await _database.database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT date_key FROM meals
      UNION
      SELECT DISTINCT date_key FROM feeling_logs
    ''');
    return {for (final row in rows) row['date_key']! as String};
  }

  /// Returns date keys where all three main meals (breakfast, lunch, dinner)
  /// have been logged.
  Future<Set<String>> getAllCompleteMealDateKeys() async {
    final db = await _database.database;
    final rows = await db.rawQuery('''
      SELECT date_key
      FROM meals
      WHERE meal_type IN (?, ?, ?)
      GROUP BY date_key
      HAVING COUNT(DISTINCT meal_type) = 3
    ''', [
      MealType.breakfast.key,
      MealType.lunch.key,
      MealType.dinner.key,
    ]);
    return {for (final row in rows) row['date_key']! as String};
  }

  Future<String?> getEarliestLoggedDateKey() async {
    final db = await _database.database;
    final rows = await db.rawQuery('''
      SELECT MIN(date_key) AS min_date FROM (
        SELECT date_key FROM meals
        UNION ALL
        SELECT date_key FROM feeling_logs
      )
    ''');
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
    final target = await getWaterTarget();
    final db = await _database.database;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await db.insert(
      'water_logs',
      {
        'date_key': dateKey,
        'glasses': clamped,
        'target_glasses': target,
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

  Future<int> saveNotificationSlot({
    int? id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    required bool enabled,
  }) async {
    final db = await _database.database;
    final values = <String, Object?>{
      'hour': hour.clamp(0, 23),
      'minute': minute.clamp(0, 59),
      'title': title.trim().isEmpty ? 'Diary reminder' : title.trim(),
      'body': body.trim().isEmpty
          ? 'Time to check in with your food and water diary.'
          : body.trim(),
      'enabled': enabled ? 1 : 0,
    };

    final int savedId;
    if (id != null) {
      await db.update(
        'notification_slots',
        values,
        where: 'id = ?',
        whereArgs: [id],
      );
      savedId = id;
    } else {
      savedId = await db.insert('notification_slots', values);
    }
    notifyListeners();
    return savedId;
  }

  Future<void> setNotificationSlotEnabled(int id, bool enabled) async {
    final db = await _database.database;
    await db.update(
      'notification_slots',
      {'enabled': enabled ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    notifyListeners();
  }

  Future<void> deleteNotificationSlot(int id) async {
    final db = await _database.database;
    await db.delete(
      'notification_slots',
      where: 'id = ?',
      whereArgs: [id],
    );
    notifyListeners();
  }

  Future<BackupPayload> exportBackup() async {
    final db = await _database.database;
    final mealRows = await db.query(
      'meals',
      orderBy: 'date_key ASC, logged_at ASC',
    );
    final meals = mealRows.isEmpty
        ? const <MealEntry>[]
        : await _hydrateMeals(db, mealRows);

    final mealMetaById = <int, Map<String, Object?>>{
      for (final row in mealRows) row['id']! as int: row,
    };

    final mealRecords = meals.map((meal) {
      final raw = mealMetaById[meal.id];
      return BackupMealRecord(
        dateKey: meal.dateKey,
        mealType: meal.mealType,
        loggedAtMs: meal.loggedAt.millisecondsSinceEpoch,
        foods: meal.foods
            .map((f) => FoodItemDraft(name: f.name, portion: f.portion))
            .toList(),
        feeling: meal.feeling,
        notes: meal.notes,
        createdAtMs: raw?['created_at'] as int?,
        updatedAtMs: raw?['updated_at'] as int?,
      );
    }).toList();

    final waterRows = await db.query(
      'water_logs',
      orderBy: 'date_key ASC',
    );
    final waterRecords = waterRows
        .map(
          (row) => BackupWaterRecord(
            dateKey: row['date_key']! as String,
            glasses: row['glasses']! as int,
            targetGlasses: row['target_glasses']! as int,
            updatedAtMs: row['updated_at'] as int?,
          ),
        )
        .toList();

    final feelingRows = await db.query(
      'feeling_logs',
      orderBy: 'date_key ASC, logged_at ASC',
    );
    final feelingRecords = <BackupFeelingRecord>[];
    for (final row in feelingRows) {
      final feeling = FeelingType.fromKey(row['feeling'] as String?);
      if (feeling == null) continue;
      feelingRecords.add(
        BackupFeelingRecord(
          dateKey: row['date_key']! as String,
          loggedAtMs: row['logged_at']! as int,
          feeling: feeling,
          notes: row['notes'] as String?,
          createdAtMs: row['created_at'] as int?,
          updatedAtMs: row['updated_at'] as int?,
        ),
      );
    }

    return BackupPayload(
      schemaVersion: BackupPayload.currentSchemaVersion,
      exportedAtIso: DateTime.now().toIso8601String(),
      meals: mealRecords,
      waterLogs: waterRecords,
      feelings: feelingRecords,
    );
  }

  Future<BackupImportSummary> importBackup(
    BackupPayload payload, {
    required BackupImportMode mode,
  }) async {
    final db = await _database.database;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    var importedMeals = 0;
    var skippedMeals = 0;
    var importedWaterDays = 0;
    var importedFeelings = 0;
    var skippedFeelings = 0;

    await db.transaction((txn) async {
      if (mode == BackupImportMode.replace) {
        await txn.delete('food_items');
        await txn.delete('meals');
        await txn.delete('water_logs');
        await txn.delete('feeling_logs');
      }

      for (final meal in payload.meals) {
        if (mode == BackupImportMode.merge) {
          if (meal.mealType != MealType.snack) {
            final existing = await txn.query(
              'meals',
              columns: ['id'],
              where: 'date_key = ? AND meal_type = ?',
              whereArgs: [meal.dateKey, meal.mealType.key],
              limit: 1,
            );
            if (existing.isNotEmpty) {
              skippedMeals++;
              continue;
            }
          } else {
            final existingSnack = await txn.query(
              'meals',
              columns: ['id'],
              where: 'date_key = ? AND meal_type = ? AND logged_at = ?',
              whereArgs: [meal.dateKey, meal.mealType.key, meal.loggedAtMs],
              limit: 1,
            );
            if (existingSnack.isNotEmpty) {
              skippedMeals++;
              continue;
            }
          }
        } else if (meal.mealType != MealType.snack) {
          // Even in replace mode, guard against duplicate single-slot meals in file
          await txn.delete(
            'meals',
            where: 'date_key = ? AND meal_type = ?',
            whereArgs: [meal.dateKey, meal.mealType.key],
          );
        }

        final mealId = await txn.insert('meals', {
          'date_key': meal.dateKey,
          'meal_type': meal.mealType.key,
          'logged_at': meal.loggedAtMs,
          'feeling': meal.feeling?.key,
          'notes': meal.notes,
          'created_at': meal.createdAtMs ?? nowMs,
          'updated_at': meal.updatedAtMs ?? nowMs,
        });

        for (var i = 0; i < meal.foods.length; i++) {
          await txn.insert('food_items', {
            'meal_id': mealId,
            'name': meal.foods[i].name,
            'portion': meal.foods[i].portion,
            'sort_order': i,
          });
        }
        importedMeals++;
      }

      for (final water in payload.waterLogs) {
        if (mode == BackupImportMode.merge) {
          final existing = await txn.query(
            'water_logs',
            columns: ['date_key'],
            where: 'date_key = ?',
            whereArgs: [water.dateKey],
            limit: 1,
          );
          if (existing.isNotEmpty) continue;
        }
        await txn.insert(
          'water_logs',
          {
            'date_key': water.dateKey,
            'glasses': water.glasses,
            'target_glasses': water.targetGlasses,
            'updated_at': water.updatedAtMs ?? nowMs,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        importedWaterDays++;
      }

      for (final feeling in payload.feelings) {
        if (mode == BackupImportMode.merge) {
          final existing = await txn.query(
            'feeling_logs',
            columns: ['id'],
            where: 'date_key = ? AND logged_at = ?',
            whereArgs: [feeling.dateKey, feeling.loggedAtMs],
            limit: 1,
          );
          if (existing.isNotEmpty) {
            skippedFeelings++;
            continue;
          }
        }
        await txn.insert('feeling_logs', {
          'date_key': feeling.dateKey,
          'logged_at': feeling.loggedAtMs,
          'feeling': feeling.feeling.key,
          'notes': feeling.notes,
          'created_at': feeling.createdAtMs ?? nowMs,
          'updated_at': feeling.updatedAtMs ?? nowMs,
        });
        importedFeelings++;
      }
    });

    notifyListeners();
    return BackupImportSummary(
      importedMeals: importedMeals,
      skippedMeals: skippedMeals,
      importedWaterDays: importedWaterDays,
      importedFeelings: importedFeelings,
      skippedFeelings: skippedFeelings,
    );
  }

  Future<UserProfile> getUserProfile() async {
    final db = await _database.database;
    final rows = await db.query(
      'user_profile',
      where: 'id = 1',
      limit: 1,
    );
    if (rows.isEmpty) return const UserProfile();
    final row = rows.first;
    final rawTarget = row['water_target'] as int?;
    return UserProfile(
      name: (row['name'] as String?) ?? '',
      age: (row['age'] as String?) ?? '',
      notes: (row['notes'] as String?) ?? '',
      waterTarget: rawTarget == null
          ? WaterLog.defaultTarget
          : rawTarget.clamp(WaterLog.minTarget, WaterLog.maxTarget),
    );
  }

  Future<void> saveUserProfile(UserProfile profile) async {
    final db = await _database.database;
    await db.insert(
      'user_profile',
      {
        'id': 1,
        'name': profile.name.trim(),
        'age': profile.age.trim(),
        'notes': profile.notes.trim(),
        'water_target':
            profile.waterTarget.clamp(WaterLog.minTarget, WaterLog.maxTarget),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    notifyListeners();
  }

  Future<int> getWaterTarget() async {
    final profile = await getUserProfile();
    return profile.waterTarget;
  }

  Future<void> setWaterTarget(int targetGlasses, {String? dateKey}) async {
    final clamped = targetGlasses.clamp(WaterLog.minTarget, WaterLog.maxTarget);
    final db = await _database.database;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    await db.transaction((txn) async {
      final rows = await txn.query(
        'user_profile',
        where: 'id = 1',
        limit: 1,
      );
      if (rows.isEmpty) {
        await txn.insert('user_profile', {
          'id': 1,
          'name': '',
          'age': '',
          'notes': '',
          'water_target': clamped,
          'updated_at': nowMs,
        });
      } else {
        await txn.update(
          'user_profile',
          {
            'water_target': clamped,
            'updated_at': nowMs,
          },
          where: 'id = 1',
        );
      }

      if (dateKey != null) {
        await txn.update(
          'water_logs',
          {
            'target_glasses': clamped,
            'updated_at': nowMs,
          },
          where: 'date_key = ?',
          whereArgs: [dateKey],
        );
      }
    });
    notifyListeners();
  }
}

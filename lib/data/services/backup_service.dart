import 'dart:convert';
import 'package:gutbook/domain/models/diary_models.dart';

enum BackupImportMode {
  merge,
  replace,
}

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BackupMealRecord {
  const BackupMealRecord({
    required this.dateKey,
    required this.mealType,
    required this.loggedAtMs,
    required this.foods,
    this.feeling,
    this.notes,
    this.createdAtMs,
    this.updatedAtMs,
  });

  final String dateKey;
  final MealType mealType;
  final int loggedAtMs;
  final List<FoodItemDraft> foods;
  final FeelingType? feeling;
  final String? notes;
  final int? createdAtMs;
  final int? updatedAtMs;

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'mealType': mealType.key,
        'loggedAtMs': loggedAtMs,
        'feeling': feeling?.key,
        'notes': notes,
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
        'foods': foods
            .map((f) => {'name': f.name, 'portion': f.portion})
            .toList(),
      };
}

class BackupWaterRecord {
  const BackupWaterRecord({
    required this.dateKey,
    required this.glasses,
    required this.targetGlasses,
    this.updatedAtMs,
  });

  final String dateKey;
  final int glasses;
  final int targetGlasses;
  final int? updatedAtMs;

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'glasses': glasses,
        'targetGlasses': targetGlasses,
        'updatedAtMs': updatedAtMs,
      };
}

class BackupFeelingRecord {
  const BackupFeelingRecord({
    required this.dateKey,
    required this.loggedAtMs,
    required this.feeling,
    this.notes,
    this.createdAtMs,
    this.updatedAtMs,
  });

  final String dateKey;
  final int loggedAtMs;
  final FeelingType feeling;
  final String? notes;
  final int? createdAtMs;
  final int? updatedAtMs;

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'loggedAtMs': loggedAtMs,
        'feeling': feeling.key,
        'notes': notes,
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
      };
}

class BackupImportSummary {
  const BackupImportSummary({
    required this.importedMeals,
    required this.skippedMeals,
    required this.importedWaterDays,
    this.importedFeelings = 0,
    this.skippedFeelings = 0,
  });

  final int importedMeals;
  final int skippedMeals;
  final int importedWaterDays;
  final int importedFeelings;
  final int skippedFeelings;
}

class BackupPayload {
  const BackupPayload({
    required this.schemaVersion,
    required this.exportedAtIso,
    required this.meals,
    required this.waterLogs,
    this.feelings = const [],
  });

  static const int currentSchemaVersion = 2;
  static const String appIdentifier = 'GutBook';

  final int schemaVersion;
  final String exportedAtIso;
  final List<BackupMealRecord> meals;
  final List<BackupWaterRecord> waterLogs;
  final List<BackupFeelingRecord> feelings;

  String toPrettyJson() {
    final map = <String, dynamic>{
      'app': appIdentifier,
      'schemaVersion': schemaVersion,
      'exportedAt': exportedAtIso,
      'meals': meals.map((m) => m.toJson()).toList(),
      'waterLogs': waterLogs.map((w) => w.toJson()).toList(),
      'feelings': feelings.map((f) => f.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static final RegExp _dateKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static BackupPayload parse(String raw) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw const BackupFormatException('Selected file is not valid JSON.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const BackupFormatException('Invalid GutBook backup structure.');
    }

    final app = decoded['app'];
    if (app != appIdentifier) {
      throw const BackupFormatException(
        'This file does not look like a GutBook backup.',
      );
    }

    final schemaVersion = decoded['schemaVersion'];
    if (schemaVersion is! int ||
        schemaVersion < 1 ||
        schemaVersion > currentSchemaVersion) {
      throw const BackupFormatException(
        'Unsupported GutBook backup version.',
      );
    }

    final rawMeals = decoded['meals'];
    final rawWater = decoded['waterLogs'];
    if (rawMeals is! List || rawWater is! List) {
      throw const BackupFormatException(
        'Backup file is missing meals or waterLogs data.',
      );
    }

    final meals = <BackupMealRecord>[];
    for (final entry in rawMeals) {
      if (entry is! Map<String, dynamic>) {
        throw const BackupFormatException('Invalid meal entry in backup.');
      }
      final dateKey = entry['dateKey'];
      final mealTypeKey = entry['mealType'];
      final loggedAtMs = entry['loggedAtMs'];
      final rawFoods = entry['foods'];
      if (dateKey is! String ||
          !_dateKeyPattern.hasMatch(dateKey) ||
          mealTypeKey is! String ||
          loggedAtMs is! int ||
          rawFoods is! List) {
        throw const BackupFormatException('Malformed meal fields in backup.');
      }

      final foods = <FoodItemDraft>[];
      for (final food in rawFoods) {
        if (food is! Map<String, dynamic>) {
          throw const BackupFormatException('Invalid food item in backup.');
        }
        final name = food['name'];
        final portion = food['portion'];
        if (name is! String || name.trim().isEmpty) continue;
        foods.add(
          FoodItemDraft(
            name: name.trim(),
            portion: portion is String ? portion.trim() : '',
          ),
        );
      }

      meals.add(
        BackupMealRecord(
          dateKey: dateKey,
          mealType: MealType.fromKey(mealTypeKey),
          loggedAtMs: loggedAtMs,
          foods: foods,
          feeling: FeelingType.fromKey(entry['feeling'] as String?),
          notes: entry['notes'] as String?,
          createdAtMs: entry['createdAtMs'] as int?,
          updatedAtMs: entry['updatedAtMs'] as int?,
        ),
      );
    }

    final waterLogs = <BackupWaterRecord>[];
    for (final entry in rawWater) {
      if (entry is! Map<String, dynamic>) {
        throw const BackupFormatException('Invalid water entry in backup.');
      }
      final dateKey = entry['dateKey'];
      final glasses = entry['glasses'];
      final targetGlasses = entry['targetGlasses'];
      if (dateKey is! String ||
          !_dateKeyPattern.hasMatch(dateKey) ||
          glasses is! int) {
        throw const BackupFormatException('Malformed water log in backup.');
      }
      waterLogs.add(
        BackupWaterRecord(
          dateKey: dateKey,
          glasses: glasses.clamp(0, 20),
          targetGlasses:
              targetGlasses is int ? targetGlasses.clamp(1, 20) : WaterLog.defaultTarget,
          updatedAtMs: entry['updatedAtMs'] as int?,
        ),
      );
    }

    final feelings = <BackupFeelingRecord>[];
    final rawFeelings = decoded['feelings'];
    if (rawFeelings != null) {
      if (rawFeelings is! List) {
        throw const BackupFormatException(
          'Malformed feelings list in backup.',
        );
      }
      for (final entry in rawFeelings) {
        if (entry is! Map<String, dynamic>) {
          throw const BackupFormatException('Invalid feeling entry in backup.');
        }
        final dateKey = entry['dateKey'];
        final loggedAtMs = entry['loggedAtMs'];
        final feeling = FeelingType.fromKey(entry['feeling'] as String?);
        if (dateKey is! String ||
            !_dateKeyPattern.hasMatch(dateKey) ||
            loggedAtMs is! int ||
            feeling == null) {
          throw const BackupFormatException(
            'Malformed feeling fields in backup.',
          );
        }
        feelings.add(
          BackupFeelingRecord(
            dateKey: dateKey,
            loggedAtMs: loggedAtMs,
            feeling: feeling,
            notes: entry['notes'] as String?,
            createdAtMs: entry['createdAtMs'] as int?,
            updatedAtMs: entry['updatedAtMs'] as int?,
          ),
        );
      }
    }

    return BackupPayload(
      schemaVersion: schemaVersion,
      exportedAtIso: (decoded['exportedAt'] as String?) ?? '',
      meals: meals,
      waterLogs: waterLogs,
      feelings: feelings,
    );
  }
}

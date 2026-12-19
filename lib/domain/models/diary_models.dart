enum MealType {
  breakfast(key: 'breakfast', label: 'Breakfast', sortOrder: 0),
  lunch(key: 'lunch', label: 'Lunch', sortOrder: 1),
  snack(key: 'snack', label: 'Snack', sortOrder: 2),
  dinner(key: 'dinner', label: 'Dinner', sortOrder: 3);

  const MealType({
    required this.key,
    required this.label,
    required this.sortOrder,
  });

  final String key;
  final String label;
  final int sortOrder;

  static MealType fromKey(String key) {
    return MealType.values.firstWhere(
      (type) => type.key == key,
      orElse: () => MealType.snack,
    );
  }

  static MealType forTime(DateTime dt) {
    final hour = dt.hour;
    if (hour >= 5 && hour < 11) return MealType.breakfast;
    if (hour >= 12 && hour < 15) return MealType.lunch;
    if (hour >= 19 && hour < 23) return MealType.dinner;
    return MealType.snack;
  }
}

enum FeelingType {
  good(key: 'good', label: 'Good', isDiscomfort: false),
  fine(key: 'fine', label: 'Fine', isDiscomfort: false),
  bloated(key: 'bloated', label: 'Bloated', isDiscomfort: true),
  heartburn(key: 'heartburn', label: 'Heartburn', isDiscomfort: true),
  tired(key: 'tired', label: 'Tired', isDiscomfort: false),
  stillHungry(key: 'still_hungry', label: 'Still hungry', isDiscomfort: false);

  const FeelingType({
    required this.key,
    required this.label,
    required this.isDiscomfort,
  });

  final String key;
  final String label;
  final bool isDiscomfort;

  static FeelingType? fromKey(String? key) {
    if (key == null || key.isEmpty) return null;
    for (final value in FeelingType.values) {
      if (value.key == key) return value;
    }
    return null;
  }
}

class FoodItem {
  const FoodItem({
    required this.id,
    required this.name,
    required this.portion,
    required this.sortOrder,
  });

  final int id;
  final String name;
  final String portion;
  final int sortOrder;

  String get displayLabel {
    final trimmedPortion = portion.trim();
    if (trimmedPortion.isEmpty) return name;
    return '$name · $trimmedPortion';
  }
}

class FoodItemDraft {
  const FoodItemDraft({
    required this.name,
    required this.portion,
  });

  final String name;
  final String portion;
}

class FeelingEntry {
  const FeelingEntry({
    required this.id,
    required this.dateKey,
    required this.loggedAt,
    required this.feeling,
    this.notes,
  });

  final int id;
  final String dateKey;
  final DateTime loggedAt;
  final FeelingType feeling;
  final String? notes;
}

class MealEntry {
  const MealEntry({
    required this.id,
    required this.dateKey,
    required this.mealType,
    required this.loggedAt,
    required this.foods,
    this.feeling,
    this.notes,
  });

  final int id;
  final String dateKey;
  final MealType mealType;
  final DateTime loggedAt;
  final List<FoodItem> foods;
  final FeelingType? feeling;
  final String? notes;

  String get summaryFoods => foods.map((f) => f.name).join(', ');
}

class WaterLog {
  const WaterLog({
    required this.dateKey,
    required this.glasses,
    this.targetGlasses = defaultTarget,
  });

  static const int defaultTarget = 8;
  static const int minTarget = 1;
  static const int maxTarget = 20;

  final String dateKey;
  final int glasses;
  final int targetGlasses;
}

class DayDiary {
  const DayDiary({
    required this.dateKey,
    required this.meals,
    required this.waterLog,
    this.feelings = const [],
  });

  final String dateKey;
  final List<MealEntry> meals;
  final WaterLog waterLog;
  final List<FeelingEntry> feelings;

  bool get isLogged => meals.isNotEmpty || feelings.isNotEmpty;

  List<FeelingEntry> get orderedFeelings {
    final list = List<FeelingEntry>.from(feelings)
      ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
    return list;
  }

  List<MealEntry> mealsForType(MealType type) {
    final matching = meals.where((m) => m.mealType == type).toList()
      ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
    return matching;
  }

  MealEntry? singleMealForType(MealType type) {
    final matching = mealsForType(type);
    return matching.isEmpty ? null : matching.first;
  }

  List<MealEntry> get orderedMeals {
    final list = List<MealEntry>.from(meals)
      ..sort((a, b) {
        final byType = a.mealType.sortOrder.compareTo(b.mealType.sortOrder);
        if (byType != 0) return byType;
        return a.loggedAt.compareTo(b.loggedAt);
      });
    return list;
  }
}

class NotificationSlot {
  const NotificationSlot({
    required this.id,
    required this.hour,
    required this.minute,
    required this.title,
    required this.body,
    required this.enabled,
  });

  final int id;
  final int hour;
  final int minute;
  final String title;
  final String body;
  final bool enabled;
}

class UserProfile {
  const UserProfile({
    this.name = '',
    this.age = '',
    this.notes = '',
    this.waterTarget = WaterLog.defaultTarget,
  });

  final String name;
  final String age;
  final String notes;
  final int waterTarget;

  bool get isEmpty =>
      name.trim().isEmpty && age.trim().isEmpty && notes.trim().isEmpty;

  UserProfile copyWith({
    String? name,
    String? age,
    String? notes,
    int? waterTarget,
  }) {
    return UserProfile(
      name: name ?? this.name,
      age: age ?? this.age,
      notes: notes ?? this.notes,
      waterTarget: waterTarget ?? this.waterTarget,
    );
  }
}

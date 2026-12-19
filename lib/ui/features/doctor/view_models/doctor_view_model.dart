import 'package:flutter/foundation.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';

class DoctorDaySection {
  const DoctorDaySection({
    required this.dateKey,
    required this.date,
    required this.meals,
    required this.waterGlasses,
    this.waterTargetGlasses = WaterLog.defaultTarget,
    this.feelings = const [],
  });

  final String dateKey;
  final DateTime date;
  final List<MealEntry> meals;
  final int waterGlasses;
  final int waterTargetGlasses;
  final List<FeelingEntry> feelings;
}

class DoctorReportData {
  const DoctorReportData({
    required this.lookbackDays,
    required this.startDate,
    required this.endDate,
    required this.loggedDaysCount,
    required this.sections,
    required this.averageWaterGlasses,
    this.waterTargetGlasses = WaterLog.defaultTarget,
    required this.includePortions,
    required this.includeFeeling,
    required this.includeWater,
    required this.includeNotes,
  });

  final int lookbackDays;
  final DateTime startDate;
  final DateTime endDate;
  final int loggedDaysCount;
  final List<DoctorDaySection> sections;
  final double? averageWaterGlasses;
  final int waterTargetGlasses;
  final bool includePortions;
  final bool includeFeeling;
  final bool includeWater;
  final bool includeNotes;

  String get rangeLabel => DateKey.formatDateRangeLabel(startDate, endDate);
}

class DoctorViewModel extends ChangeNotifier {
  DoctorViewModel({
    required this._repository,
    DateTime Function()? nowProvider,
  })  : _nowProvider = nowProvider ?? DateTime.now {
    _repository.addListener(_onRepoChanged);
  }

  final DiaryRepository _repository;
  final DateTime Function() _nowProvider;

  int _lookbackDays = 7;
  int get lookbackDays => _lookbackDays;

  bool _includePortions = true;
  bool get includePortions => _includePortions;

  bool _includeFeeling = true;
  bool get includeFeeling => _includeFeeling;

  bool _includeWater = true;
  bool get includeWater => _includeWater;

  bool _includeNotes = false;
  bool get includeNotes => _includeNotes;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  bool _isExporting = false;
  bool get isExporting => _isExporting;

  DoctorReportData? _report;
  DoctorReportData? get report => _report;

  Future<void> load() async {
    final now = _nowProvider();
    final endDate = DateTime(now.year, now.month, now.day);
    final startDate = DateTime(
      endDate.year,
      endDate.month,
      endDate.day - (_lookbackDays - 1),
    );

    final startKey = DateKey.fromDate(startDate);
    final endKey = DateKey.fromDate(endDate);

    final results = await Future.wait([
      _repository.getMealsInRange(startKey, endKey),
      _repository.getFeelingsInRange(startKey, endKey),
      _repository.getWaterLogsInRange(startKey, endKey),
      _repository.getWaterTarget(),
    ]);

    final meals = results[0] as List<MealEntry>;
    final feelings = results[1] as List<FeelingEntry>;
    final waterMap = results[2] as Map<String, WaterLog>;
    final waterTarget = results[3] as int;

    final mealsByDate = <String, List<MealEntry>>{};
    for (final meal in meals) {
      mealsByDate.putIfAbsent(meal.dateKey, () => []).add(meal);
    }

    final feelingsByDate = <String, List<FeelingEntry>>{};
    for (final feeling in feelings) {
      feelingsByDate.putIfAbsent(feeling.dateKey, () => []).add(feeling);
    }

    final sortedKeys = <String>{
      ...mealsByDate.keys,
      ...feelingsByDate.keys,
    }.toList()
      ..sort((a, b) => b.compareTo(a));

    final sections = sortedKeys.map((key) {
      final dayMeals = (mealsByDate[key] ?? <MealEntry>[])
        ..sort((a, b) {
          final byType = a.mealType.sortOrder.compareTo(b.mealType.sortOrder);
          if (byType != 0) return byType;
          return a.loggedAt.compareTo(b.loggedAt);
        });
      final dayFeelings = (feelingsByDate[key] ?? <FeelingEntry>[])
        ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
      return DoctorDaySection(
        dateKey: key,
        date: DateKey.parse(key),
        meals: dayMeals,
        waterGlasses: waterMap[key]?.glasses ?? 0,
        waterTargetGlasses: waterMap[key]?.targetGlasses ?? waterTarget,
        feelings: dayFeelings,
      );
    }).toList();

    final waterDays = waterMap.values.where((w) => w.glasses > 0).toList();
    double? avgWater;
    if (waterDays.isNotEmpty) {
      final total = waterDays.fold<int>(0, (sum, w) => sum + w.glasses);
      avgWater = total / waterDays.length;
    }

    _report = DoctorReportData(
      lookbackDays: _lookbackDays,
      startDate: startDate,
      endDate: endDate,
      loggedDaysCount: sortedKeys.length,
      sections: sections,
      averageWaterGlasses: avgWater,
      waterTargetGlasses: waterTarget,
      includePortions: _includePortions,
      includeFeeling: _includeFeeling,
      includeWater: _includeWater,
      includeNotes: _includeNotes,
    );
    _isLoading = false;
    notifyListeners();
  }

  void setLookbackDays(int days) {
    if (_lookbackDays == days) return;
    _lookbackDays = days;
    load();
  }

  void togglePortions() {
    _includePortions = !_includePortions;
    load();
  }

  void toggleFeeling() {
    _includeFeeling = !_includeFeeling;
    load();
  }

  void toggleWater() {
    _includeWater = !_includeWater;
    load();
  }

  void toggleNotes() {
    _includeNotes = !_includeNotes;
    load();
  }

  void setExporting(bool value) {
    _isExporting = value;
    notifyListeners();
  }

  void _onRepoChanged() {
    load();
  }

  @override
  void dispose() {
    _repository.removeListener(_onRepoChanged);
    super.dispose();
  }
}

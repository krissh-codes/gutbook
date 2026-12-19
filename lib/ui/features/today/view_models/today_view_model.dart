import 'package:flutter/foundation.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';

class TodayViewModel extends ChangeNotifier {
  TodayViewModel({
    required this._repository,
    DateTime Function()? nowProvider,
  })  : _nowProvider = nowProvider ?? DateTime.now {
    _repository.addListener(_onRepoChanged);
  }

  final DiaryRepository _repository;
  final DateTime Function() _nowProvider;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  DateTime _today = DateTime.now();
  DateTime get today => _today;

  MealType get featuredMealType => MealType.forTime(_today);

  DayDiary? _diary;
  DayDiary? get diary => _diary;

  int _streak = 0;
  int get streak => _streak;

  String _userName = '';

  String get greeting {
    final hour = _today.hour;
    final prefix = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    final trimmedName = _userName.trim();
    if (trimmedName.isEmpty) return prefix;
    return '$prefix, $trimmedName';
  }

  bool _disposed = false;

  Future<void> load() async {
    _today = _nowProvider();
    final todayKey = DateKey.fromDate(_today);
    final results = await Future.wait([
      _repository.getDayDiary(todayKey),
      _repository.getAllLoggedDateKeys(),
      _repository.getUserProfile(),
    ]);
    if (_disposed) return;
    _diary = results[0] as DayDiary;
    final loggedKeys = results[1] as Set<String>;
    final profile = results[2] as UserProfile;
    _userName = profile.name;
    _streak = StreakCalculator.calculate(
      loggedDateKeys: loggedKeys,
      todayKey: todayKey,
    );
    _isLoading = false;
    notifyListeners();
  }

  Future<void> setWaterGlasses(int glasses) async {
    final todayKey = DateKey.fromDate(_today);
    await _repository.setWaterGlasses(todayKey, glasses);
  }

  Future<void> incrementWater() async {
    final current = _diary?.waterLog.glasses ?? 0;
    await setWaterGlasses(current + 1);
  }

  Future<void> decrementWater() async {
    final current = _diary?.waterLog.glasses ?? 0;
    if (current <= 0) return;
    await setWaterGlasses(current - 1);
  }

  void _onRepoChanged() {
    load();
  }

  @override
  void dispose() {
    _disposed = true;
    _repository.removeListener(_onRepoChanged);
    super.dispose();
  }
}

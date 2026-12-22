import 'package:flutter/foundation.dart';
import 'package:gutbook/core/utils/date_utils.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';

class HistoryViewModel extends ChangeNotifier {
  HistoryViewModel({
    required this._repository,
    DateTime Function()? nowProvider,
  })  : _nowProvider = nowProvider ?? DateTime.now {
    final now = _nowProvider();
    _focusedMonth = DateTime(now.year, now.month, 1);
    _selectedDateKey = DateKey.fromDate(now);
    _repository.addListener(_onRepoChanged);
  }

  final DiaryRepository _repository;
  final DateTime Function() _nowProvider;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  late DateTime _focusedMonth;
  DateTime get focusedMonth => _focusedMonth;

  late String _selectedDateKey;
  String get selectedDateKey => _selectedDateKey;

  Set<String> _loggedDateKeys = const {};
  Set<String> get loggedDateKeys => _loggedDateKeys;

  String? _earliestLoggedDateKey;
  String? get earliestLoggedDateKey => _earliestLoggedDateKey;

  DayDiary? _selectedDayDiary;
  DayDiary? get selectedDayDiary => _selectedDayDiary;

  DateTime get todayDate {
    final now = _nowProvider();
    return DateTime(now.year, now.month, now.day);
  }

  String get todayKey => DateKey.fromDate(todayDate);

  bool get canGoToNextMonth {
    final now = todayDate;
    return _focusedMonth.year < now.year ||
        (_focusedMonth.year == now.year && _focusedMonth.month < now.month);
  }

  bool _disposed = false;

  Future<void> load() async {
    final results = await Future.wait([
      _repository.getAllCompleteMealDateKeys(),
      _repository.getEarliestLoggedDateKey(),
      _repository.getDayDiary(_selectedDateKey),
    ]);
    if (_disposed) return;
    _loggedDateKeys = results[0] as Set<String>;
    _earliestLoggedDateKey = results[1] as String?;
    _selectedDayDiary = results[2] as DayDiary;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> selectDate(DateTime date) async {
    if (date.isAfter(todayDate)) return;
    _selectedDateKey = DateKey.fromDate(date);
    _selectedDayDiary = await _repository.getDayDiary(_selectedDateKey);
    notifyListeners();
  }

  void previousMonth() {
    _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
    notifyListeners();
  }

  void nextMonth() {
    if (!canGoToNextMonth) return;
    _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
    notifyListeners();
  }

  bool isMissedDay(String dateKey) {
    if (_earliestLoggedDateKey == null) return false;
    if (dateKey.compareTo(todayKey) >= 0) return false;
    if (dateKey.compareTo(_earliestLoggedDateKey!) < 0) return false;
    return !_loggedDateKeys.contains(dateKey);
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

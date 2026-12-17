import 'package:flutter/foundation.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';

typedef ReminderSyncCallback = Future<void> Function(
  List<NotificationSlot> slots,
);

class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel({
    required this._repository,
    this._onSyncReminders,
  });

  final DiaryRepository _repository;
  final ReminderSyncCallback? _onSyncReminders;

  bool _isLoading = true;
  bool get isLoading => _isLoading;

  List<NotificationSlot> _slots = const [];
  List<NotificationSlot> get slots => _slots;

  UserProfile _userProfile = const UserProfile();
  UserProfile get userProfile => _userProfile;

  String? _syncWarning;
  String? get syncWarning => _syncWarning;

  Future<void> load() async {
    final results = await Future.wait([
      _repository.getNotificationSlots(),
      _repository.getUserProfile(),
    ]);
    _slots = results[0] as List<NotificationSlot>;
    _userProfile = results[1] as UserProfile;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> saveUserProfile(UserProfile profile) async {
    await _repository.saveUserProfile(profile);
    _userProfile = await _repository.getUserProfile();
    notifyListeners();
  }

  Future<void> toggleSlot(NotificationSlot slot, bool enabled) async {
    await _repository.setNotificationSlotEnabled(slot.id, enabled);
    await _reloadAndSync();
  }

  Future<void> saveSlot({
    int? id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    bool enabled = true,
  }) async {
    await _repository.saveNotificationSlot(
      id: id,
      hour: hour,
      minute: minute,
      title: title,
      body: body,
      enabled: enabled,
    );
    await _reloadAndSync();
  }

  Future<void> deleteSlot(int id) async {
    await _repository.deleteNotificationSlot(id);
    await _reloadAndSync();
  }

  Future<void> _reloadAndSync() async {
    _slots = await _repository.getNotificationSlots();
    _syncWarning = null;
    if (_onSyncReminders != null) {
      try {
        await _onSyncReminders(_slots);
      } catch (e) {
        _syncWarning = 'Saved locally, but could not refresh OS alarm: $e';
      }
    }
    notifyListeners();
  }
}

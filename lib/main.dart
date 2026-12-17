import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/core/notifications/notification_service.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/data/services/update_service.dart';
import 'package:gutbook/ui/core/theme/app_colors.dart';
import 'package:gutbook/ui/core/theme/app_theme.dart';
import 'package:gutbook/ui/features/settings/view_models/settings_view_model.dart';
import 'package:gutbook/ui/features/shell/gutbook_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: AppColors.canvas,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  final database = GutBookDatabase();
  final repository = DiaryRepository(database: database);

  final notifications = NotificationService();
  try {
    final slots = await repository.getNotificationSlots();
    await notifications.syncDailyReminders(slots);
  } catch (e) {
    debugPrint('Notification scheduling skipped: $e');
  }

  runApp(
    GutBookApp(
      repository: repository,
      onSyncReminders: notifications.syncDailyReminders,
    ),
  );
}

class GutBookApp extends StatelessWidget {
  const GutBookApp({
    super.key,
    required this.repository,
    this.nowProvider,
    this.onSyncReminders,
    this.updateService,
    this.checkUpdatesOnStart = true,
  });

  final DiaryRepository repository;
  final DateTime Function()? nowProvider;
  final ReminderSyncCallback? onSyncReminders;
  final UpdateService? updateService;
  final bool checkUpdatesOnStart;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GutBook',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      home: GutBookShell(
        repository: repository,
        nowProvider: nowProvider,
        onSyncReminders: onSyncReminders,
        updateService: updateService,
        checkUpdatesOnStart: checkUpdatesOnStart,
      ),
    );
  }
}

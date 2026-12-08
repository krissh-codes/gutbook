# GutBook

An offline-first Flutter food and gut diary app for Android. Log meals, portions, post-meal feelings, and daily water intake locally, review past days, and export a clean PDF summary for doctor visits.

## Screenshots

<table>
  <tr>
    <td align="center">
      <img src="docs/screenshots/today.jpg" alt="Today diary screen" width="260" /><br />
      <sub><strong>Today</strong> — Meals, snacks & water</sub>
    </td>
    <td align="center">
      <img src="docs/screenshots/doctor.jpg" alt="Doctor export screen" width="260" /><br />
      <sub><strong>Doctor</strong> — Live report preview & PDF export</sub>
    </td>
    <td align="center">
      <img src="docs/screenshots/settings.jpg" alt="Settings screen" width="260" /><br />
      <sub><strong>Settings</strong> — Reminders & JSON backup</sub>
    </td>
  </tr>
</table>

## Features

- **Today Diary**: Log Breakfast, Lunch, multiple daily Snacks, and Dinner with food items, optional portions, notes, and post-meal feelings (`Good`, `Fine`, `Bloated`, `Heartburn`, `Tired`, `Still hungry`).
- **Water Tracking**: Track daily water intake (default target: 8 glasses).
- **History**: Browse past days' entries and add or edit meals for any date.
- **Doctor PDF Export**: Build an A4 food diary report with configurable lookback range and toggles for portions, feelings, water intake, and notes. Save to Android Downloads or share directly.
- **Swipeable Navigation**: Docked bottom navigation bar with swipeable tab transitions (`Today`, `History`, `Doctor`) and a quick-add `+` action for logging meals.
- **Daily Reminders**: Local notification check-ins (defaulting to 10:00 AM, 12:00 PM, 2:00 PM, 6:00 PM, and 10:00 PM) that can be added, edited, or toggled on/off in Settings.
- **Backup & Restore**: Export your full diary as a portable `.json` file (share or save) and import a backup to merge with or replace existing entries.
- **Offline Storage**: All data is stored locally on-device in SQLite (`sqflite`)—no account or internet connection required.

## Tech Stack

- **Framework**: Flutter (Dart SDK `^3.12.2`)
- **Database**: `sqflite` (with `sqflite_common_ffi` for unit tests)
- **PDF & Sharing**: `pdf`, `share_plus`, `open_filex`
- **Notifications**: `flutter_local_notifications`, `timezone`, `flutter_timezone`
- **Typography**: `Fredoka` (and `Nunito-Italic`) bundled under `assets/fonts/`

## Project Structure

```text
lib/
├── core/
│   ├── db/              # SQLite database setup (GutBookDatabase)
│   ├── notifications/   # Local daily reminder scheduling (NotificationService)
│   └── utils/           # Date key & formatting helpers
├── data/
│   └── repositories/    # DiaryRepository for meals, water logs, and reminder slots
├── domain/
│   └── models/          # MealEntry, FoodItem, FeelingType, WaterLog, DayDiary
├── ui/
│   ├── core/            # AppColors, AppTheme, shared icons & widgets
│   └── features/
│       ├── shell/       # GutBookShell (PageView + docked bottom bar)
│       ├── today/       # TodayScreen & TodayViewModel
│       ├── history/     # HistoryScreen & HistoryViewModel
│       ├── log_meal/    # LogMealSheet modal for adding/editing meals
│       ├── doctor/      # DoctorScreen, DoctorViewModel, PDF builder & Downloads saver
│       └── settings/    # SettingsScreen, SettingsViewModel & BackupRestoreSection
└── main.dart
```

## Getting Started

1. **Install dependencies**

   ```sh
   flutter pub get
   ```

2. **Run the app**

   ```sh
   flutter run
   ```

3. **Run tests**

   ```sh
   flutter test
   ```

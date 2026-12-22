import 'package:flutter_test/flutter_test.dart';
import 'package:gutbook/core/db/gutbook_database.dart';
import 'package:gutbook/data/repositories/diary_repository.dart';
import 'package:gutbook/domain/models/diary_models.dart';
import 'package:gutbook/ui/features/history/view_models/history_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late GutBookDatabase db;
  late DiaryRepository repo;
  late HistoryViewModel viewModel;

  setUp(() async {
    db = GutBookDatabase(
      databaseFactory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    repo = DiaryRepository(database: db);
    viewModel = HistoryViewModel(
      repository: repo,
      nowProvider: () => DateTime(2026, 12, 10, 12, 0),
    );
  });

  tearDown(() async {
    viewModel.dispose();
    await db.close();
  });

  test('calendar marks days missing any main meal as missed / not logged',
      () async {
    // Dec 5: only dinner logged -> not logged, marked missed
    await repo.saveMeal(
      dateKey: '2026-12-05',
      mealType: MealType.dinner,
      loggedAt: DateTime(2026, 12, 5, 20, 0),
      foods: const [FoodItemDraft(name: 'Khichdi', portion: '1 bowl')],
    );

    // Dec 6: all 3 main meals logged -> logged, not missed
    await repo.saveMeal(
      dateKey: '2026-12-06',
      mealType: MealType.breakfast,
      loggedAt: DateTime(2026, 12, 6, 8, 30),
      foods: const [FoodItemDraft(name: 'Poha', portion: '1 bowl')],
    );
    await repo.saveMeal(
      dateKey: '2026-12-06',
      mealType: MealType.lunch,
      loggedAt: DateTime(2026, 12, 6, 13, 0),
      foods: const [FoodItemDraft(name: 'Dal rice', portion: '1 plate')],
    );
    await repo.saveMeal(
      dateKey: '2026-12-06',
      mealType: MealType.dinner,
      loggedAt: DateTime(2026, 12, 6, 20, 0),
      foods: const [FoodItemDraft(name: 'Roti sabzi', portion: '2')],
    );

    // Dec 7: nothing logged -> not logged, marked missed
    // Dec 8: only feeling logged -> not logged, marked missed
    await repo.saveFeeling(
      dateKey: '2026-12-08',
      loggedAt: DateTime(2026, 12, 8, 14, 0),
      feeling: FeelingType.fine,
    );

    await viewModel.load();

    // Days before earliest logged date (Dec 4) are neither logged nor missed
    expect(viewModel.loggedDateKeys.contains('2026-12-04'), isFalse);
    expect(viewModel.isMissedDay('2026-12-04'), isFalse);

    // Dec 5 (only dinner) -> not logged & missed
    expect(viewModel.loggedDateKeys.contains('2026-12-05'), isFalse);
    expect(viewModel.isMissedDay('2026-12-05'), isTrue);

    // Dec 6 (all 3 main meals) -> logged & not missed
    expect(viewModel.loggedDateKeys.contains('2026-12-06'), isTrue);
    expect(viewModel.isMissedDay('2026-12-06'), isFalse);

    // Dec 7 (empty) -> not logged & missed
    expect(viewModel.loggedDateKeys.contains('2026-12-07'), isFalse);
    expect(viewModel.isMissedDay('2026-12-07'), isTrue);

    // Dec 8 (only feeling) -> not logged & missed
    expect(viewModel.loggedDateKeys.contains('2026-12-08'), isFalse);
    expect(viewModel.isMissedDay('2026-12-08'), isTrue);
  });
}

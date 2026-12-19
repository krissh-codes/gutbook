import 'package:flutter/foundation.dart';
import 'package:gutbook/core/db/db_factory.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class GutBookDatabase {
  GutBookDatabase({
    this._databaseFactory,
    this._customPath,
  });

  static const int _version = 5;
  static const String _dbName = 'gutbook.db';

  final DatabaseFactory? _databaseFactory;
  final String? _customPath;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final factory = _databaseFactory ?? defaultDatabaseFactory;
    final path = _customPath ??
        (kIsWeb ? _dbName : p.join(await factory.getDatabasesPath(), _dbName));

    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _version,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createSchema(db);
          await _seedNotificationSlots(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _migrateV1ToV2(db);
          }
          if (oldVersion < 3) {
            await _migrateV2ToV3(db);
          }
          if (oldVersion < 4) {
            await _migrateV3ToV4(db);
          }
          if (oldVersion < 5) {
            await _migrateV4ToV5(db);
          }
        },
      ),
    );
  }

  Future<void> _migrateV1ToV2(Database db) async {
    await db.execute('PRAGMA foreign_keys = OFF');
    try {
      await db.transaction((txn) async {
        await txn.execute('''
          CREATE TABLE meals_v2 (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date_key TEXT NOT NULL,
            meal_type TEXT NOT NULL,
            logged_at INTEGER NOT NULL,
            feeling TEXT,
            notes TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await txn.execute('''
          INSERT INTO meals_v2 (id, date_key, meal_type, logged_at, feeling, notes, created_at, updated_at)
          SELECT id, date_key, meal_type, logged_at, feeling, notes, created_at, updated_at FROM meals
        ''');
        await txn.execute('DROP TABLE meals');
        await txn.execute('ALTER TABLE meals_v2 RENAME TO meals');
        await txn.execute('CREATE INDEX idx_meals_date_key ON meals(date_key)');
      });
    } finally {
      await db.execute('PRAGMA foreign_keys = ON');
    }
  }

  Future<void> _migrateV2ToV3(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        name TEXT NOT NULL DEFAULT '',
        age TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        updated_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _migrateV3ToV4(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS feeling_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date_key TEXT NOT NULL,
        logged_at INTEGER NOT NULL,
        feeling TEXT NOT NULL,
        notes TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_feeling_logs_date_key ON feeling_logs(date_key)',
    );
  }

  Future<void> _migrateV4ToV5(Database db) async {
    await db.execute(
      'ALTER TABLE user_profile ADD COLUMN water_target INTEGER NOT NULL DEFAULT 8',
    );
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE meals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date_key TEXT NOT NULL,
        meal_type TEXT NOT NULL,
        logged_at INTEGER NOT NULL,
        feeling TEXT,
        notes TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE food_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        meal_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        portion TEXT NOT NULL,
        sort_order INTEGER NOT NULL,
        FOREIGN KEY (meal_id) REFERENCES meals(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE water_logs (
        date_key TEXT PRIMARY KEY,
        glasses INTEGER NOT NULL,
        target_glasses INTEGER NOT NULL DEFAULT 8,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE notification_slots (
        id INTEGER PRIMARY KEY,
        hour INTEGER NOT NULL,
        minute INTEGER NOT NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        enabled INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE user_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        name TEXT NOT NULL DEFAULT '',
        age TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        water_target INTEGER NOT NULL DEFAULT 8,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE feeling_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date_key TEXT NOT NULL,
        logged_at INTEGER NOT NULL,
        feeling TEXT NOT NULL,
        notes TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_meals_date_key ON meals(date_key)');
    await db.execute('CREATE INDEX idx_food_items_meal_id ON food_items(meal_id)');
    await db.execute(
      'CREATE INDEX idx_feeling_logs_date_key ON feeling_logs(date_key)',
    );
  }

  Future<void> _seedNotificationSlots(Database db) async {
    const slots = [
      (
        id: 101,
        hour: 10,
        minute: 0,
        title: 'Morning check-in',
        body: 'Did you log breakfast and your morning water?',
      ),
      (
        id: 102,
        hour: 12,
        minute: 0,
        title: 'Hydration check',
        body: 'Time for a glass of water before lunch.',
      ),
      (
        id: 103,
        hour: 14,
        minute: 0,
        title: 'Lunch diary',
        body: 'Log what you had for lunch and how your gut feels.',
      ),
      (
        id: 104,
        hour: 18,
        minute: 0,
        title: 'Evening check-in',
        body: 'Had an evening snack or chai? Tap to log it.',
      ),
      (
        id: 105,
        hour: 22,
        minute: 0,
        title: 'Wrap up today',
        body: 'Log dinner and finish your daily water count.',
      ),
    ];

    for (final slot in slots) {
      await db.insert('notification_slots', {
        'id': slot.id,
        'hour': slot.hour,
        'minute': slot.minute,
        'title': slot.title,
        'body': slot.body,
        'enabled': 1,
      });
    }
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}

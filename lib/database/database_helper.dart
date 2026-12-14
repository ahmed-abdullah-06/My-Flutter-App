import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'database_tables.dart';
import 'interaction_seed_data.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static const databaseName = 'medtime_plus.db';
  static const _databaseVersion = 4;
  Database? _database;

  Future<Database> get database async {
    _database ??= await _openDatabase();
    return _database!;
  }

  /// Closes the open database so the file can be replaced (e.g. restore).
  Future<void> close() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }

  Future<Database> _openDatabase() async {
    final path = join(await getDatabasesPath(), databaseName);
    return openDatabase(
      path,
      version: _databaseVersion,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await _createBaseTables(db);
        await _createV2Tables(db);
        await _createV3Indexes(db);
        await _seedInteractionCatalog(db);
      },
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) await _upgradeToV2(db);
        if (oldVersion < 3) await _upgradeToV3(db);
        if (oldVersion < 4) await _upgradeToV4(db);
      },
    );
  }

  /// Creates the original four tables with the v2 columns already in place,
  /// so a fresh install and an upgraded install end up with the same schema.
  Future<void> _createBaseTables(Database db) async {
    await db.execute('''
      CREATE TABLE ${DatabaseTables.userProfile} (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        email TEXT,
        age INTEGER,
        relation TEXT,
        emergency_contact TEXT,
        blood_group TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE ${DatabaseTables.medicines} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER NOT NULL DEFAULT 1,
        medicine_name TEXT NOT NULL,
        strength TEXT,
        medicine_type TEXT,
        instructions TEXT,
        start_date TEXT,
        end_date TEXT,
        stock_quantity REAL,
        stock_unit TEXT,
        dose_quantity REAL,
        low_stock_threshold REAL,
        is_active INTEGER NOT NULL DEFAULT 1,
        schedule_type TEXT NOT NULL DEFAULT 'fixed',
        interval_hours INTEGER,
        weekdays TEXT,
        is_as_needed INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE ${DatabaseTables.reminders} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER NOT NULL,
        reminder_time TEXT NOT NULL,
        is_enabled INTEGER NOT NULL DEFAULT 1,
        notification_id INTEGER UNIQUE,
        FOREIGN KEY (medicine_id) REFERENCES ${DatabaseTables.medicines}(id)
          ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE ${DatabaseTables.doseLogs} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER NOT NULL DEFAULT 1,
        medicine_id INTEGER NOT NULL,
        scheduled_at TEXT NOT NULL,
        action_at TEXT,
        status TEXT NOT NULL,
        quantity_taken REAL,
        UNIQUE (medicine_id, scheduled_at),
        FOREIGN KEY (medicine_id) REFERENCES ${DatabaseTables.medicines}(id)
          ON DELETE CASCADE
      )
    ''');
  }

  /// Adds v2 columns in place. ALTER TABLE never rewrites rows, so all
  /// existing profiles, medicines, reminders and dose logs are preserved.
  ///
  /// SQLite has no `ADD COLUMN IF NOT EXISTS`; the column check makes a
  /// retry safe if an earlier upgrade was interrupted halfway through.
  Future<void> _upgradeToV2(Database db) async {
    await _addColumnIfMissing(
      db,
      DatabaseTables.userProfile,
      'relation',
      'TEXT',
    );
    await _addColumnIfMissing(
      db,
      DatabaseTables.userProfile,
      'emergency_contact',
      'TEXT',
    );
    await _addColumnIfMissing(
      db,
      DatabaseTables.userProfile,
      'blood_group',
      'TEXT',
    );

    await _addColumnIfMissing(
      db,
      DatabaseTables.medicines,
      'profile_id',
      'INTEGER NOT NULL DEFAULT 1',
    );
    await _addColumnIfMissing(
      db,
      DatabaseTables.medicines,
      'schedule_type',
      'TEXT NOT NULL DEFAULT \'fixed\'',
    );
    await _addColumnIfMissing(
      db,
      DatabaseTables.medicines,
      'interval_hours',
      'INTEGER',
    );
    await _addColumnIfMissing(db, DatabaseTables.medicines, 'weekdays', 'TEXT');
    await _addColumnIfMissing(
      db,
      DatabaseTables.medicines,
      'is_as_needed',
      'INTEGER NOT NULL DEFAULT 0',
    );

    await _createV2Tables(db);
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final columns = (await db.rawQuery('PRAGMA table_info($table)'))
        .map((row) => row['name'] as String)
        .toSet();
    if (columns.contains(column)) return;
    await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
  }

  /// Adds multi-profile identifiers in place.
  ///
  /// Medicines already carried a `profile_id` from v2. Dose logs gain one so
  /// history and statistics can be filtered without an extra join, and rows
  /// created before this version inherit the profile of their medicine.
  Future<void> _upgradeToV3(Database db) async {
    await _addColumnIfMissing(
      db,
      DatabaseTables.doseLogs,
      'profile_id',
      'INTEGER NOT NULL DEFAULT 1',
    );
    await db.execute('''
      UPDATE ${DatabaseTables.doseLogs}
      SET profile_id = COALESCE(
        (SELECT profile_id FROM ${DatabaseTables.medicines}
          WHERE ${DatabaseTables.medicines}.id = ${DatabaseTables.doseLogs}.medicine_id),
        1
      )
    ''');
    await _createV3Indexes(db);
  }

  Future<void> _createV3Indexes(Database db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_medicines_profile_id '
      'ON ${DatabaseTables.medicines}(profile_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_dose_logs_profile_id '
      'ON ${DatabaseTables.doseLogs}(profile_id)',
    );
  }

  /// Rebuilds `interaction_rules` so it can hold the built-in, name-based
  /// reference list and then fills that list.
  ///
  /// v3 stored only per-medicine rows linked by `medicine_id`, which cannot
  /// describe a generic pair such as warfarin + aspirin. Existing rows are
  /// copied across with the linked medicine names filled in; in practice the
  /// table was never written to before v4, so the copy is a safety net.
  Future<void> _upgradeToV4(Database db) async {
    final columns = (await db.rawQuery(
      'PRAGMA table_info(${DatabaseTables.interactionRules})',
    )).map((row) => row['name'] as String).toSet();

    if (!columns.contains('medicine_name') || !columns.contains('is_seeded')) {
      await db.execute(
        'ALTER TABLE ${DatabaseTables.interactionRules} '
        'RENAME TO interaction_rules_old',
      );
      await _createInteractionRulesTable(db);
      await db.execute('''
        INSERT OR IGNORE INTO ${DatabaseTables.interactionRules} (
          id, medicine_id, medicine_name, interacting_medicine_id,
          interacting_medicine_name, interacting_substance, severity,
          description, source, is_active, is_seeded, created_at
        )
        SELECT old.id, old.medicine_id, med.medicine_name,
               old.interacting_medicine_id, other.medicine_name,
               old.interacting_substance, old.severity, old.description,
               old.source, old.is_active, 0, old.created_at
        FROM interaction_rules_old old
        LEFT JOIN ${DatabaseTables.medicines} med ON med.id = old.medicine_id
        LEFT JOIN ${DatabaseTables.medicines} other
          ON other.id = old.interacting_medicine_id
      ''');
      await db.execute('DROP TABLE interaction_rules_old');
    }

    // A retry after an interrupted upgrade may leave the renamed table behind.
    await db.execute('DROP TABLE IF EXISTS interaction_rules_old');
    await _seedInteractionCatalog(db);
  }

  /// Inserts the built-in reference list when it is missing.
  ///
  /// Called from `onCreate`, from the v4 upgrade and by
  /// [ensureInteractionCatalogSeeded] so a database cleared or partially
  /// seeded by an earlier run still gets the full list. The partial unique
  /// index makes the insert safe to repeat.
  Future<void> _seedInteractionCatalog(DatabaseExecutor db) async {
    final existing = Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM ${DatabaseTables.interactionRules} '
        'WHERE is_seeded = 1',
      ),
    );
    if ((existing ?? 0) > 0) return;

    final now = DateTime.now().toIso8601String();
    final batch = db.batch();
    for (final interaction in interactionSeedData) {
      batch.insert(DatabaseTables.interactionRules, {
        'medicine_name': interaction.medicine,
        'interacting_medicine_name': interaction.interactingMedicine,
        'severity': interaction.severity,
        'description': interaction.description,
        'source': 'Built-in reference list',
        'is_active': 1,
        'is_seeded': 1,
        'created_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await batch.commit(noResult: true);
  }

  /// Public, idempotent hook used by the interaction service when a database
  /// predates the built-in list or was only partially seeded.
  Future<void> ensureInteractionCatalogSeeded() async {
    final db = await database;
    await _seedInteractionCatalog(db);
  }

  Future<void> _createInteractionRulesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.interactionRules} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER,
        medicine_name TEXT,
        interacting_medicine_id INTEGER,
        interacting_medicine_name TEXT,
        interacting_substance TEXT,
        severity TEXT NOT NULL DEFAULT 'moderate',
        description TEXT NOT NULL,
        source TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        is_seeded INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        FOREIGN KEY (medicine_id) REFERENCES ${DatabaseTables.medicines}(id)
          ON DELETE CASCADE,
        FOREIGN KEY (interacting_medicine_id) REFERENCES ${DatabaseTables.medicines}(id)
          ON DELETE SET NULL
      )
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_interaction_rules_seed_pair '
      'ON ${DatabaseTables.interactionRules}'
      '(medicine_name, interacting_medicine_name) WHERE is_seeded = 1',
    );
  }

  /// New tables are created by both onCreate and onUpgrade, so the modern
  /// schema is identical whether the database was upgraded or created fresh.
  Future<void> _createV2Tables(Database db) async {
    // profile_id is a logical link to user_profile.id (normally 1). No FK is
    // declared because SQLite cannot add a foreign key with ALTER TABLE, and
    // rows may be written before the single profile exists.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.vitalsLogs} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER NOT NULL DEFAULT 1,
        recorded_at TEXT NOT NULL,
        vital_type TEXT NOT NULL,
        value REAL NOT NULL,
        secondary_value REAL,
        unit TEXT,
        note TEXT,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.symptomLogs} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER NOT NULL DEFAULT 1,
        medicine_id INTEGER,
        dose_log_id INTEGER,
        symptom TEXT NOT NULL,
        severity INTEGER,
        recorded_at TEXT NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY (medicine_id) REFERENCES ${DatabaseTables.medicines}(id)
          ON DELETE SET NULL,
        FOREIGN KEY (dose_log_id) REFERENCES ${DatabaseTables.doseLogs}(id)
          ON DELETE SET NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.doctors} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER NOT NULL DEFAULT 1,
        name TEXT NOT NULL,
        specialty TEXT,
        phone TEXT,
        email TEXT,
        clinic TEXT,
        address TEXT,
        note TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.appointments} (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        profile_id INTEGER NOT NULL DEFAULT 1,
        doctor_id INTEGER,
        title TEXT NOT NULL,
        scheduled_at TEXT NOT NULL,
        location TEXT,
        note TEXT,
        status TEXT NOT NULL DEFAULT 'scheduled',
        reminder_minutes_before INTEGER,
        created_at TEXT NOT NULL,
        FOREIGN KEY (doctor_id) REFERENCES ${DatabaseTables.doctors}(id)
          ON DELETE SET NULL
      )
    ''');
    await _createInteractionRulesTable(db);
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.appSettings} (
        "key" TEXT PRIMARY KEY,
        "value" TEXT,
        updated_at TEXT NOT NULL
      )
    ''');
  }
}

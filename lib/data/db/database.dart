import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get db async {
    return _db ??= await _open();
  }

  Future<Database> _open() async {
    DatabaseFactory factory;
    String dbPath;

    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      factory = databaseFactoryFfi;
      final dir = await getApplicationSupportDirectory();
      dbPath = p.join(dir.path, 'tragamonedas.db');
    } else {
      factory = databaseFactory;
      final dir = await getApplicationDocumentsDirectory();
      dbPath = p.join(dir.path, 'tragamonedas.db');
    }

    return factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: (db, v) async {
          await db.execute('''
            CREATE TABLE wallet (
              id INTEGER PRIMARY KEY CHECK (id = 1),
              credits INTEGER NOT NULL,
              last_reward_claimed INTEGER,
              last_seen_wall INTEGER,
              ad_reward_day TEXT,
              ad_rewards_claimed INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.execute('''
            CREATE TABLE spins (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              ts INTEGER NOT NULL,
              total_bet INTEGER NOT NULL,
              prize INTEGER NOT NULL,
              was_event INTEGER NOT NULL,
              event_type TEXT,
              spin_kind TEXT NOT NULL DEFAULT 'normal'
            )
          ''');
          await db.insert('wallet', {'id': 1, 'credits': 2000});
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              'ALTER TABLE wallet ADD COLUMN last_reward_claimed INTEGER',
            );
            await db.execute(
              'ALTER TABLE wallet ADD COLUMN last_seen_wall INTEGER',
            );
          }
          if (oldVersion < 3) {
            await db.execute(
              'ALTER TABLE wallet ADD COLUMN ad_reward_day TEXT',
            );
            await db.execute(
              'ALTER TABLE wallet ADD COLUMN ad_rewards_claimed INTEGER NOT NULL DEFAULT 0',
            );
          }
          if (oldVersion < 4) {
            await db.execute(
              "ALTER TABLE spins ADD COLUMN spin_kind TEXT NOT NULL DEFAULT 'normal'",
            );
          }
        },
      ),
    );
  }
}

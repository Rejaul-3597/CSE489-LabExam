import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// One local SQLite database = the single source of truth for the UI.
/// The UI and the WorkManager worker both read/write it.
class AppDatabase {
  static Future<Database>? _future;

  static Future<Database> get() => _future ??= _open();

  static const _landmarkCols = '''
    id INTEGER PRIMARY KEY,
    title TEXT NOT NULL,
    lat REAL NOT NULL,
    lon REAL NOT NULL,
    image TEXT NOT NULL DEFAULT '',
    visit_count INTEGER NOT NULL DEFAULT 0,
    avg_distance REAL NOT NULL DEFAULT 0,
    score REAL NOT NULL DEFAULT 0
  ''';

  static Future<Database> _open() async {
    final dir = await getDatabasesPath();
    return openDatabase(
      p.join(dir, 'landmarks.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('CREATE TABLE landmarks($_landmarkCols)');
        // Landmarks soft-deleted from this app (kept so they can be restored).
        await db.execute('CREATE TABLE trash($_landmarkCols)');
        await db.execute('''
          CREATE TABLE visits(
            local_id INTEGER PRIMARY KEY AUTOINCREMENT,
            landmark_id INTEGER NOT NULL,
            landmark_title TEXT NOT NULL,
            user_lat REAL NOT NULL,
            user_lon REAL NOT NULL,
            created_at INTEGER NOT NULL,
            status TEXT NOT NULL,
            job_id INTEGER,
            distance REAL,
            error TEXT
          )
        ''');
      },
    );
  }
}

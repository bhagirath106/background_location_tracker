import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/location_model.dart';

abstract class LocationLocalDataSource {
  Future<void> cacheLocation(LocationModel locationToCache);
  Future<List<LocationModel>> getLastLocations();
}

class LocationLocalDataSourceImpl implements LocationLocalDataSource {
  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'location_tracker.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE locations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            latitude REAL,
            longitude REAL,
            timestamp INTEGER,
            accuracy REAL
          )
        ''');
      },
    );
  }

  @override
  Future<void> cacheLocation(LocationModel locationToCache) async {
    final db = await database;
    await db.insert('locations', locationToCache.toMap());
  }

  @override
  Future<List<LocationModel>> getLastLocations() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'locations',
      orderBy: 'timestamp DESC',
    );
    return List.generate(maps.length, (i) => LocationModel.fromMap(maps[i]));
  }
}

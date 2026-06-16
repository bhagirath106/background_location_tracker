import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/location_model.dart';
import 'package:flutter/material.dart';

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
        debugPrint('LocationLocalDataSource: Creating locations table...');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS locations (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            latitude REAL,
            longitude REAL,
            timestamp INTEGER,
            accuracy REAL
          )
        ''');
      },
      onOpen: (db) async {
        debugPrint('LocationLocalDataSource: Database opened');
      },
    );
  }

  @override
  Future<void> cacheLocation(LocationModel locationToCache) async {
    try {
      final db = await database;
      final map = locationToCache.toMap();
      // Remove id if it's null to let sqflite handle autoincrement
      if (map['id'] == null) {
        map.remove('id');
      }
      await db.insert('locations', map);
      debugPrint('LocationLocalDataSource: Location cached successfully');
    } catch (e) {
      debugPrint('LocationLocalDataSource: Error caching location: $e');
      rethrow;
    }
  }

  @override
  Future<List<LocationModel>> getLastLocations() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'locations',
      orderBy: 'timestamp DESC',
    );
    debugPrint(
      'LocationLocalDataSource: Found ${maps.length} locations in database',
    );
    return List.generate(maps.length, (i) => LocationModel.fromMap(maps[i]));
  }
}

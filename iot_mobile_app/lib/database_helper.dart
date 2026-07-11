import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class TemperatureRecord {
  final int? id;
  final String locationName;
  final double temperature;
  final String timeCategory; // Morning, Afternoon, Night
  final int month;
  final String timestamp;

  TemperatureRecord({
    this.id,
    required this.locationName,
    required this.temperature,
    required this.timeCategory,
    required this.month,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'location_name': locationName,
      'temperature': temperature,
      'time_category': timeCategory,
      'month': month,
      'timestamp': timestamp,
    };
  }

  factory TemperatureRecord.fromMap(Map<String, dynamic> map) {
    return TemperatureRecord(
      id: map['id'],
      locationName: map['location_name'],
      temperature: map['temperature'],
      timeCategory: map['time_category'],
      month: map['month'],
      timestamp: map['timestamp'],
    );
  }
}

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;

  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'iot.db');
    return await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute(
          '''
          CREATE TABLE temperature_records(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            location_name TEXT,
            temperature REAL,
            time_category TEXT,
            month INTEGER,
            timestamp TEXT
          )
          ''');
        await db.execute('''
          CREATE TABLE saved_places(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT,
            latitude REAL,
            longitude REAL
          )
          ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
           await db.execute('''
            CREATE TABLE IF NOT EXISTS saved_places(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT,
              latitude REAL,
              longitude REAL
            )
          ''');
        }
      },
    );
  }

  Future<int> insertRecord(TemperatureRecord record) async {
    final db = await database;
    return await db.insert('temperature_records', record.toMap());
  }

  Future<List<TemperatureRecord>> getAllRecords() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('temperature_records');
    return List.generate(maps.length, (i) {
      return TemperatureRecord.fromMap(maps[i]);
    });
  }

  Future<List<TemperatureRecord>> getRecordsByLocation(String locationName) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'temperature_records',
      where: 'location_name = ?',
      whereArgs: [locationName],
    );
    return List.generate(maps.length, (i) {
      return TemperatureRecord.fromMap(maps[i]);
    });
  }

  // --- New Methods for Saved Places ---

  Future<int> insertPlace(String name, double lat, double lng) async {
    final db = await database;
    return await db.insert(
      'saved_places',
      {'name': name, 'latitude': lat, 'longitude': lng},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getSavedPlaces() async {
    final db = await database;
    return await db.query('saved_places');
  }
}

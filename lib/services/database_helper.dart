import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  // This replaces "initDB" - it is the entry point for the database
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('site_ops.db'); // Calls the internal init
    return _database!;
  }

  // Logic to define the file path and open the connection
  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB, // References the separate creation function
    );
  }

  // This handles the actual SQL table creation
  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE local_reports (
        report_id TEXT PRIMARY KEY, --TEXT for UUIDs
        date TEXT,
        author TEXT,
        climate TEXT,
        site_name TEXT, 
        project_id TEXT, 
        labor_entries TEXT, 
        equipments TEXT, 
        consumable_materials TEXT, 
        transport_logs TEXT, 
        image_paths TEXT, 
        tasks_completed TEXT, 
        is_synced INTEGER DEFAULT 0
      )
    ''');

    await db.execute(
      'CREATE TABLE cache_projects (id TEXT PRIMARY KEY, name TEXT, address TEXT, is_active INTEGER)',
    );
    await db.execute(
      'CREATE TABLE cache_staff (id TEXT PRIMARY KEY, full_name TEXT, employment_type TEXT, agency_name TEXT, role TEXT)',
    );
    await db.execute(
      'CREATE TABLE cache_materials (id TEXT PRIMARY KEY, name TEXT, current_stock REAL, unit TEXT)',
    );
    await db.execute(
      'CREATE TABLE cache_equipment (id TEXT PRIMARY KEY, model TEXT, internal_code TEXT, status TEXT, renter_name TEXT, is_internal INTEGER)',
    );
  }

  Future<void> saveMasterCache(
    String table,
    List<Map<String, dynamic>> data,
  ) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.delete(table);
      for (var item in data) {
        await txn.insert(table, item);
      }
    });
  }

  Future<List<Map<String, dynamic>>> getMasterCache(String table) async {
    final db = await instance.database;
    return await db.query(table);
  }

  // Helper method to insert the form data
  Future<int> insertReport(Map<String, dynamic> row) async {
    final db = await instance.database;
    return await db.insert('local_reports', row);
  }
}

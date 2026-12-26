import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../models/edu_models.dart';

class DbService {
  static final DbService instance = DbService._();
  DbService._();

  Database? _db;

  Future<Directory> get _appDir async => await getApplicationDocumentsDirectory();

  Future<Directory> get _filesDir async {
    final dir = Directory(p.join((await _appDir).path, 'edu_files'));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<String> get _dbPath async => p.join((await _appDir).path, 'edu_organizer.db');

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await openDatabase(
      await _dbPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE folders (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            color_value INTEGER NOT NULL,
            parent_id INTEGER,
            is_locked INTEGER DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE files (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            file_path TEXT NOT NULL,
            file_type TEXT NOT NULL,
            folder_id INTEGER,
            tags TEXT,
            notes TEXT,
            is_favorite INTEGER DEFAULT 0,
            in_print_basket INTEGER DEFAULT 0,
            linked_file_id INTEGER,
            created_at TEXT NOT NULL,
            last_opened_at TEXT,
            FOREIGN KEY (folder_id) REFERENCES folders (id) ON DELETE SET NULL
          )
        ''');
        await _createV2Tables(db);

        await db.insert('folders', {'name': 'أوراق عمل', 'color_value': 0xFF1E6B7B, 'parent_id': null, 'is_locked': 0});
        await db.insert('folders', {'name': 'نماذج امتحانية', 'color_value': 0xFF2E7D32, 'parent_id': null, 'is_locked': 0});
        await db.insert('folders', {'name': 'نوط وملخصات', 'color_value': 0xFF6A1B9A, 'parent_id': null, 'is_locked': 0});
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _safeAddColumn(db, 'folders', 'parent_id INTEGER');
          await _safeAddColumn(db, 'folders', 'is_locked INTEGER DEFAULT 0');
          await _safeAddColumn(db, 'files', 'in_print_basket INTEGER DEFAULT 0');
          await _safeAddColumn(db, 'files', 'linked_file_id INTEGER');
          await _createV2Tables(db);
        }
      },
    );
    return _db!;
  }

  Future<void> _safeAddColumn(Database db, String table, String columnDef) async {
    try {
      await db.execute('ALTER TABLE $table ADD COLUMN $columnDef');
    } catch (_) {}
  }

  Future<void> _createV2Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS teaching_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        file_id INTEGER NOT NULL,
        place_name TEXT NOT NULL,
        section_name TEXT,
        given_date TEXT NOT NULL,
        notes TEXT,
        FOREIGN KEY (file_id) REFERENCES files (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS schedule_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day_of_week INTEGER NOT NULL,
        time_text TEXT NOT NULL,
        title TEXT NOT NULL,
        folder_id INTEGER
      )
    ''');
  }

  // --- إدارة المجلدات ---
  Future<List<CategoryFolder>> getFolders() async {
    final db = await database;
    final rows = await db.query('folders', orderBy: 'id ASC');
    return rows.map(CategoryFolder.fromMap).toList();
  }

  Future<int> insertFolder(CategoryFolder folder) async {
    final db = await database;
    return db.insert('folders', folder.toMap());
  }

  Future<void> updateFolder(CategoryFolder folder) async {
    final db = await database;
    await db.update('folders', folder.toMap(), where: 'id = ?', whereArgs: [folder.id]);
  }

  Future<void> deleteFolder(int id) async {
    final db = await database;
    await db.update('folders', {'parent_id': null}, where: 'parent_id = ?', whereArgs: [id]);
    await db.update('files', {'folder_id': null}, where: 'folder_id = ?', whereArgs: [id]);
    await db.delete('folders', where: 'id = ?', whereArgs: [id]);
  }

  // --- إدارة الملفات ---
  Future<String> copyFileToLocalStorage(String sourcePath) async {
    final targetDir = await _filesDir;
    final ext = p.extension(sourcePath);
    final uniqueName = '${DateTime.now().millisecondsSinceEpoch}$ext';
    final destPath = p.join(targetDir.path, uniqueName);
    await File(sourcePath).copy(destPath);
    return destPath;
  }

  Future<List<EduFile>> getFiles() async {
    final db = await database;
    final rows = await db.query('files', orderBy: 'created_at DESC');
    return rows.map(EduFile.fromMap).toList();
  }

  Future<int> insertFile(EduFile file) async {
    final db = await database;
    return db.insert('files', file.toMap());
  }

  Future<void> updateFile(EduFile file) async {
    final db = await database;
    await db.update('files', file.toMap(), where: 'id = ?', whereArgs: [file.id]);
  }

  Future<void> deleteFile(EduFile file) async {
    final db = await database;
    await db.update('files', {'linked_file_id': null}, where: 'linked_file_id = ?', whereArgs: [file.id]);
    await db.delete('teaching_logs', where: 'file_id = ?', whereArgs: [file.id]);
    await db.delete('files', where: 'id = ?', whereArgs: [file.id]);
    final localFile = File(file.filePath);
    if (await localFile.exists()) {
      await localFile.delete();
    }
  }

  Future<void> markOpened(EduFile file) async {
    await updateFile(file.copyWith(lastOpenedAt: DateTime.now()));
  }

  Future<void> clearPrintBasket() async {
    final db = await database;
    await db.update('files', {'in_print_basket': 0});
  }

  // --- سجل الإعطاء للشعب والمعاهد ---
  Future<List<TeachingLog>> getLogsForFile(int fileId) async {
    final db = await database;
    final rows = await db.query(
      'teaching_logs',
      where: 'file_id = ?',
      whereArgs: [fileId],
      orderBy: 'id DESC',
    );
    return rows.map(TeachingLog.fromMap).toList();
  }

  Future<int> insertTeachingLog(TeachingLog log) async {
    final db = await database;
    return db.insert('teaching_logs', log.toMap());
  }

  Future<void> deleteTeachingLog(int id) async {
    final db = await database;
    await db.delete('teaching_logs', where: 'id = ?', whereArgs: [id]);
  }

  // --- جدول الحصص ---
  Future<List<ScheduleItem>> getScheduleItems() async {
    final db = await database;
    final rows = await db.query('schedule_items', orderBy: 'day_of_week ASC, time_text ASC');
    return rows.map(ScheduleItem.fromMap).toList();
  }

  Future<int> insertScheduleItem(ScheduleItem item) async {
    final db = await database;
    return db.insert('schedule_items', item.toMap());
  }

  Future<void> deleteScheduleItem(int id) async {
    final db = await database;
    await db.delete('schedule_items', where: 'id = ?', whereArgs: [id]);
  }

  // --- النسخ الاحتياطي والاستعادة (ZIP) ---
  Future<String> createBackupZip() async {
    final appDir = await _appDir;
    final tempDir = await getTemporaryDirectory();
    final zipPath = p.join(
      tempDir.path,
      'edu_backup_${DateTime.now().millisecondsSinceEpoch}.zip',
    );

    final encoder = ZipFileEncoder();
    encoder.create(zipPath);

    final dbFile = File(await _dbPath);
    if (await dbFile.exists()) {
      encoder.addFile(dbFile, 'edu_organizer.db');
    }

    final filesFolder = await _filesDir;
    if (await filesFolder.exists()) {
      await for (final entity in filesFolder.list(recursive: true)) {
        if (entity is File) {
          final relPath = p.relative(entity.path, from: appDir.path);
          encoder.addFile(entity, relPath);
        }
      }
    }

    encoder.close();
    return zipPath;
  }

  Future<void> restoreBackupZip(String zipFilePath) async {
    if (_db != null) {
      await _db!.close();
      _db = null;
    }

    final appDir = await _appDir;
    final bytes = await File(zipFilePath).readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    for (final file in archive) {
      final outPath = p.join(appDir.path, file.name);
      if (file.isFile) {
        final outFile = File(outPath);
        await outFile.create(recursive: true);
        await outFile.writeAsBytes(file.content as List<int>);
      } else {
        await Directory(outPath).create(recursive: true);
      }
    }

    await database;
  }
}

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
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE folders (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            color_value INTEGER NOT NULL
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
            created_at TEXT NOT NULL,
            last_opened_at TEXT,
            FOREIGN KEY (folder_id) REFERENCES folders (id) ON DELETE SET NULL
          )
        ''');
        // مجلدات افتراضية مرنة قابلة للتعديل أو الحذف
        await db.insert('folders', {'name': 'أوراق عمل', 'color_value': 0xFF1E6B7B});
        await db.insert('folders', {'name': 'نماذج امتحانية', 'color_value': 0xFF2E7D32});
        await db.insert('folders', {'name': 'نوط وملخصات', 'color_value': 0xFF6A1B9A});
      },
    );
    return _db!;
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

  Future<void> deleteFolder(int id) async {
    final db = await database;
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
    await db.delete('files', where: 'id = ?', whereArgs: [file.id]);
    final localFile = File(file.filePath);
    if (await localFile.exists()) {
      await localFile.delete();
    }
  }

  Future<void> markOpened(EduFile file) async {
    await updateFile(file.copyWith(lastOpenedAt: DateTime.now()));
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

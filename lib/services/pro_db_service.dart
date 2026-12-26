import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class ProDbService {
  static final ProDbService instance = ProDbService._();
  ProDbService._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final path = p.join(dir.path, 'ha_organizer_pro.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        // 1. الشعب والصفوف
        await db.execute('''
          CREATE TABLE classes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            institute TEXT NOT NULL,
            hourly_rate REAL DEFAULT 0
          )
        ''');

        // 2. الطلاب داخل كل شعبة
        await db.execute('''
          CREATE TABLE students (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            class_id INTEGER NOT NULL,
            name TEXT NOT NULL,
            notes TEXT DEFAULT '',
            FOREIGN KEY (class_id) REFERENCES classes (id) ON DELETE CASCADE
          )
        ''');

        // 3. سجل الحضور والوظائف والعلامات
        await db.execute('''
          CREATE TABLE student_records (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            student_id INTEGER NOT NULL,
            date_text TEXT NOT NULL,
            present INTEGER DEFAULT 1,
            homework_done INTEGER DEFAULT 1,
            grade REAL,
            note TEXT DEFAULT '',
            FOREIGN KEY (student_id) REFERENCES students (id) ON DELETE CASCADE
          )
        ''');

        // 4. متتبع إنجاز الدروس لكل شعبة
        await db.execute('''
          CREATE TABLE lessons (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            class_id INTEGER NOT NULL,
            title TEXT NOT NULL,
            is_done INTEGER DEFAULT 0,
            done_date TEXT DEFAULT '',
            FOREIGN KEY (class_id) REFERENCES classes (id) ON DELETE CASCADE
          )
        ''');

        // 5. حاسبة الحصص والمستحقات المالية
        await db.execute('''
          CREATE TABLE finance_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            institute TEXT NOT NULL,
            sessions_count REAL NOT NULL,
            rate REAL NOT NULL,
            paid_amount REAL DEFAULT 0,
            date_text TEXT NOT NULL,
            note TEXT DEFAULT ''
          )
        ''');

        // 6. بنك الأسئلة والأفكار
        await db.execute('''
          CREATE TABLE question_bank (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            unit_name TEXT NOT NULL,
            difficulty TEXT NOT NULL,
            content TEXT NOT NULL,
            image_path TEXT DEFAULT '',
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  // --- الشعب ---
  Future<List>> getClasses() async {
    final db = await database;
    return db.query('classes', orderBy: 'id DESC');
  }

  Future<int> addClass(String name, String institute, double rate) async {
    final db = await database;
    return db.insert('classes', {
      'name': name,
      'institute': institute,
      'hourly_rate': rate,
    });
  }

  Future<void> deleteClass(int id) async {
    final db = await database;
    await db.delete('classes', where: 'id = ?', whereArgs: [id]);
  }

  // --- الطلاب ---
  Future<List>> getStudents(int classId) async {
    final db = await database;
    return db.query('students', where: 'class_id = ?', whereArgs: [classId], orderBy: 'name ASC');
  }

  Future<int> addStudent(int classId, String name) async {
    final db = await database;
    return db.insert('students', {'class_id': classId, 'name': name});
  }

  Future<void> deleteStudent(int id) async {
    final db = await database;
    await db.delete('students', where: 'id = ?', whereArgs: [id]);
  }

  // --- سجل الحضور والعلامات ---
  Future<List>> getStudentRecords(int studentId) async {
    final db = await database;
    return db.query('student_records', where: 'student_id = ?', whereArgs: [studentId], orderBy: 'id DESC');
  }

  Future<int> addStudentRecord({
    required int studentId,
    required String dateText,
    required bool present,
    required bool homeworkDone,
    double? grade,
    String note = '',
  }) async {
    final db = await database;
    return db.insert('student_records', {
      'student_id': studentId,
      'date_text': dateText,
      'present': present ? 1 : 0,
      'homework_done': homeworkDone ? 1 : 0,
      'grade': grade,
      'note': note,
    });
  }

  // --- متتبع الدروس ---
  Future<List>> getLessons(int classId) async {
    final db = await database;
    return db.query('lessons', where: 'class_id = ?', whereArgs: [classId], orderBy: 'id ASC');
  }

  Future<int> addLesson(int classId, String title) async {
    final db = await database;
    return db.insert('lessons', {'class_id': classId, 'title': title, 'is_done': 0});
  }

  Future<void> toggleLesson(int id, bool isDone, String dateText) async {
    final db = await database;
    await db.update(
      'lessons',
      {'is_done': isDone ? 1 : 0, 'done_date': isDone ? dateText : ''},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteLesson(int id) async {
    final db = await database;
    await db.delete('lessons', where: 'id = ?', whereArgs: [id]);
  }

  // --- الحاسبة المالية ---
  Future<List>> getFinanceLogs() async {
    final db = await database;
    return db.query('finance_logs', orderBy: 'id DESC');
  }

  Future<int> addFinanceLog({
    required String institute,
    required double sessionsCount,
    required double rate,
    required double paidAmount,
    required String dateText,
    String note = '',
  }) async {
    final db = await database;
    return db.insert('finance_logs', {
      'institute': institute,
      'sessions_count': sessionsCount,
      'rate': rate,
      'paid_amount': paidAmount,
      'date_text': dateText,
      'note': note,
    });
  }

  Future<void> deleteFinanceLog(int id) async {
    final db = await database;
    await db.delete('finance_logs', where: 'id = ?', whereArgs: [id]);
  }

  // --- بنك الأسئلة ---
  Future<List>> getQuestions() async {
    final db = await database;
    return db.query('question_bank', orderBy: 'id DESC');
  }

  Future<int> addQuestion({
    required String unitName,
    required String difficulty,
    required String content,
    String imagePath = '',
  }) async {
    final db = await database;
    return db.insert('question_bank', {
      'unit_name': unitName,
      'difficulty': difficulty,
      'content': content,
      'image_path': imagePath,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteQuestion(int id) async {
    final db = await database;
    await db.delete('question_bank', where: 'id = ?', whereArgs: [id]);
  }
}

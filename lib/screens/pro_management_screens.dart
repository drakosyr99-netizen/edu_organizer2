import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../services/pro_db_service.dart';

class ProManagementHubScreen extends StatelessWidget {
  const ProManagementHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إدارة الشعب والمستحقات'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.groups_outlined), text: 'الشعب والطلاب'),
              Tab(icon: Icon(Icons.account_balance_wallet_outlined), text: 'الحاسبة المالية'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            ClassesListTab(),
            FinanceTab(),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 1. تبويب قائمة الشعب
// ==========================================
class ClassesListTab extends StatefulWidget {
  const ClassesListTab({super.key});

  @override
  State<ClassesListTab> createState() => _ClassesListTabState();
}

class _ClassesListTabState extends State<ClassesListTab> {
  final _db = ProDbService.instance;
  List> _classes = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await _db.getClasses();
    if (!mounted) return;
    setState(() => _classes = data);
  }

  Future<void> _showAddClassDialog() async {
    final nameCtrl = TextEditingController();
    final instCtrl = TextEditingController();
    final rateCtrl = TextEditingController(text: '0');

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة شعبة جديدة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'اسم الشعبة / الصف (مثال: بكالوريا علمي 1)'),
                autofocus: true,
              ),
              TextField(
                controller: instCtrl,
                decoration: const InputDecoration(labelText: 'المعهد / المدرسة'),
              ),
              TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'أجر الجلسة (اختياري)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              await _db.addClass(
                nameCtrl.text.trim(),
                instCtrl.text.trim().isEmpty ? 'عام' : instCtrl.text.trim(),
                double.tryParse(rateCtrl.text.trim()) ?? 0,
              );
              await _load();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _classes.isEmpty
          ? const Center(child: Text('لا توجد شعب مسجلة بعد. اضغط + لإضافة شعبة.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _classes.length,
              itemBuilder: (ctx, i) {
                final c = _classes[i];
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.school_outlined)),
                    title: Text(c['name']),
                    subtitle: Text(c['institute']),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        await _db.deleteClass(c['id']);
                        await _load();
                      },
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ClassDetailScreen(
                          classId: c['id'],
                          className: c['name'],
                          institute: c['institute'],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddClassDialog,
        icon: const Icon(Icons.add),
        label: const Text('شعبة جديدة'),
      ),
    );
  }
}

// ==========================================
// 2. تفاصيل الشعبة (الدروس + الطلاب والعلامات)
// ==========================================
class ClassDetailScreen extends StatefulWidget {
  final int classId;
  final String className;
  final String institute;

  const ClassDetailScreen({
    super.key,
    required this.classId,
    required this.className,
    required this.institute,
  });

  @override
  State<ClassDetailScreen> createState() => _ClassDetailScreenState();
}

class _ClassDetailScreenState extends State<ClassDetailScreen> {
  final _db = ProDbService.instance;
  List> _lessons = [];
  List> _students = [];
  final Set<int> _recentlyPickedStudentIds = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final lessons = await _db.getLessons(widget.classId);
    final students = await _db.getStudents(widget.classId);
    if (!mounted) return;
    setState(() {
      _lessons = lessons;
      _students = students;
    });
  }

  Future<void> _addLessonDialog() async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة درس / وحدة'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'مثال: النهايات والاستمرار'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              await _db.addLesson(widget.classId, ctrl.text.trim());
              await _loadAll();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  Future<void> _addStudentDialog() async {
    final ctrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة طالب للشعبة'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'اسم الطالب الثلاثي'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (ctrl.text.trim().isEmpty) return;
              await _db.addStudent(widget.classId, ctrl.text.trim());
              await _loadAll();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  void _pickRandomStudent() {
    if (_students.isEmpty) return;
    var pool = _students.where((s) => !_recentlyPickedStudentIds.contains(s['id'])).toList();
    if (pool.isEmpty) {
      _recentlyPickedStudentIds.clear();
      pool = List.from(_students);
    }
    final picked = pool[Random().nextInt(pool.length)];
    _recentlyPickedStudentIds.add(picked['id']);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الاختيار العشوائي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events_outlined, size: 48, color: Colors.amber),
            const SizedBox(height: 12),
            Text(
              picked['name'],
              style: Theme.of(ctx).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إغلاق')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              _pickRandomStudent();
            },
            child: const Text('اختيار آخر'),
          ),
        ],
      ),
    );
  }

  Future<void> _exportCsv() async {
    final buffer = StringBuffer('\uFEFF'); // UTF-8 BOM لدعم العربية في Excel
    buffer.writeln('اسم الطالب,عدد مرات الحضور,عدد مرات الغياب,معدل العلامات,آخر علامة');

    for (final s in _students) {
      final records = await _db.getStudentRecords(s['id']);
      final presentCount = records.where((r) => r['present'] == 1).length;
      final absentCount = records.where((r) => r['present'] == 0).length;
      final grades = records
          .map((r) => r['grade'])
          .where((g) => g != null)
          .map((g) => (g as num).toDouble())
          .toList();
      final avg = grades.isEmpty ? '-' : (grades.reduce((a, b) => a + b) / grades.length).toStringAsFixed(1);
      final lastGrade = grades.isEmpty ? '-' : grades.first.toStringAsFixed(1);
      buffer.writeln('"${s['name']}",$presentCount,$absentCount,$avg,$lastGrade');
    }

    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'كشف_${widget.className}.csv'));
    await file.writeAsString(buffer.toString(), encoding: utf8);
    await Share.shareXFiles([XFile(file.path)], text: 'كشف طلاب ${widget.className} - ${widget.institute}');
  }

  Future<void> _showAddRecordDialog(Map<String, dynamic> student) async {
    bool present = true;
    bool hwDone = true;
    final gradeCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final now = DateTime.now();
    final dateStr = '${now.year}/${now.month}/${now.day}';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text('تسجيل متابعة: ${student['name']}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('حاضر'),
                  value: present,
                  onChanged: (v) => setDlgState(() => present = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('أنجز الوظيفة'),
                  value: hwDone,
                  onChanged: (v) => setDlgState(() => hwDone = v),
                ),
                TextField(
                  controller: gradeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'علامة المذاكرة (اختياري)'),
                ),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'ملاحظة'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                await _db.addStudentRecord(
                  studentId: student['id'],
                  dateText: dateStr,
                  present: present,
                  homeworkDone: hwDone,
                  grade: double.tryParse(gradeCtrl.text.trim()),
                  note: noteCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                setState(() {});
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doneCount = _lessons.where((l) => l['is_done'] == 1).length;
    final progress = _lessons.isEmpty ? 0.0 : doneCount / _lessons.length;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${widget.className} (${widget.institute})'),
          actions: [
            IconButton(
              icon: const Icon(Icons.shuffle),
              tooltip: 'اختيار طالب عشوائي',
              onPressed: _pickRandomStudent,
            ),
            IconButton(
              icon: const Icon(Icons.file_download_outlined),
              tooltip: 'تصدير كشف Excel (CSV)',
              onPressed: _exportCsv,
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.checklist), text: 'إنجاز الدروس'),
              Tab(icon: Icon(Icons.people_outline), text: 'الطلاب والعلامات'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // تبويب الدروس
            Column(
              children: [
                if (_lessons.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('نسبة إنجاز المنهاج: ${(progress * 100).toStringAsFixed(0)}% ($doneCount / ${_lessons.length})'),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(value: progress),
                      ],
                    ),
                  ),
                Expanded(
                  child: _lessons.isEmpty
                      ? const Center(child: Text('أضف دروس المنهاج لمتابعة التقدم في هذه الشعبة'))
                      : ListView.builder(
                          itemCount: _lessons.length,
                          itemBuilder: (ctx, i) {
                            final l = _lessons[i];
                            final isDone = l['is_done'] == 1;
                            return CheckboxListTile(
                              value: isDone,
                              title: Text(
                                l['title'],
                                style: TextStyle(
                                  decoration: isDone ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              subtitle: (l['done_date'] as String? ?? '').isNotEmpty
                                  ? Text('أُنجز بتاريخ: ${l['done_date']}')
                                  : null,
                              secondary: IconButton(
                                icon: const Icon(Icons.delete_outline, size: 20),
                                onPressed: () async {
                                  await _db.deleteLesson(l['id']);
                                  await _loadAll();
                                },
                              ),
                              onChanged: (v) async {
                                final now = DateTime.now();
                                await _db.toggleLesson(
                                  l['id'],
                                  v ?? false,
                                  '${now.year}/${now.month}/${now.day}',
                                );
                                await _loadAll();
                              },
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _addLessonDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة درس جديد'),
                    ),
                  ),
                ),
              ],
            ),

            // تبويب الطلاب
            Column(
              children: [
                Expanded(
                  child: _students.isEmpty
                      ? const Center(child: Text('لا يوجد طلاب في هذه الشعبة بعد'))
                      : ListView.builder(
                          itemCount: _students.length,
                          itemBuilder: (ctx, i) {
                            final s = _students[i];
                            return FutureBuilder(
                              future: _db.getStudentRecords(s['id']),
                              builder: (ctx, snap) {
                                final recs = (snap.data as List?) ?? [];
                                final last = recs.isNotEmpty ? recs.first : null;
                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                  child: ListTile(
                                    title: Text(s['name']),
                                    subtitle: last == null
                                        ? const Text('لا توجد سجلات بعد')
                                        : Text(
                                            'آخر متابعة (${last['date_text']}): ${last['present'] == 1 ? "حاضر" : "غائب"}'
                                            '${last['grade'] != null ? " • العلامة: ${last['grade']}" : ""}',
                                          ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(Icons.add_task),
                                          tooltip: 'تسجيل حضور/علامة',
                                          onPressed: () => _showAddRecordDialog(s),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                          onPressed: () async {
                                            await _db.deleteStudent(s['id']);
                                            await _loadAll();
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _addStudentDialog,
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('إضافة طالب جديد'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// 3. تبويب الحاسبة المالية والمستحقات
// ==========================================
class FinanceTab extends StatefulWidget {
  const FinanceTab({super.key});

  @override
  State<FinanceTab> createState() => _FinanceTabState();
}

class _FinanceTabState extends State<FinanceTab> {
  final _db = ProDbService.instance;
  List> _logs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await _db.getFinanceLogs();
    if (!mounted) return;
    setState(() => _logs = data);
  }

  Future<void> _addLogDialog() async {
    final instCtrl = TextEditingController();
    final sessionsCtrl = TextEditingController(text: '1');
    final rateCtrl = TextEditingController();
    final paidCtrl = TextEditingController(text: '0');
    final noteCtrl = TextEditingController();
    final now = DateTime.now();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل جلسات / مستحقات'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: instCtrl,
                decoration: const InputDecoration(labelText: 'المعهد أو اسم الطالب الخصوصي'),
                autofocus: true,
              ),
              TextField(
                controller: sessionsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'عدد الجلسات / الساعات'),
              ),
              TextField(
                controller: rateCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'سعر الجلسة / الساعة'),
              ),
              TextField(
                controller: paidCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'المبلغ المستلم (المدفوع)'),
              ),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (instCtrl.text.trim().isEmpty) return;
              await _db.addFinanceLog(
                institute: instCtrl.text.trim(),
                sessionsCount: double.tryParse(sessionsCtrl.text.trim()) ?? 0,
                rate: double.tryParse(rateCtrl.text.trim()) ?? 0,
                paidAmount: double.tryParse(paidCtrl.text.trim()) ?? 0,
                dateText: '${now.year}/${now.month}/${now.day}',
                note: noteCtrl.text.trim(),
              );
              await _load();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    double totalDue = 0;
    double totalPaid = 0;
    for (final l in _logs) {
      totalDue += ((l['sessions_count'] as num).toDouble()) * ((l['rate'] as num).toDouble());
      totalPaid += (l['paid_amount'] as num).toDouble();
    }
    final remaining = totalDue - totalPaid;

    return Scaffold(
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(12),
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _miniStat('الإجمالي', totalDue.toStringAsFixed(0)),
                  _miniStat('المستلم', totalPaid.toStringAsFixed(0)),
                  _miniStat('المتبقي', remaining.toStringAsFixed(0)),
                ],
              ),
            ),
          ),
          Expanded(
            child: _logs.isEmpty
                ? const Center(child: Text('لا توجد سجلات مالية بعد'))
                : ListView.builder(
                    itemCount: _logs.length,
                    itemBuilder: (ctx, i) {
                      final l = _logs[i];
                      final due = (l['sessions_count'] as num).toDouble() * (l['rate'] as num).toDouble();
                      final paid = (l['paid_amount'] as num).toDouble();
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        child: ListTile(
                          title: Text('${l['institute']} (${l['date_text']})'),
                          subtitle: Text(
                            '${l['sessions_count']} جلسة × ${l['rate']} = ${due.toStringAsFixed(0)} | المستلم: ${paid.toStringAsFixed(0)}',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () async {
                              await _db.deleteFinanceLog(l['id']);
                              await _load();
                            },
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addLogDialog,
        icon: const Icon(Icons.add),
        label: const Text('تسجيل جلسات'),
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

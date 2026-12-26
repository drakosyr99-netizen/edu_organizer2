import 'dart:io';
import 'package:flutter/material.dart';
import '../models/edu_models.dart';
import '../services/db_service.dart';

const Map<int, String> arabicDays = {
  7: 'الأحد',
  1: 'الاثنين',
  2: 'الثلاثاء',
  3: 'الأربعاء',
  4: 'الخميس',
  5: 'الجمعة',
  6: 'السبت',
};

// 1. عارض الصور الداخلي مع التكبير والتصغير
class ImageViewerScreen extends StatelessWidget {
  final String title;
  final String filePath;

  const ImageViewerScreen({
    super.key,
    required this.title,
    required this.filePath,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, overflow: TextOverflow.ellipsis),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 5.0,
          child: Image.file(
            File(filePath),
            errorBuilder: (_, __, ___) => const Text(
              'تعذّر عرض الصورة',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

// 2. شاشة جدول الحصص الأسبوعي المرتبط بالمجلدات
class ScheduleScreen extends StatefulWidget {
  final List<CategoryFolder> folders;
  final void Function(int folderId) onOpenFolder;

  const ScheduleScreen({
    super.key,
    required this.folders,
    required this.onOpenFolder,
  });

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final _db = DbService.instance;
  List<ScheduleItem> _items = [];
  int _selectedDay = DateTime.now().weekday;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await _db.getScheduleItems();
    if (!mounted) return;
    setState(() => _items = items);
  }

  String _folderName(int? id) {
    if (id == null) return 'بدون مجلد مرتبط';
    for (final f in widget.folders) {
      if (f.id == id) return f.name;
    }
    return 'مجلد محذوف';
  }

  Future<void> _showAddDialog() async {
    final titleCtrl = TextEditingController();
    final timeCtrl = TextEditingController(text: '09:00');
    int day = _selectedDay;
    int? folderId;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('إضافة حصة جديدة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: day,
                  decoration: const InputDecoration(labelText: 'اليوم'),
                  items: arabicDays.entries
                      .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                      .toList(),
                  onChanged: (v) => setDlgState(() => day = v ?? day),
                ),
                TextField(
                  controller: timeCtrl,
                  decoration: const InputDecoration(labelText: 'الوقت (مثال: 10:30)'),
                ),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'اسم الحصة / المعهد / الصف'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  value: folderId,
                  decoration: const InputDecoration(labelText: 'ربط بمجلد ملفات'),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('بدون مجلد')),
                    ...widget.folders.map(
                      (f) => DropdownMenuItem<int?>(value: f.id, child: Text(f.name)),
                    ),
                  ],
                  onChanged: (v) => setDlgState(() => folderId = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) return;
                await _db.insertScheduleItem(
                  ScheduleItem(
                    dayOfWeek: day,
                    timeText: timeCtrl.text.trim(),
                    title: titleCtrl.text.trim(),
                    folderId: folderId,
                  ),
                );
                await _load();
                if (ctx.mounted) Navigator.pop(ctx);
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
    final dayItems = _items.where((e) => e.dayOfWeek == _selectedDay).toList();
    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            children: arabicDays.entries.map((e) {
              final isToday = e.key == DateTime.now().weekday;
              return Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text(isToday ? '${e.value} (اليوم)' : e.value),
                  selected: _selectedDay == e.key,
                  onSelected: (_) => setState(() => _selectedDay = e.key),
                ),
              );
            }).toList(),
          ),
        ),
        const Divider(height: 8),
        Expanded(
          child: dayItems.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('لا توجد حصص مسجلة في هذا اليوم'),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('إضافة حصة'),
                        onPressed: _showAddDialog,
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: dayItems.length,
                  itemBuilder: (ctx, i) {
                    final item = dayItems[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Text(item.timeText, style: const TextStyle(fontSize: 11)),
                        ),
                        title: Text(item.title),
                        subtitle: Text('المجلد: ${_folderName(item.folderId)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (item.folderId != null)
                              IconButton(
                                icon: const Icon(Icons.folder_open),
                                tooltip: 'فتح ملفات الحصة',
                                onPressed: () => widget.onOpenFolder(item.folderId!),
                              ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red),
                              onPressed: () async {
                                await _db.deleteScheduleItem(item.id!);
                                await _load();
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.add_alarm),
              label: const Text('إضافة حصة جديدة للجدول'),
              onPressed: _showAddDialog,
            ),
          ),
        ),
      ],
    );
  }
}

// 3. شاشة لوحة التحكم والإحصائيات
class DashboardScreen extends StatelessWidget {
  final List<EduFile> files;
  final List<CategoryFolder> folders;
  final void Function(int folderId) onOpenFolder;

  const DashboardScreen({
    super.key,
    required this.files,
    required this.folders,
    required this.onOpenFolder,
  });

  @override
  Widget build(BuildContext context) {
    final pdfCount = files.where((f) => f.fileType == 'pdf').length;
    final wordCount = files.where((f) => f.fileType == 'doc' || f.fileType == 'docx').length;
    final imgCount = files.where((f) => f.fileType == 'image').length;
    final favCount = files.where((f) => f.isFavorite).length;
    final printCount = files.where((f) => f.inPrintBasket).length;

    return Scaffold(
      appBar: AppBar(title: const Text('لوحة التحكم والإحصائيات')),
      body: FutureBuilder<List<ScheduleItem>>(
        future: DbService.instance.getScheduleItems(),
        builder: (ctx, snap) {
          final todayWeekday = DateTime.now().weekday;
          final todayClasses = (snap.data ?? [])
              .where((s) => s.dayOfWeek == todayWeekday)
              .toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('ملخص مكتبتك التعليمية', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.1,
                children: [
                  _statCard(context, 'إجمالي الملفات', '${files.length}', Icons.insert_drive_file),
                  _statCard(context, 'المجلدات', '${folders.length}', Icons.folder),
                  _statCard(context, 'ملفات PDF', '$pdfCount', Icons.picture_as_pdf),
                  _statCard(context, 'ملفات Word', '$wordCount', Icons.description),
                  _statCard(context, 'الصور والأوراق', '$imgCount', Icons.image),
                  _statCard(context, 'المفضلة / الطباعة', '$favCount / $printCount', Icons.star),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'حصص اليوم (${arabicDays[todayWeekday] ?? ""})',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (todayClasses.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('لا توجد حصص مسجلة لليوم في جدولك.'),
                  ),
                )
              else
                ...todayClasses.map(
                  (c) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.today),
                      title: Text(c.title),
                      subtitle: Text('الوقت: ${c.timeText}'),
                      trailing: c.folderId != null
                          ? FilledButton.tonal(
                              onPressed: () {
                                Navigator.pop(context);
                                onOpenFolder(c.folderId!);
                              },
                              child: const Text('ملفاتها'),
                            )
                          : null,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _statCard(BuildContext context, String label, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: Theme.of(context).textTheme.titleLarge),
                  Text(label, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/edu_models.dart';
import 'services/db_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('is_dark') ?? false;
  runApp(EduOrganizerApp(initialDark: isDark));
}

class EduOrganizerApp extends StatefulWidget {
  final bool initialDark;
  const EduOrganizerApp({super.key, required this.initialDark});

  @override
  State<EduOrganizerApp> createState() => _EduOrganizerAppState();
}

class _EduOrganizerAppState extends State<EduOrganizerApp> {
  late bool _isDark;

  @override
  void initState() {
    super.initState();
    _isDark = widget.initialDark;
  }

  Future<void> _toggleTheme() async {
    setState(() => _isDark = !_isDark);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark', _isDark);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'منظّم الملفات التعليمية',
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1E6B7B),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1E6B7B),
        brightness: Brightness.dark,
      ),
      home: HomeScreen(isDark: _isDark, onToggleTheme: _toggleTheme),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final bool isDark;
  final VoidCallback onToggleTheme;
  const HomeScreen({super.key, required this.isDark, required this.onToggleTheme});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _db = DbService.instance;
  List<CategoryFolder> _folders = [];
  List<EduFile> _allFiles = [];
  int _navIndex = 0; // 0: الكل، 1: المفضلة، 2: الأخيرة
  int? _selectedFolderId;
  String? _selectedTag;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final folders = await _db.getFolders();
    final files = await _db.getFiles();
    if (!mounted) return;
    setState(() {
      _folders = folders;
      _allFiles = files;
    });
  }

  List<String> get _allTags {
    final set = <String>{};
    for (final f in _allFiles) {
      set.addAll(f.tags);
    }
    return set.toList()..sort();
  }

  List<EduFile> get _filteredFiles {
    List<EduFile> list = List.from(_allFiles);

    if (_navIndex == 1) {
      list = list.where((f) => f.isFavorite).toList();
    } else if (_navIndex == 2) {
      list = list.where((f) => f.lastOpenedAt != null).toList()
        ..sort((a, b) => b.lastOpenedAt!.compareTo(a.lastOpenedAt!));
    }

    if (_selectedFolderId != null && _navIndex == 0) {
      list = list.where((f) => f.folderId == _selectedFolderId).toList();
    }

    if (_selectedTag != null) {
      list = list.where((f) => f.tags.contains(_selectedTag)).toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      list = list.where((f) {
        return f.title.toLowerCase().contains(q) ||
            f.notes.toLowerCase().contains(q) ||
            f.tags.any((t) => t.toLowerCase().contains(q));
      }).toList();
    }

    return list;
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'doc':
      case 'docx':
        return Icons.description_rounded;
      default:
        return Icons.image_rounded;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case 'pdf':
        return Colors.red.shade700;
      case 'doc':
      case 'docx':
        return Colors.blue.shade700;
      default:
        return Colors.teal.shade700;
    }
  }

  Future<void> _openFile(EduFile file) async {
    await _db.markOpened(file);
    await _loadData();
    await OpenFilex.open(file.filePath);
  }

  Future<void> _shareFile(EduFile file) async {
    await Share.shareXFiles([XFile(file.filePath)], text: file.title);
  }

  Future<void> _toggleFavorite(EduFile file) async {
    await _db.updateFile(file.copyWith(isFavorite: !file.isFavorite));
    await _loadData();
  }

  Future<void> _showAddFolderDialog() async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مجلد / قسم جديد'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'مثال: بكالوريا - تحليل'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (controller.text.trim().isNotEmpty) {
                await _db.insertFolder(CategoryFolder(name: controller.text.trim()));
                await _loadData();
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddOrEditFileSheet({EduFile? existing}) async {
    String? pickedPath = existing?.filePath;
    String fileType = existing?.fileType ?? 'pdf';
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final tagsCtrl = TextEditingController(text: existing?.tags.join('، ') ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    int? folderId = existing?.folderId ?? _selectedFolderId;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? 'إضافة ملف جديد' : 'تعديل بيانات الملف',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (existing == null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.upload_file),
                    label: Text(
                      pickedPath == null
                          ? 'اختر ملف (PDF / Word / صورة)'
                          : 'تم اختيار: ${p.basename(pickedPath!)}',
                    ),
                    onPressed: () async {
                      final res = await FilePicker.platform.pickFiles(
                        type: FileType.custom,
                        allowedExtensions: ['pdf', 'doc', 'docx', 'jpg', 'jpeg', 'png', 'webp'],
                      );
                      if (res != null && res.files.single.path != null) {
                        final path = res.files.single.path!;
                        final ext = p.extension(path).replaceAll('.', '').toLowerCase();
                        setSheetState(() {
                          pickedPath = path;
                          fileType = (ext == 'pdf' || ext == 'doc' || ext == 'docx') ? ext : 'image';
                          if (titleCtrl.text.isEmpty) {
                            titleCtrl.text = p.basenameWithoutExtension(path);
                          }
                        });
                      }
                    },
                  ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم الملف',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  value: _folders.any((f) => f.id == folderId) ? folderId : null,
                  decoration: const InputDecoration(
                    labelText: 'المجلد / القسم',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('بدون مجلد')),
                    ..._folders.map(
                      (f) => DropdownMenuItem<int?>(value: f.id, child: Text(f.name)),
                    ),
                  ],
                  onChanged: (val) => setSheetState(() => folderId = val),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tagsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الوسوم (افصل بينها بفاصلة)',
                    hintText: 'مثال: محلول، نموذج A، دورة 2026',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'ملاحظاتك الخاصة',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty || pickedPath == null) return;
                    final tags = tagsCtrl.text
                        .split(RegExp(r'[,،]'))
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList();

                    if (existing == null) {
                      final savedPath = await _db.copyFileToLocalStorage(pickedPath!);
                      await _db.insertFile(
                        EduFile(
                          title: titleCtrl.text.trim(),
                          filePath: savedPath,
                          fileType: fileType,
                          folderId: folderId,
                          tags: tags,
                          notes: notesCtrl.text.trim(),
                          createdAt: DateTime.now(),
                        ),
                      );
                    } else {
                      await _db.updateFile(
                        existing.copyWith(
                          title: titleCtrl.text.trim(),
                          folderId: folderId,
                          clearFolder: folderId == null,
                          tags: tags,
                          notes: notesCtrl.text.trim(),
                        ),
                      );
                    }
                    await _loadData();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text(existing == null ? 'حفظ الملف' : 'حفظ التعديلات'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleBackup() async {
    final zipPath = await _db.createBackupZip();
    await Share.shareXFiles([XFile(zipPath)], text: 'نسخة احتياطية لملفاتي التعليمية');
  }

  Future<void> _handleRestore() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (res != null && res.files.single.path != null) {
      await _db.restoreBackupZip(res.files.single.path!);
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تمت استعادة النسخة الاحتياطية بنجاح')),
        );
      }
    }
  }

  void _showFileDetails(EduFile file) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_iconForType(file.fileType), color: _colorForType(file.fileType), size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(file.title, style: Theme.of(ctx).textTheme.titleLarge),
                ),
              ],
            ),
            if (file.tags.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                children: file.tags.map((t) => Chip(label: Text('#$t'))).toList(),
              ),
            ],
            if (file.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('ملاحظات:', style: Theme.of(ctx).textTheme.labelLarge),
              const SizedBox(height: 4),
              Text(file.notes),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FilledButton.icon(
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('فتح'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openFile(file);
                  },
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.share),
                  label: const Text('مشاركة'),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _shareFile(file);
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.edit),
                  tooltip: 'تعديل',
                  onPressed: () {
                    Navigator.pop(ctx);
                    _showAddOrEditFileSheet(existing: file);
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  tooltip: 'حذف',
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await _db.deleteFile(file);
                    await _loadData();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final files = _filteredFiles;
    return Scaffold(
      appBar: AppBar(
        title: const Text('منظّم ملفاتي'),
        actions: [
          IconButton(
            icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: widget.onToggleTheme,
            tooltip: 'تبديل الوضع الليلي',
          ),
          PopupMenuButton<String>(
            onSelected: (val) {
              if (val == 'backup') _handleBackup();
              if (val == 'restore') _handleRestore();
              if (val == 'folder') _showAddFolderDialog();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'folder', child: Text('إنشاء مجلد جديد')),
              PopupMenuItem(value: 'backup', child: Text('إنشاء نسخة احتياطية (ZIP)')),
              PopupMenuItem(value: 'restore', child: Text('استعادة نسخة احتياطية')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // شريط البحث الفوري
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'ابحث بالاسم، الوسم، أو الملاحظات...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
          ),

          // شريط المجلدات (في التبويب الرئيسي)
          if (_navIndex == 0)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: ChoiceChip(
                      label: const Text('الكل'),
                      selected: _selectedFolderId == null,
                      onSelected: (_) => setState(() => _selectedFolderId = null),
                    ),
                  ),
                  ..._folders.map(
                    (f) => Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: GestureDetector(
                        onLongPress: () async {
                          await _db.deleteFolder(f.id!);
                          if (_selectedFolderId == f.id) _selectedFolderId = null;
                          await _loadData();
                        },
                        child: ChoiceChip(
                          label: Text(f.name),
                          selected: _selectedFolderId == f.id,
                          onSelected: (_) => setState(() => _selectedFolderId = f.id),
                        ),
                      ),
                    ),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 18),
                    label: const Text('مجلد'),
                    onPressed: _showAddFolderDialog,
                  ),
                ],
              ),
            ),

          // شريط الفلترة بالوسوم
          if (_allTags.isNotEmpty)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: _allTags
                    .map(
                      (tag) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: FilterChip(
                          label: Text('#$tag'),
                          selected: _selectedTag == tag,
                          onSelected: (sel) =>
                              setState(() => _selectedTag = sel ? tag : null),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),

          const Divider(height: 8),

          // قائمة الملفات
          Expanded(
            child: files.isEmpty
                ? const Center(child: Text('لا توجد ملفات مطابقة حالياً'))
                : ListView.builder(
                    itemCount: files.length,
                    itemBuilder: (ctx, i) {
                      final f = files[i];
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        child: ListTile(
                          leading: Icon(
                            _iconForType(f.fileType),
                            color: _colorForType(f.fileType),
                            size: 32,
                          ),
                          title: Text(f.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (f.tags.isNotEmpty)
                                Text(
                                  f.tags.map((t) => '#$t').join('  '),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                ),
                              if (f.notes.isNotEmpty)
                                Text(
                                  f.notes,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: Icon(
                                  f.isFavorite ? Icons.star : Icons.star_border,
                                  color: f.isFavorite ? Colors.amber : null,
                                ),
                                onPressed: () => _toggleFavorite(f),
                              ),
                              IconButton(
                                icon: const Icon(Icons.share_outlined),
                                onPressed: () => _shareFile(f),
                              ),
                            ],
                          ),
                          onTap: () => _openFile(f),
                          onLongPress: () => _showFileDetails(f),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOrEditFileSheet(),
        icon: const Icon(Icons.add),
        label: const Text('إضافة ملف'),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (i) => setState(() => _navIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.folder_copy_outlined), label: 'ملفاتي'),
          NavigationDestination(icon: Icon(Icons.star_outline), label: 'المفضلة'),
          NavigationDestination(icon: Icon(Icons.history), label: 'الأخيرة'),
        ],
      ),
    );
  }
}

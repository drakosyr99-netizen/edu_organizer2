import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/edu_models.dart';
import 'screens/classroom_tools_screens.dart';
import 'screens/pro_management_screens.dart';
import 'screens/question_bank_screen.dart';
import 'screens/tools_screens.dart';
import 'services/db_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('is_dark') ?? false;
  final appPin = prefs.getString('app_pin') ?? '';
  final lockOnStart = prefs.getBool('lock_on_start') ?? false;
  runApp(EduOrganizerApp(
    initialDark: isDark,
    initialLocked: lockOnStart && appPin.isNotEmpty,
    savedPin: appPin,
  ));
}

class EduOrganizerApp extends StatefulWidget {
  final bool initialDark;
  final bool initialLocked;
  final String savedPin;

  const EduOrganizerApp({
    super.key,
    required this.initialDark,
    required this.initialLocked,
    required this.savedPin,
  });

  @override
  State<EduOrganizerApp> createState() => _EduOrganizerAppState();
}

class _EduOrganizerAppState extends State<EduOrganizerApp> {
  late bool _isDark;
  late bool _isLocked;

  @override
  void initState() {
    super.initState();
    _isDark = widget.initialDark;
    _isLocked = widget.initialLocked;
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
      title: 'HA Organizer',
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
      home: _isLocked
          ? PinLockScreen(
              expectedPin: widget.savedPin,
              onUnlocked: () => setState(() => _isLocked = false),
            )
          : HomeScreen(isDark: _isDark, onToggleTheme: _toggleTheme),
    );
  }
}

class PinLockScreen extends StatefulWidget {
  final String expectedPin;
  final VoidCallback onUnlocked;
  const PinLockScreen({super.key, required this.expectedPin, required this.onUnlocked});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  final _ctrl = TextEditingController();
  String _error = '';

  void _check() {
    if (_ctrl.text.trim() == widget.expectedPin) {
      widget.onUnlocked();
    } else {
      setState(() => _error = 'الرمز غير صحيح، حاول مرة أخرى');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 64, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Text('التطبيق محمي برمز سري', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 16),
              TextField(
                controller: _ctrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  hintText: 'أدخل الرمز السري (PIN)',
                  errorText: _error.isEmpty ? null : _error,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => _check(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _check, child: const Text('فتح التطبيق')),
              ),
            ],
          ),
        ),
      ),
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
  final _imagePicker = ImagePicker();
  List<CategoryFolder> _folders = [];
  List<EduFile> _allFiles = [];
  int _navIndex = 0; // 0: ملفاتي، 1: الجدول، 2: المفضلة، 3: الأخيرة، 4: الطباعة
  int? _currentFolderId;
  String? _selectedTag;
  String _selectedTypeFilter = 'all'; // all, pdf, word, image
  String _searchQuery = '';

  bool _selectionMode = false;
  final Set<int> _selectedFileIds = {};

  static const List<int> _folderColors = [
    0xFF1E6B7B,
    0xFF2E7D32,
    0xFFC62828,
    0xFF6A1B9A,
    0xFFEF6C00,
    0xFF1565C0,
  ];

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

  CategoryFolder? _folderById(int? id) {
    if (id == null) return null;
    for (final f in _folders) {
      if (f.id == id) return f;
    }
    return null;
  }

  EduFile? _fileById(int? id) {
    if (id == null) return null;
    for (final f in _allFiles) {
      if (f.id == id) return f;
    }
    return null;
  }

  List<CategoryFolder> get _currentSubFolders =>
      _folders.where((f) => f.parentId == _currentFolderId).toList();

  List<String> get _allTags {
    final set = <String>{};
    for (final f in _allFiles) {
      set.addAll(f.tags);
    }
    return set.toList()..sort();
  }

  int get _printBasketCount => _allFiles.where((f) => f.inPrintBasket).length;

  List<EduFile> get _filteredFiles {
    List<EduFile> list = List.from(_allFiles);

    if (_navIndex == 2) {
      list = list.where((f) => f.isFavorite).toList();
    } else if (_navIndex == 3) {
      list = list.where((f) => f.lastOpenedAt != null).toList()
        ..sort((a, b) => b.lastOpenedAt!.compareTo(a.lastOpenedAt!));
    } else if (_navIndex == 4) {
      list = list.where((f) => f.inPrintBasket).toList();
    } else if (_navIndex == 0) {
      if (_searchQuery.trim().isEmpty &&
          _selectedTag == null &&
          _selectedTypeFilter == 'all' &&
          _currentFolderId != null) {
        list = list.where((f) => f.folderId == _currentFolderId).toList();
      }
    }

    if (_selectedTypeFilter == 'pdf') {
      list = list.where((f) => f.fileType == 'pdf').toList();
    } else if (_selectedTypeFilter == 'word') {
      list = list.where((f) => f.fileType == 'doc' || f.fileType == 'docx').toList();
    } else if (_selectedTypeFilter == 'image') {
      list = list.where((f) => f.fileType == 'image').toList();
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
    if (file.fileType == 'image' && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ImageViewerScreen(title: file.title, filePath: file.filePath),
        ),
      );
    } else {
      await OpenFilex.open(file.filePath);
    }
  }

  Future<void> _openFolderWithLockCheck(CategoryFolder folder) async {
    if (!folder.isLocked) {
      setState(() {
        _navIndex = 0;
        _currentFolderId = folder.id;
      });
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final savedPin = prefs.getString('app_pin') ?? '';
    if (savedPin.isEmpty) {
      setState(() {
        _navIndex = 0;
        _currentFolderId = folder.id;
      });
      return;
    }

    final ctrl = TextEditingController();
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('مجلد محمي: ${folder.name}'),
        content: TextField(
          controller: ctrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'أدخل الرمز السري (PIN)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim() == savedPin),
            child: const Text('فتح'),
          ),
        ],
      ),
    );

    if (ok == true) {
      setState(() {
        _navIndex = 0;
        _currentFolderId = folder.id;
      });
    } else if (ok == false && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الرمز السري غير صحيح')),
      );
    }
  }

  Future<void> _showSecuritySettingsDialog() async {
    final prefs = await SharedPreferences.getInstance();
    final pinCtrl = TextEditingController(text: prefs.getString('app_pin') ?? '');
    bool lockOnStart = prefs.getBool('lock_on_start') ?? false;

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: const Text('إعدادات القفل والحماية'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'الرمز السري (اتركه فارغاً لإلغاء القفل)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('قفل التطبيق عند الفتح'),
                value: lockOnStart,
                onChanged: (v) => setDlgState(() => lockOnStart = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                final pin = pinCtrl.text.trim();
                await prefs.setString('app_pin', pin);
                await prefs.setBool('lock_on_start', pin.isNotEmpty && lockOnStart);
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم حفظ إعدادات الحماية')),
                  );
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showFolderOptions(CategoryFolder folder) async {
    await showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(folder.isLocked ? Icons.lock_open : Icons.lock_outline),
              title: Text(folder.isLocked ? 'إلغاء قفل المجلد' : 'قفل المجلد برمز سري'),
              onTap: () async {
                Navigator.pop(ctx);
                final prefs = await SharedPreferences.getInstance();
                if (!folder.isLocked && (prefs.getString('app_pin') ?? '').isEmpty) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('اضبط رمزاً سرياً أولاً من القائمة الجانبية')),
                    );
                  }
                  return;
                }
                await _db.updateFolder(folder.copyWith(isLocked: !folder.isLocked));
                await _loadData();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('حذف المجلد', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(ctx);
                await _db.deleteFolder(folder.id!);
                if (_currentFolderId == folder.id) _currentFolderId = folder.parentId;
                await _loadData();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _shareFile(EduFile file) async {
    await Share.shareXFiles([XFile(file.filePath)], text: file.title);
  }

  Future<void> _shareMultipleFiles(List<EduFile> files, {String? text}) async {
    if (files.isEmpty) return;
    final xfiles = files.map((f) => XFile(f.filePath)).toList();
    await Share.shareXFiles(xfiles, text: text ?? 'ملفات تعليمية (${files.length})');
  }

  Future<void> _toggleFavorite(EduFile file) async {
    await _db.updateFile(file.copyWith(isFavorite: !file.isFavorite));
    await _loadData();
  }

  Future<void> _togglePrintBasket(EduFile file) async {
    await _db.updateFile(file.copyWith(inPrintBasket: !file.inPrintBasket));
    await _loadData();
  }

  void _toggleSelectFile(int id) {
    setState(() {
      if (_selectedFileIds.contains(id)) {
        _selectedFileIds.remove(id);
        if (_selectedFileIds.isEmpty) _selectionMode = false;
      } else {
        _selectedFileIds.add(id);
        _selectionMode = true;
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedFileIds.clear();
    });
  }

  Future<void> _moveSelectedFiles() async {
    int? targetFolderId;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('نقل الملفات المحددة إلى'),
        content: DropdownButtonFormField<int?>(
          value: targetFolderId,
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('المستوى الرئيسي (بدون مجلد)')),
            ..._folders.map((f) => DropdownMenuItem<int?>(value: f.id, child: Text(f.name))),
          ],
          onChanged: (v) => targetFolderId = v,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              for (final id in _selectedFileIds) {
                final f = _fileById(id);
                if (f != null) {
                  await _db.updateFile(
                    f.copyWith(folderId: targetFolderId, clearFolder: targetFolderId == null),
                  );
                }
              }
              _exitSelectionMode();
              await _loadData();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('نقل'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteSelectedFiles() async {
    for (final id in _selectedFileIds) {
      final f = _fileById(id);
      if (f != null) await _db.deleteFile(f);
    }
    _exitSelectionMode();
    await _loadData();
  }

  Future<void> _showAddFolderDialog() async {
    final controller = TextEditingController();
    final parent = _folderById(_currentFolderId);
    int chosenColor = _folderColors.first;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          title: Text(parent == null ? 'مجلد رئيسي جديد' : 'مجلد فرعي داخل: ${parent.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: const InputDecoration(hintText: 'مثال: بكالوريا - تحليل'),
                autofocus: true,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                children: _folderColors.map((c) {
                  final selected = chosenColor == c;
                  return GestureDetector(
                    onTap: () => setDlgState(() => chosenColor = c),
                    child: CircleAvatar(
                      radius: selected ? 18 : 14,
                      backgroundColor: Color(c),
                      child: selected ? const Icon(Icons.check, color: Colors.white, size: 16) : null,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              onPressed: () async {
                if (controller.text.trim().isNotEmpty) {
                  await _db.insertFolder(
                    CategoryFolder(
                      name: controller.text.trim(),
                      colorValue: chosenColor,
                      parentId: _currentFolderId,
                    ),
                  );
                  await _loadData();
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddOrEditFileSheet({EduFile? existing}) async {
    String? pickedPath = existing?.filePath;
    String fileType = existing?.fileType ?? 'pdf';
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final tagsCtrl = TextEditingController(text: existing?.tags.join('، ') ?? '');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    int? folderId = existing?.folderId ?? _currentFolderId;
    int? linkedFileId = existing?.linkedFileId;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final linkableFiles = _allFiles.where((f) => f.id != existing?.id).toList();
          return Padding(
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
                  if (existing == null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.upload_file),
                            label: const Text('ملف من الجهاز'),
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
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: const Text('تصوير بالكاميرا'),
                            onPressed: () async {
                              final photo = await _imagePicker.pickImage(
                                source: ImageSource.camera,
                                imageQuality: 85,
                              );
                              if (photo != null) {
                                setSheetState(() {
                                  pickedPath = photo.path;
                                  fileType = 'image';
                                  if (titleCtrl.text.isEmpty) {
                                    final now = DateTime.now();
                                    titleCtrl.text = 'ورقة مصوّرة ${now.day}-${now.month}';
                                  }
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    if (pickedPath != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'تم اختيار: ${p.basename(pickedPath!)}',
                          style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.primary),
                        ),
                      ),
                  ],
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
                  DropdownButtonFormField<int?>(
                    value: linkableFiles.any((f) => f.id == linkedFileId) ? linkedFileId : null,
                    decoration: const InputDecoration(
                      labelText: 'ربط بملف آخر (مثل سلم التصحيح أو نموذج B)',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('بدون ربط')),
                      ...linkableFiles.map(
                        (f) => DropdownMenuItem<int?>(
                          value: f.id,
                          child: Text(f.title, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (val) => setSheetState(() => linkedFileId = val),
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
                            linkedFileId: linkedFileId,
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
                            linkedFileId: linkedFileId,
                            clearLinkedFile: linkedFileId == null,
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
          );
        },
      ),
    );
  }

  Future<void> _showAddTeachingLogDialog(EduFile file, VoidCallback onAdded) async {
    final placeCtrl = TextEditingController();
    final sectionCtrl = TextEditingController();
    final now = DateTime.now();
    final dateCtrl = TextEditingController(text: '${now.year}/${now.month}/${now.day}');
    final noteCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل إعطاء الملف لشعبة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: placeCtrl,
                decoration: const InputDecoration(labelText: 'المعهد / المدرسة'),
              ),
              TextField(
                controller: sectionCtrl,
                decoration: const InputDecoration(labelText: 'الصف / الشعبة'),
              ),
              TextField(
                controller: dateCtrl,
                decoration: const InputDecoration(labelText: 'تاريخ الإعطاء'),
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
              if (placeCtrl.text.trim().isEmpty) return;
              await _db.insertTeachingLog(
                TeachingLog(
                  fileId: file.id!,
                  placeName: placeCtrl.text.trim(),
                  sectionName: sectionCtrl.text.trim(),
                  givenDate: dateCtrl.text.trim(),
                  notes: noteCtrl.text.trim(),
                ),
              );
              onAdded();
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _showFileDetails(EduFile file) {
    final linkedFile = _fileById(file.linkedFileId);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => FutureBuilder<List<TeachingLog>>(
          future: _db.getLogsForFile(file.id!),
          builder: (ctx, snapshot) {
            final logs = snapshot.data ?? [];
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: SingleChildScrollView(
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
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        children: file.tags.map((t) => Chip(label: Text('#$t'))).toList(),
                      ),
                    ],
                    if (linkedFile != null) ...[
                      const SizedBox(height: 10),
                      ListTile(
                        tileColor: Theme.of(ctx).colorScheme.secondaryContainer.withOpacity(0.5),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        leading: const Icon(Icons.link),
                        title: Text('ملف مرتبط: ${linkedFile.title}'),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () {
                          Navigator.pop(ctx);
                          _openFile(linkedFile);
                        },
                      ),
                    ],
                    if (file.notes.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text('ملاحظات:', style: Theme.of(ctx).textTheme.labelLarge),
                      const SizedBox(height: 4),
                      Text(file.notes),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('سجل الإعطاء للشعب (${logs.length})',
                            style: Theme.of(ctx).textTheme.titleSmall),
                        TextButton.icon(
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('تسجيل إعطاء'),
                          onPressed: () => _showAddTeachingLogDialog(
                            file,
                            () => setSheetState(() {}),
                          ),
                        ),
                      ],
                    ),
                    if (logs.isEmpty)
                      const Text('لم يُسجّل إعطاء هذا الملف لأي شعبة بعد.',
                          style: TextStyle(fontSize: 12, color: Colors.grey))
                    else
                      ...logs.map(
                        (log) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.school_outlined, size: 20),
                          title: Text('${log.placeName} ${log.sectionName.isNotEmpty ? "- ${log.sectionName}" : ""}'),
                          subtitle: Text('${log.givenDate} ${log.notes.isNotEmpty ? "• ${log.notes}" : ""}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () async {
                              await _db.deleteTeachingLog(log.id!);
                              setSheetState(() {});
                            },
                          ),
                        ),
                      ),
                    const Divider(height: 20),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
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
                          icon: Icon(file.inPrintBasket ? Icons.print : Icons.print_outlined),
                          label: Text(file.inPrintBasket ? 'في السلة' : 'للطباعة'),
                          onPressed: () async {
                            await _togglePrintBasket(file);
                            if (ctx.mounted) Navigator.pop(ctx);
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
          },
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

  void _openFolderById(int folderId) {
    final folder = _folderById(folderId);
    if (folder != null) {
      _openFolderWithLockCheck(folder);
    }
  }

  @override
  Widget build(BuildContext context) {
    final files = _filteredFiles;
    final currentFolder = _folderById(_currentFolderId);

    return Scaffold(
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.auto_awesome_mosaic_rounded,
                      size: 40, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 8),
                  Text('HA Organizer Pro', style: Theme.of(context).textTheme.titleLarge),
                  const Text('المساعد الشامل للمدرّس', style: TextStyle(fontSize: 12)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: const Text('الشعب والطلاب والمستحقات'),
              subtitle: const Text('إنجاز الدروس، الحضور، العلامات، المال'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProManagementHubScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.handyman_outlined),
              title: const Text('أدوات PDF والصف'),
              subtitle: const Text('صور إلى PDF، مؤقّت امتحاني، سبورة'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ClassroomToolsHubScreen(onFileSaved: _loadData),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.quiz_outlined),
              title: const Text('بنك الأسئلة والأفكار'),
              subtitle: const Text('مسائل مصنّفة مع رموز رياضية'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const QuestionBankScreen()),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.analytics_outlined),
              title: const Text('لوحة التحكم والإحصائيات'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DashboardScreen(
                      files: _allFiles,
                      folders: _folders,
                      onOpenFolder: _openFolderById,
                    ),
                  ),
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: const Text('إعدادات القفل والحماية (PIN)'),
              onTap: () {
                Navigator.pop(context);
                _showSecuritySettingsDialog();
              },
            ),
            ListTile(
              leading: const Icon(Icons.backup_outlined),
              title: const Text('إنشاء نسخة احتياطية (ZIP)'),
              onTap: () {
                Navigator.pop(context);
                _handleBackup();
              },
            ),
            ListTile(
              leading: const Icon(Icons.restore_outlined),
              title: const Text('استعادة نسخة احتياطية'),
              onTap: () {
                Navigator.pop(context);
                _handleRestore();
              },
            ),
          ],
        ),
      ),
      appBar: _selectionMode
          ? AppBar(
              leading: IconButton(icon: const Icon(Icons.close), onPressed: _exitSelectionMode),
              title: Text('محدد: ${_selectedFileIds.length}'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.drive_file_move_outline),
                  tooltip: 'نقل لمجلد',
                  onPressed: _moveSelectedFiles,
                ),
                IconButton(
                  icon: const Icon(Icons.share),
                  tooltip: 'مشاركة المحدد',
                  onPressed: () {
                    final selected = _allFiles.where((f) => _selectedFileIds.contains(f.id)).toList();
                    _shareMultipleFiles(selected);
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'حذف المحدد',
                  onPressed: _deleteSelectedFiles,
                ),
              ],
            )
          : AppBar(
              leading: (_navIndex == 0 && currentFolder != null)
                  ? IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => setState(() => _currentFolderId = currentFolder.parentId),
                    )
                  : null,
              title: Text(
                _navIndex == 0
                    ? (currentFolder?.name ?? 'HA Organizer')
                    : _navIndex == 1
                        ? 'جدول الحصص'
                        : _navIndex == 2
                            ? 'المفضلة'
                            : _navIndex == 3
                                ? 'الأخيرة'
                                : 'سلة الطباعة',
              ),
              actions: [
                if (_navIndex == 4 && files.isNotEmpty) ...[
                  IconButton(
                    icon: const Icon(Icons.share),
                    tooltip: 'مشاركة سلة الطباعة دفعة واحدة',
                    onPressed: () => _shareMultipleFiles(files, text: 'ملفات جاهزة للطباعة'),
                  ),
                  IconButton(
                    icon: const Icon(Icons.clear_all),
                    tooltip: 'تفريغ السلة',
                    onPressed: () async {
                      await _db.clearPrintBasket();
                      await _loadData();
                    },
                  ),
                ],
                IconButton(
                  icon: const Icon(Icons.handyman_outlined),
                  tooltip: 'أدوات PDF والصف',
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ClassroomToolsHubScreen(onFileSaved: _loadData),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
                  onPressed: widget.onToggleTheme,
                  tooltip: 'تبديل الوضع الليلي',
                ),
              ],
            ),
      body: _navIndex == 1
          ? ScheduleScreen(folders: _folders, onOpenFolder: _openFolderById)
          : Column(
              children: [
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

                // شريط الفلترة السريعة حسب نوع الملف
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      _typeFilterChip('all', 'الكل'),
                      _typeFilterChip('pdf', 'PDF'),
                      _typeFilterChip('word', 'Word'),
                      _typeFilterChip('image', 'صور'),
                    ],
                  ),
                ),

                if (_navIndex == 0)
                  SizedBox(
                    height: 46,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        if (_currentFolderId != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: ActionChip(
                              avatar: const Icon(Icons.home_outlined, size: 18),
                              label: const Text('الرئيسية'),
                              onPressed: () => setState(() => _currentFolderId = null),
                            ),
                          ),
                        ..._currentSubFolders.map(
                          (f) => Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: GestureDetector(
                              onLongPress: () => _showFolderOptions(f),
                              child: ActionChip(
                                avatar: Icon(
                                  f.isLocked ? Icons.lock : Icons.folder,
                                  size: 18,
                                  color: Color(f.colorValue),
                                ),
                                label: Text(f.name),
                                onPressed: () => _openFolderWithLockCheck(f),
                              ),
                            ),
                          ),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.create_new_folder_outlined, size: 18),
                          label: const Text('مجلد'),
                          onPressed: _showAddFolderDialog,
                        ),
                      ],
                    ),
                  ),

                if (_allTags.isNotEmpty)
                  SizedBox(
                    height: 40,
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
                                onSelected: (sel) => setState(() => _selectedTag = sel ? tag : null),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),

                const Divider(height: 8),

                Expanded(
                  child: files.isEmpty
                      ? const Center(child: Text('لا توجد ملفات مطابقة حالياً'))
                      : ListView.builder(
                          itemCount: files.length,
                          itemBuilder: (ctx, i) {
                            final f = files[i];
                            final isSelected = _selectedFileIds.contains(f.id);
                            return Card(
                              color: isSelected
                                  ? Theme.of(context).colorScheme.primaryContainer.withOpacity(0.5)
                                  : null,
                              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              child: ListTile(
                                leading: _selectionMode
                                    ? Checkbox(
                                        value: isSelected,
                                        onChanged: (_) => _toggleSelectFile(f.id!),
                                      )
                                    : Icon(
                                        _iconForType(f.fileType),
                                        color: _colorForType(f.fileType),
                                        size: 32,
                                      ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(f.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    ),
                                    if (f.linkedFileId != null)
                                      const Padding(
                                        padding: EdgeInsets.only(right: 4),
                                        child: Icon(Icons.link, size: 16, color: Colors.grey),
                                      ),
                                  ],
                                ),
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
                                        f.inPrintBasket ? Icons.print : Icons.print_outlined,
                                        color: f.inPrintBasket
                                            ? Theme.of(context).colorScheme.primary
                                            : null,
                                        size: 20,
                                      ),
                                      onPressed: () => _togglePrintBasket(f),
                                    ),
                                    IconButton(
                                      icon: Icon(
                                        f.isFavorite ? Icons.star : Icons.star_border,
                                        color: f.isFavorite ? Colors.amber : null,
                                        size: 20,
                                      ),
                                      onPressed: () => _toggleFavorite(f),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.more_vert, size: 20),
                                      onPressed: () => _showFileDetails(f),
                                    ),
                                  ],
                                ),
                                onTap: () {
                                  if (_selectionMode) {
                                    _toggleSelectFile(f.id!);
                                  } else {
                                    _openFile(f);
                                  }
                                },
                                onLongPress: () => _toggleSelectFile(f.id!),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
      floatingActionButton: (_selectionMode || _navIndex == 1)
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showAddOrEditFileSheet(),
              icon: const Icon(Icons.add),
              label: const Text('إضافة ملف'),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (i) => setState(() => _navIndex = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.folder_copy_outlined), label: 'ملفاتي'),
          const NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'الجدول'),
          const NavigationDestination(icon: Icon(Icons.star_outline), label: 'المفضلة'),
          const NavigationDestination(icon: Icon(Icons.history), label: 'الأخيرة'),
          NavigationDestination(
            icon: Badge.count(
              count: _printBasketCount,
              isLabelVisible: _printBasketCount > 0,
              child: const Icon(Icons.print_outlined),
            ),
            label: 'الطباعة',
          ),
        ],
      ),
    );
  }

  Widget _typeFilterChip(String value, String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: ChoiceChip(
        label: Text(label),
        visualDensity: VisualDensity.compact,
        selected: _selectedTypeFilter == value,
        onSelected: (_) => setState(() => _selectedTypeFilter = value),
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../services/db_service.dart';
import '../services/pro_db_service.dart';
import 'tools_screens.dart';

class QuestionBankScreen extends StatefulWidget {
  const QuestionBankScreen({super.key});

  @override
  State<QuestionBankScreen> createState() => _QuestionBankScreenState();
}

class _QuestionBankScreenState extends State<QuestionBankScreen> {
  final _db = ProDbService.instance;
  final _picker = ImagePicker();
  List> _questions = [];
  String _selectedDifficulty = 'الكل';
  static const _difficulties = ['سهل', 'متوسط', 'متفوقين'];

  static const List<String> _difficulties = ['سهل', 'متوسط', 'متفوقين'];
  static const List<String> _mathSymbols = [
    '∞', '∈', '∉', '∀', '∃', '⊂', '∪', '∩',
    '√', 'π', 'θ', '≤', '≥', '≠', '≈', '±',
    '∫', '∑', '→', '⇒', '⇔', 'ℝ', 'ℂ', 'ℕ',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await _db.getQuestions();
    if (!mounted) return;
    setState(() => _questions = data);
  }

  List> get _filtered {
    return _questions.where((q) {
      if (_selectedDifficulty != 'الكل' && q['difficulty'] != _selectedDifficulty) {
        return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final s = _searchQuery.trim().toLowerCase();
        final unit = (q['unit_name'] as String? ?? '').toLowerCase();
        final content = (q['content'] as String? ?? '').toLowerCase();
        return unit.contains(s) || content.contains(s);
      }
      return true;
    }).toList();
  }

  Color _diffColor(String diff) {
    switch (diff) {
      case 'سهل':
        return Colors.green.shade700;
      case 'متوسط':
        return Colors.orange.shade800;
      default:
        return Colors.red.shade700;
    }
  }

  Future<void> _showAddQuestionSheet() async {
    final unitCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    String difficulty = 'متوسط';
    String? pickedImagePath;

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
                Text('إضافة سؤال / فكرة جديدة', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                TextField(
                  controller: unitCtrl,
                  decoration: const InputDecoration(
                    labelText: 'الوحدة / البحث (مثال: عقدية، متتاليات، نهايات)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: difficulty,
                  decoration: const InputDecoration(
                    labelText: 'مستوى الصعوبة',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: _difficulties
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (v) => setSheetState(() => difficulty = v ?? 'متوسط'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: contentCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'نص السؤال أو الفكرة',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('شريط الرموز الرياضية (اضغط للإدراج):', style: TextStyle(fontSize: 12)),
                const SizedBox(height: 6),
                SizedBox(
                  height: 38,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _mathSymbols.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) => ActionChip(
                      label: Text(_mathSymbols[i], style: const TextStyle(fontSize: 15)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        final sym = _mathSymbols[i];
                        final text = contentCtrl.text;
                        final sel = contentCtrl.selection;
                        if (sel.start >= 0) {
                          final newText = text.replaceRange(sel.start, sel.end, sym);
                          contentCtrl.value = TextEditingValue(
                            text: newText,
                            selection: TextSelection.collapsed(offset: sel.start + sym.length),
                          );
                        } else {
                          contentCtrl.text = '$text$sym';
                        }
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.photo_outlined),
                        label: const Text('صورة من المعرض'),
                        onPressed: () async {
                          final img = await _picker.pickImage(
                            source: ImageSource.gallery,
                            imageQuality: 85,
                          );
                          if (img != null) setSheetState(() => pickedImagePath = img.path);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('تصوير المسألة'),
                        onPressed: () async {
                          final img = await _picker.pickImage(
                            source: ImageSource.camera,
                            imageQuality: 85,
                          );
                          if (img != null) setSheetState(() => pickedImagePath = img.path);
                        },
                      ),
                    ),
                  ],
                ),
                if (pickedImagePath != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'تم إرفاق صورة للمسألة ✓',
                      style: TextStyle(fontSize: 12, color: Theme.of(ctx).colorScheme.primary),
                    ),
                  ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () async {
                    if (unitCtrl.text.trim().isEmpty ||
                        (contentCtrl.text.trim().isEmpty && pickedImagePath == null)) {
                      return;
                    }
                    String savedImg = '';
                    if (pickedImagePath != null) {
                      savedImg = await DbService.instance.copyFileToLocalStorage(pickedImagePath!);
                    }
                    await _db.addQuestion(
                      unitName: unitCtrl.text.trim(),
                      difficulty: difficulty,
                      content: contentCtrl.text.trim(),
                      imagePath: savedImg,
                    );
                    await _load();
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('حفظ في بنك الأسئلة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;
    return Scaffold(
      appBar: AppBar(title: const Text('بنك الأسئلة والأفكار')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'ابحث بالوحدة أو نص السؤال...',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: ['الكل', ..._difficulties].map((d) {
                return Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    label: Text(d),
                    selected: _selectedDifficulty == d,
                    onSelected: (_) => setState(() => _selectedDifficulty = d),
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(height: 8),
          Expanded(
            child: list.isEmpty
                ? const Center(child: Text('لا توجد أسئلة مطابقة في البنك حالياً'))
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 80),
                    itemCount: list.length,
                    itemBuilder: (ctx, i) {
                      final q = list[i];
                      final imgPath = q['image_path'] as String? ?? '';
                      final content = q['content'] as String? ?? '';
                      final diff = q['difficulty'] as String? ?? 'متوسط';
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Chip(
                                    label: Text(q['unit_name'] ?? ''),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  const SizedBox(width: 6),
                                  Chip(
                                    label: Text(diff, style: const TextStyle(color: Colors.white)),
                                    backgroundColor: _diffColor(diff),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    icon: const Icon(Icons.copy, size: 18),
                                    tooltip: 'نسخ النص',
                                    onPressed: content.isEmpty
                                        ? null
                                        : () {
                                            Clipboard.setData(ClipboardData(text: content));
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(content: Text('تم نسخ نص السؤال')),
                                            );
                                          },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.share, size: 18),
                                    tooltip: 'مشاركة',
                                    onPressed: () {
                                      if (imgPath.isNotEmpty && File(imgPath).existsSync()) {
                                        Share.shareXFiles([XFile(imgPath)], text: content);
                                      } else if (content.isNotEmpty) {
                                        Share.share(content);
                                      }
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, color: Colors.red, size: 18),
                                    onPressed: () async {
                                      await _db.deleteQuestion(q['id']);
                                      await _load();
                                    },
                                  ),
                                ],
                              ),
                              if (content.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(content, style: const TextStyle(fontSize: 15)),
                              ],
                              if (imgPath.isNotEmpty && File(imgPath).existsSync()) ...[
                                const SizedBox(height: 8),
                                GestureDetector(
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ImageViewerScreen(
                                        title: q['unit_name'] ?? 'صورة السؤال',
                                        filePath: imgPath,
                                      ),
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.file(
                                      File(imgPath),
                                      height: 150,
                                      width: double.infinity,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddQuestionSheet,
        icon: const Icon(Icons.add),
        label: const Text('سؤال جديد'),
      ),
    );
  }
}

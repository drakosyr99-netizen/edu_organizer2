import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../models/edu_models.dart';
import '../services/db_service.dart';

class ClassroomToolsHubScreen extends StatelessWidget {
  final VoidCallback onFileSaved;
  const ClassroomToolsHubScreen({super.key, required this.onFileSaved});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('أدوات PDF والصف')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _toolCard(
            context,
            icon: Icons.picture_as_pdf_outlined,
            color: Colors.red.shade700,
            title: 'تحويل الصور إلى PDF مع علامة مائية',
            subtitle: 'دمج عدة صور من الكاميرا أو المعرض في ملف PDF واحد وحفظه في مكتبتك',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ImagesToPdfScreen(onFileSaved: onFileSaved),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _toolCard(
            context,
            icon: Icons.timer_outlined,
            color: Colors.indigo.shade700,
            title: 'المؤقّت الامتحاني',
            subtitle: 'عدّاد تنازلي واضح للمذاكرات مع تنبيه عند بقاء 10 دقائق',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ExamTimerScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _toolCard(
            context,
            icon: Icons.draw_outlined,
            color: Colors.teal.shade700,
            title: 'سبورة الرسم السريعة (شبكة إحداثيات)',
            subtitle: 'مساحة رسم سريعة مع محاور إحداثيات وحفظ الرسمة مباشرة في ملفاتك',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => WhiteboardScreen(onFileSaved: onFileSaved),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: CircleAvatar(
          radius: 26,
          backgroundColor: color.withOpacity(0.15),
          child: Icon(icon, color: color, size: 28),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(subtitle),
        ),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: onTap,
      ),
    );
  }
}

// ==========================================
// 1. محوّل الصور إلى PDF مع علامة مائية
// ==========================================
class ImagesToPdfScreen extends StatefulWidget {
  final VoidCallback onFileSaved;
  const ImagesToPdfScreen({super.key, required this.onFileSaved});

  @override
  State<ImagesToPdfScreen> createState() => _ImagesToPdfScreenState();
}

class _ImagesToPdfScreenState extends State<ImagesToPdfScreen> {
  final _picker = ImagePicker();
  final _titleCtrl = TextEditingController();
  final _watermarkCtrl = TextEditingController(text: 'HA Organizer');
  final List<File> _images = [];
  bool _isGenerating = false;

  Future<void> _pickFromGallery() async {
    final picked = await _picker.pickMultiImage(imageQuality: 85);
    if (picked.isNotEmpty) {
      setState(() => _images.addAll(picked.map((e) => File(e.path))));
    }
  }

  Future<void> _pickFromCamera() async {
    final photo = await _picker.pickImage(source: ImageSource.camera, imageQuality: 85);
    if (photo != null) {
      setState(() => _images.add(File(photo.path)));
    }
  }

  Future<void> _generateAndSavePdf() async {
    if (_images.isEmpty) return;
    setState(() => _isGenerating = true);

    try {
      final pdf = pw.Document();
      final watermarkText = _watermarkCtrl.text.trim();

      for (final imgFile in _images) {
        final bytes = await imgFile.readAsBytes();
        final image = pw.MemoryImage(bytes);

        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(12),
            build: (pw.Context ctx) {
              return pw.Stack(
                alignment: pw.Alignment.center,
                children: [
                  pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
                  if (watermarkText.isNotEmpty)
                    pw.Transform.rotate(
                      angle: -0.5,
                      child: pw.Opacity(
                        opacity: 0.18,
                        child: pw.Text(
                          watermarkText,
                          style: pw.TextStyle(
                            fontSize: 42,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      }

      final tempDir = await getTemporaryDirectory();
      final now = DateTime.now();
      final fileName = _titleCtrl.text.trim().isEmpty
          ? 'ملف_مصوّر_${now.day}-${now.month}'
          : _titleCtrl.text.trim();
      final tempPdfPath = p.join(tempDir.path, '${now.millisecondsSinceEpoch}.pdf');
      final outFile = File(tempPdfPath);
      await outFile.writeAsBytes(await pdf.save());

      final savedPath = await DbService.instance.copyFileToLocalStorage(tempPdfPath);
      await DbService.instance.insertFile(
        EduFile(
          title: fileName,
          filePath: savedPath,
          fileType: 'pdf',
          tags: const ['PDF_مدمج'],
          notes: 'تم إنشاؤه من ${_images.length} صور داخل التطبيق',
          createdAt: now,
        ),
      );

      widget.onFileSaved();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حفظ ملف "$fileName" في مكتبتك بنجاح')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء إنشاء الملف: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('تحويل الصور إلى PDF')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'اسم ملف الـ PDF',
                    hintText: 'مثال: ورقة عمل المتتاليات',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _watermarkCtrl,
                  decoration: const InputDecoration(
                    labelText: 'العلامة المائية (بالإنجليزية، أو اتركه فارغاً)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('من المعرض'),
                        onPressed: _pickFromGallery,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('تصوير صفحة'),
                        onPressed: _pickFromCamera,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _images.isEmpty
                ? const Center(child: Text('اختر صوراً أو صوّر صفحات لدمجها في ملف PDF واحد'))
                : ReorderableListView.builder(
                    itemCount: _images.length,
                    onReorder: (oldIdx, newIdx) {
                      setState(() {
                        if (newIdx > oldIdx) newIdx--;
                        final item = _images.removeAt(oldIdx);
                        _images.insert(newIdx, item);
                      });
                    },
                    itemBuilder: (ctx, i) => ListTile(
                      key: ValueKey(_images[i].path + i.toString()),
                      leading: Image.file(_images[i], width: 48, height: 48, fit: BoxFit.cover),
                      title: Text('صفحة ${i + 1}'),
                      subtitle: const Text('اسحب لتغيير الترتيب'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.red),
                        onPressed: () => setState(() => _images.removeAt(i)),
                      ),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: (_images.isEmpty || _isGenerating) ? null : _generateAndSavePdf,
                icon: _isGenerating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_alt),
                label: Text(_isGenerating ? 'جارٍ إنشاء الـ PDF...' : 'إنشاء وحفظ في مكتبتك (${_images.length} صفحات)'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// 2. المؤقّت الامتحاني بشاشة كاملة
// ==========================================
class ExamTimerScreen extends StatefulWidget {
  const ExamTimerScreen({super.key});

  @override
  State<ExamTimerScreen> createState() => _ExamTimerScreenState();
}

class _ExamTimerScreenState extends State<ExamTimerScreen> {
  int _totalSeconds = 45 * 60;
  int _remainingSeconds = 45 * 60;
  Timer? _timer;
  bool _isRunning = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _setMinutes(int minutes) {
    _timer?.cancel();
    setState(() {
      _isRunning = false;
      _totalSeconds = minutes * 60;
      _remainingSeconds = minutes * 60;
    });
  }

  void _toggleStartPause() {
    if (_isRunning) {
      _timer?.cancel();
      setState(() => _isRunning = false);
    } else {
      if (_remainingSeconds <= 0) return;
      setState(() => _isRunning = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (_remainingSeconds <= 1) {
          t.cancel();
          setState(() {
            _remainingSeconds = 0;
            _isRunning = false;
          });
        } else {
          setState(() => _remainingSeconds--);
        }
      });
    }
  }

  String _formatTime(int sec) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    final s = sec % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isWarning = _remainingSeconds > 0 && _remainingSeconds <= 600;
    final isFinished = _remainingSeconds == 0;
    final progress = _totalSeconds == 0 ? 0.0 : _remainingSeconds / _totalSeconds;

    return Scaffold(
      appBar: AppBar(title: const Text('المؤقّت الامتحاني')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [15, 30, 45, 60, 90]
                  .map(
                    (m) => ChoiceChip(
                      label: Text('$m دقيقة'),
                      selected: _totalSeconds == m * 60,
                      onSelected: (_) => _setMinutes(m),
                    ),
                  )
                  .toList(),
            ),
            Column(
              children: [
                if (isWarning)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'تنبيه: بقي أقل من 10 دقائق على انتهاء الوقت!',
                      style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
                    ),
                  ),
                if (isFinished)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'انتهى الوقت!',
                      style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                  ),
                Text(
                  _formatTime(_remainingSeconds),
                  style: TextStyle(
                    fontSize: 68,
                    fontWeight: FontWeight.bold,
                    color: isFinished
                        ? Colors.red
                        : isWarning
                            ? Colors.orange
                            : Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 16),
                LinearProgressIndicator(value: progress, minHeight: 8),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _toggleStartPause,
                  icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow),
                  label: Text(_isRunning ? 'إيقاف مؤقت' : 'بدء العدّ'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: () => _setMinutes(_totalSeconds ~/ 60),
                  icon: const Icon(Icons.refresh),
                  label: const Text('إعادة ضبط'),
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
// 3. سبورة الرسم السريعة مع شبكة إحداثيات
// ==========================================
class _Stroke {
  final List<Offset> points;
  final Color color;
  _Stroke(this.points, this.color);
}

class WhiteboardScreen extends StatefulWidget {
  final VoidCallback onFileSaved;
  const WhiteboardScreen({super.key, required this.onFileSaved});

  @override
  State<WhiteboardScreen> createState() => _WhiteboardScreenState();
}

class _WhiteboardScreenState extends State<WhiteboardScreen> {
  final GlobalKey _boardKey = GlobalKey();
  final List<_Stroke> _strokes = [];
  Color _currentColor = Colors.black;
  bool _showGrid = true;

  Future<void> _saveDrawing() async {
    try {
      final boundary = _boardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final tempDir = await getTemporaryDirectory();
      final now = DateTime.now();
      final tempPath = p.join(tempDir.path, 'board_${now.millisecondsSinceEpoch}.png');
      await File(tempPath).writeAsBytes(byteData.buffer.asUint8List());

      final savedPath = await DbService.instance.copyFileToLocalStorage(tempPath);
      await DbService.instance.insertFile(
        EduFile(
          title: 'رسمة سبورة ${now.day}-${now.month} (${now.hour}:${now.minute})',
          filePath: savedPath,
          fileType: 'image',
          tags: const ['سبورة'],
          createdAt: now,
        ),
      );
      widget.onFileSaved();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ الرسمة في مكتبتك بنجاح')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ في الحفظ: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('سبورة الرسم السريعة'),
        actions: [
          IconButton(
            icon: Icon(_showGrid ? Icons.grid_on : Icons.grid_off),
            tooltip: 'إظهار/إخفاء شبكة الإحداثيات',
            onPressed: () => setState(() => _showGrid = !_showGrid),
          ),
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: 'تراجع',
            onPressed: _strokes.isEmpty ? null : () => setState(() => _strokes.removeLast()),
          ),
          IconButton(
            icon: const Icon(Icons.delete_sweep_outlined),
            tooltip: 'مسح السبورة',
            onPressed: () => setState(() => _strokes.clear()),
          ),
          IconButton(
            icon: const Icon(Icons.save_outlined),
            tooltip: 'حفظ في مكتبتك',
            onPressed: _saveDrawing,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: RepaintBoundary(
              key: _boardKey,
              child: Container(
                color: Colors.white,
                width: double.infinity,
                height: double.infinity,
                child: GestureDetector(
                  onPanStart: (d) => setState(
                    () => _strokes.add(_Stroke([d.localPosition], _currentColor)),
                  ),
                  onPanUpdate: (d) => setState(() => _strokes.last.points.add(d.localPosition)),
                  child: CustomPaint(
                    painter: _WhiteboardPainter(_strokes, _showGrid),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Colors.black,
                Colors.blue.shade800,
                Colors.red.shade700,
                Colors.green.shade700,
              ].map((c) {
                final selected = _currentColor == c;
                return GestureDetector(
                  onTap: () => setState(() => _currentColor = c),
                  child: CircleAvatar(
                    radius: selected ? 18 : 14,
                    backgroundColor: c,
                    child: selected ? const Icon(Icons.check, color: Colors.white, size: 16) : null,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _WhiteboardPainter extends CustomPainter {
  final List<_Stroke> strokes;
  final bool showGrid;
  _WhiteboardPainter(this.strokes, this.showGrid);

  @override
  void paint(Canvas canvas, Size size) {
    if (showGrid) {
      final gridPaint = Paint()
        ..color = Colors.grey.shade300
        ..strokeWidth = 0.8;
      const step = 30.0;
      for (double x = 0; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
      for (double y = 0; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }

      // محاور الإحداثيات X و Y
      final axisPaint = Paint()
        ..color = Colors.grey.shade700
        ..strokeWidth = 1.6;
      final cx = size.width / 2;
      final cy = size.height / 2;
      canvas.drawLine(Offset(0, cy), Offset(size.width, cy), axisPaint);
      canvas.drawLine(Offset(cx, 0), Offset(cx, size.height), axisPaint);
    }

    for (final s in strokes) {
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < s.points.length - 1; i++) {
        canvas.drawLine(s.points[i], s.points[i + 1], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WhiteboardPainter oldDelegate) => true;
}

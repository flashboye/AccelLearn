// lib/screens/qna_upload.dart
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import '../theme/app_colors.dart';

const String _kBucket = 'questions';

class QnaUploadScreen extends StatefulWidget {
  final SupabaseClient supabase;
  final String userId;
  final String uploadRole;

  const QnaUploadScreen({
    super.key,
    required this.supabase,
    required this.userId,
    this.uploadRole = 'staff',
  });

  @override
  State<QnaUploadScreen> createState() => _QnaUploadScreenState();
}

class _QnaUploadScreenState extends State<QnaUploadScreen> {
  final _titleController = TextEditingController();
  final _courseCodeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  String? _selectedYear;
  String? _selectedSession;
  String? _selectedSemester;

  File? _questionFile;
  Uint8List? _questionBytes;
  String? _questionName;

  File? _answerFile;
  Uint8List? _answerBytes;
  String? _answerName;

  bool _isUploading = false;

  // Validation errors for file pickers
  String? _questionFileError;

  static const _years = [
    '100 Level', '200 Level', '300 Level', '400 Level', '500 Level',
  ];

  static const _sessions = [
    '2022/2023', '2023/2024', '2024/2025', '2025/2026',
  ];

  static const _semesters = [
    'First Semester', 'Second Semester',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _courseCodeController.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // FILE PICKER
  // ─────────────────────────────────────────────

  Future<void> _pickFile({required bool isAnswer}) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx'],
        withData: true,
      );
      if (result == null) return;

      final f = result.files.single;
      final name = f.name;

      // Check file size — cap at 20MB
      final sizeBytes = f.size;
      if (sizeBytes > 20 * 1024 * 1024) {
        _showSnack('File too large. Maximum size is 20MB.');
        return;
      }

      if (kIsWeb || f.bytes != null) {
        setState(() {
          if (isAnswer) {
            _answerBytes = f.bytes; _answerName = name; _answerFile = null;
          } else {
            _questionBytes = f.bytes; _questionName = name; _questionFile = null;
            _questionFileError = null;
          }
        });
      } else if (f.path != null) {
        setState(() {
          if (isAnswer) {
            _answerFile = File(f.path!); _answerName = name; _answerBytes = null;
          } else {
            _questionFile = File(f.path!); _questionName = name; _questionBytes = null;
            _questionFileError = null;
          }
        });
      }
    } catch (e) {
      _showSnack('Failed to pick file: $e');
    }
  }

  void _clearFile({required bool isAnswer}) {
    setState(() {
      if (isAnswer) {
        _answerFile = null; _answerBytes = null; _answerName = null;
      } else {
        _questionFile = null; _questionBytes = null; _questionName = null;
      }
    });
  }

  // ─────────────────────────────────────────────
  // PDF PREVIEW
  // ─────────────────────────────────────────────

  Future<void> _previewFile({required bool isAnswer}) async {
    final name = isAnswer ? _answerName : _questionName;
    Uint8List? bytes = isAnswer ? _answerBytes : _questionBytes;
    final file = isAnswer ? _answerFile : _questionFile;

    if (bytes == null && file != null) {
      try {
        bytes = await file.readAsBytes();
      } catch (e) {
        _showSnack('Could not read file: $e');
        return;
      }
    }

    if (bytes == null) { _showSnack('No file to preview.'); return; }

    if (!(name ?? '').toLowerCase().endsWith('.pdf')) {
      _showSnack('Preview is only available for PDF files.');
      return;
    }

    if (!mounted) return;
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => _PdfPreviewScreen(
        bytes: bytes!,
        title: isAnswer ? 'Answer Preview' : 'Question Preview',
      ),
    ));
  }

  // ─────────────────────────────────────────────
  // SUBMIT
  // ─────────────────────────────────────────────

  Future<void> _submit() async {
    // Validate form fields
    final isFormValid = _formKey.currentState!.validate();

    // Validate file separately (not inside Form)
    final hasQuestionFile = _questionFile != null || _questionBytes != null;
    setState(() => _questionFileError =
        hasQuestionFile ? null : 'Please attach a question file');

    if (!isFormValid || !hasQuestionFile) return;

    setState(() => _isUploading = true);

    try {
      final title = _titleController.text.trim();
      final code = _courseCodeController.text.trim().toUpperCase();
      final session = _selectedSession!.trim();

      // Duplicate check
      final dupResp = await widget.supabase
          .from('questions')
          .select('id')
          .eq('course_code', code)
          .eq('year', _selectedYear!)
          .eq('session', session)
          .ilike('title', title)
          .limit(1);

      if (dupResp is List && dupResp.isNotEmpty) {
        setState(() => _isUploading = false);
        _showSnack('A question with this title, code, year and session already exists.');
        return;
      }

      // ✅ This returns a StorageFileApi object
      final storage = widget.supabase.storage.from(_kBucket);
      final ts = DateTime.now().millisecondsSinceEpoch;

      // Upload question file
      final qName = _sanitise(_questionName ?? 'question_$ts.pdf');
      final qPath = 'questions/${ts}_$qName';

      await _uploadFile(storage, qPath,
          bytes: _questionBytes, file: _questionFile);

      final questionUrl = storage.getPublicUrl(qPath);

      // Upload answer file (optional)
      String answerUrl = '';
      if (_answerFile != null || _answerBytes != null) {
        final aName = _sanitise(_answerName ?? 'answer_$ts.pdf');
        final aPath = 'answers/${ts}_$aName';
        await _uploadFile(storage, aPath,
            bytes: _answerBytes, file: _answerFile);
        answerUrl = storage.getPublicUrl(aPath);
      }

      await widget.supabase.from('questions').insert({
        'title': title,
        'course_code': code,
        'year': _selectedYear,
        'session': session,
        'semester': _selectedSemester,
        'question_url': questionUrl,
        'answer_url': answerUrl,
        'uploaded_by': widget.userId,
        'upload_role': widget.uploadRole,
        'approved': false,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      });

      // Reset form
      _titleController.clear();
      _courseCodeController.clear();
      setState(() {
        _selectedYear = null;
        _selectedSession = null;
        _selectedSemester = null;
        _questionFile = null; _questionBytes = null; _questionName = null;
        _answerFile = null; _answerBytes = null; _answerName = null;
        _isUploading = false;
        _questionFileError = null;
      });

      _showSnack('✅ Uploaded successfully! Awaiting admin approval.');
    } on StorageException catch (e) {
      setState(() => _isUploading = false);
      _showSnack('Storage error: ${e.message}. Check your bucket permissions.');
    } on PostgrestException catch (e) {
      setState(() => _isUploading = false);
      _showSnack('Database error: ${e.message}');
    } catch (e) {
      setState(() => _isUploading = false);
      _showSnack('Upload failed: $e');
    }
  }

  // ✅ FIXED: Changed SupabaseStorageClient to StorageFileApi
  Future<void> _uploadFile(
    StorageFileApi storage,
    String path, {
    Uint8List? bytes,
    File? file,
  }) async {
    if (kIsWeb || bytes != null) {
      if (bytes == null) throw 'File bytes missing';
      await storage.uploadBinary(path, bytes);
    } else if (file != null) {
      await storage.upload(path, file);
    } else {
      throw 'No file data available';
    }
  }

  String _sanitise(String s) =>
      s.replaceAll(RegExp(r'[^A-Za-z0-9_\-\.]'), '_');

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: c.pageBg,
      appBar: AppBar(
        title: const Text('Upload Past Question',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // ── Section: Course Details ──
                _SectionHeader(label: 'Course Details', icon: Icons.book_outlined),
                const SizedBox(height: 12),

                _AdminCard(
                  child: Column(
                    children: [
                      // Course title
                      TextFormField(
                        controller: _titleController,
                        style: TextStyle(color: c.textPrimary),
                        textCapitalization: TextCapitalization.words,
                        decoration: _inputDeco(
                          label: 'Course Title',
                          hint: 'e.g. Introduction to Computer Science',
                          icon: Icons.title,
                          c: c, cs: cs, isDark: isDark,
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Course title is required'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      // Course code
                      TextFormField(
                        controller: _courseCodeController,
                        style: TextStyle(color: c.textPrimary),
                        textCapitalization: TextCapitalization.characters,
                        decoration: _inputDeco(
                          label: 'Course Code',
                          hint: 'e.g. CSC101',
                          icon: Icons.tag,
                          c: c, cs: cs, isDark: isDark,
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Course code is required'
                            : null,
                      ),
                      const SizedBox(height: 14),

                      // Year level
                      DropdownButtonFormField<String>(
                        value: _selectedYear,
                        dropdownColor: c.cardBg,
                        style: TextStyle(color: c.textPrimary, fontSize: 15),
                        decoration: _inputDeco(
                          label: 'Year / Level',
                          hint: 'Select level',
                          icon: Icons.school_outlined,
                          c: c, cs: cs, isDark: isDark,
                        ),
                        items: _years.map((y) => DropdownMenuItem(
                          value: y,
                          child: Text(y, style: TextStyle(color: c.textPrimary)),
                        )).toList(),
                        onChanged: (v) => setState(() => _selectedYear = v),
                        validator: (v) =>
                            v == null ? 'Select a year level' : null,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ── Section: Academic Period ──
                _SectionHeader(label: 'Academic Period', icon: Icons.calendar_today_outlined),
                const SizedBox(height: 12),

                _AdminCard(
                  child: Column(
                    children: [
                      // Session
                      DropdownButtonFormField<String>(
                        value: _selectedSession,
                        dropdownColor: c.cardBg,
                        style: TextStyle(color: c.textPrimary, fontSize: 15),
                        decoration: _inputDeco(
                          label: 'Session',
                          hint: 'e.g. 2023/2024',
                          icon: Icons.date_range_outlined,
                          c: c, cs: cs, isDark: isDark,
                        ),
                        items: _sessions.map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(s, style: TextStyle(color: c.textPrimary)),
                        )).toList(),
                        onChanged: (v) => setState(() => _selectedSession = v),
                        validator: (v) =>
                            v == null ? 'Select a session' : null,
                      ),
                      const SizedBox(height: 14),

                      // Semester
                      DropdownButtonFormField<String>(
                        value: _selectedSemester,
                        dropdownColor: c.cardBg,
                        style: TextStyle(color: c.textPrimary, fontSize: 15),
                        decoration: _inputDeco(
                          label: 'Semester',
                          hint: 'Select semester',
                          icon: Icons.bookmark_outline,
                          c: c, cs: cs, isDark: isDark,
                        ),
                        items: _semesters.map((s) => DropdownMenuItem(
                          value: s,
                          child: Text(s, style: TextStyle(color: c.textPrimary)),
                        )).toList(),
                        onChanged: (v) => setState(() => _selectedSemester = v),
                        validator: (v) =>
                            v == null ? 'Select a semester' : null,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ── Section: Files ──
                _SectionHeader(label: 'Attach Files', icon: Icons.attach_file_outlined),
                const SizedBox(height: 12),

                _AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [

                      // Question file
                      _FilePickerRow(
                        label: 'Question Paper',
                        sublabel: 'Required · PDF, DOC, DOCX · Max 20MB',
                        fileName: _questionName,
                        errorText: _questionFileError,
                        accentColor: cs.primary,
                        onPick: () => _pickFile(isAnswer: false),
                        onPreview: (_questionFile != null || _questionBytes != null)
                            ? () => _previewFile(isAnswer: false)
                            : null,
                        onClear: _questionName != null
                            ? () => _clearFile(isAnswer: false)
                            : null,
                        c: c,
                      ),

                      Divider(height: 28, color: c.divider),

                      // Answer file (optional)
                      _FilePickerRow(
                        label: 'Answer / Mark Scheme',
                        sublabel: 'Optional · PDF, DOC, DOCX · Max 20MB',
                        fileName: _answerName,
                        accentColor: Colors.teal,
                        onPick: () => _pickFile(isAnswer: true),
                        onPreview: (_answerFile != null || _answerBytes != null)
                            ? () => _previewFile(isAnswer: true)
                            : null,
                        onClear: _answerName != null
                            ? () => _clearFile(isAnswer: true)
                            : null,
                        c: c,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                // ── Submit button ──
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: _isUploading ? null : _submit,
                    icon: _isUploading
                        ? const SizedBox(
                            width: 20, height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.cloud_upload_outlined,
                            color: Colors.white),
                    label: Text(
                      _isUploading ? 'Uploading...' : 'Submit for Approval',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: cs.primary,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // Info note
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.primary.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: cs.primary.withOpacity(0.2)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline, color: cs.primary, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your upload will be reviewed by an admin before it becomes visible to students.',
                          style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                              height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco({
    required String label,
    required String hint,
    required IconData icon,
    required AppColors c,
    required ColorScheme cs,
    required bool isDark,
  }) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: c.textSecondary, fontSize: 14),
        hintStyle: TextStyle(color: c.textHint, fontSize: 13),
        prefixIcon: Icon(icon, color: c.textSecondary, size: 20),
        filled: true,
        fillColor: isDark ? c.surface : Colors.grey.shade50,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: cs.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
      );
}

// ─────────────────────────────────────────────
// FILE PICKER ROW
// ─────────────────────────────────────────────

class _FilePickerRow extends StatelessWidget {
  final String label;
  final String sublabel;
  final String? fileName;
  final String? errorText;
  final Color accentColor;
  final VoidCallback onPick;
  final VoidCallback? onPreview;
  final VoidCallback? onClear;
  final AppColors c;

  const _FilePickerRow({
    required this.label,
    required this.sublabel,
    required this.accentColor,
    required this.onPick,
    required this.c,
    this.fileName,
    this.errorText,
    this.onPreview,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final hasFile = fileName != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: accentColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                hasFile ? Icons.check_circle : Icons.upload_file_outlined,
                color: hasFile ? Colors.green : accentColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                          color: c.textPrimary)),
                  const SizedBox(height: 2),
                  Text(sublabel,
                      style:
                          TextStyle(fontSize: 11, color: c.textHint)),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // File name chip or pick button
        if (hasFile) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.green.withOpacity(0.3)),
            ),
            child: Row(children: [
              const Icon(Icons.insert_drive_file_outlined,
                  color: Colors.green, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(fileName!,
                    style: TextStyle(
                        fontSize: 12,
                        color: c.textPrimary,
                        fontWeight: FontWeight.w500),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              if (onPreview != null)
                GestureDetector(
                  onTap: onPreview,
                  child: const Icon(Icons.visibility_outlined,
                      size: 16, color: Colors.green),
                ),
              const SizedBox(width: 8),
              if (onClear != null)
                GestureDetector(
                  onTap: onClear,
                  child: const Icon(Icons.close,
                      size: 16, color: Colors.red),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onPick,
            icon: Icon(Icons.swap_horiz, size: 16, color: accentColor),
            label: Text('Replace file',
                style: TextStyle(color: accentColor, fontSize: 13)),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ] else ...[
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onPick,
              icon: Icon(Icons.attach_file, color: accentColor, size: 18),
              label: Text('Choose file',
                  style: TextStyle(
                      color: accentColor, fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: accentColor.withOpacity(0.5)),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],

        // Error text for required file
        if (errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(errorText!,
                style: const TextStyle(color: Colors.red, fontSize: 12)),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────
// SHARED WIDGETS
// ─────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String label;
  final IconData icon;
  const _SectionHeader({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = AppColors.of(context);
    return Row(children: [
      Icon(icon, color: cs.primary, size: 18),
      const SizedBox(width: 8),
      Text(label,
          style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: c.textPrimary)),
    ]);
  }
}

class _AdminCard extends StatelessWidget {
  final Widget child;
  const _AdminCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.divider),
      ),
      child: child,
    );
  }
}

// ─────────────────────────────────────────────
// PDF PREVIEW SCREEN
// ─────────────────────────────────────────────

class _PdfPreviewScreen extends StatelessWidget {
  final Uint8List bytes;
  final String title;
  const _PdfPreviewScreen({required this.bytes, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SfPdfViewer.memory(bytes),
    );
  }
}
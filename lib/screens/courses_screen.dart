// lib/screens/courses_screen.dart
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme/app_colors.dart';
import '../utils/error_handler.dart'; // ✅ Error Handler is back!

const String COURSES_BUCKET = 'courses';

class CoursesScreen extends StatefulWidget {
  final String role;
  final String userId;
  final String university;
  final String department;

  const CoursesScreen({
    super.key,
    required this.role,
    required this.userId,
    required this.university,
    required this.department,
  });

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  final _sb = Supabase.instance.client;

  bool _loading = true;
  bool _busy = false;
  
  bool _showOnlyMyUploads = false;
  List<Map<String, dynamic>> _all = [];
  List<Map<String, dynamic>> _filtered = [];

  bool get _isStaff => widget.role.toLowerCase().trim() == 'staff';

  @override
  void initState() {
    super.initState();
    if (_isStaff) {
      _showOnlyMyUploads = true; 
    }
    _fetchCourses();
  }

  String _safe(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9_\-\.]'), '_');

  void _applyFilter() {
    if (!mounted) return;
    
    if (_isStaff && _showOnlyMyUploads) {
      setState(() {
        _filtered = _all.where((c) => c['created_by'] == widget.userId).toList();
      });
    } else {
      setState(() {
        _filtered = List<Map<String, dynamic>>.from(_all);
      });
    }
  }

  Future<void> _fetchCourses() async {
    final uni = widget.university.trim();
    final dept = widget.department.trim();
    
    if (uni.isEmpty || dept.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _all = [];
          _filtered = [];
        });
      }
      return;
    }

    setState(() => _loading = true);
    try {
      final rows = await _sb
          .from('courses')
          .select('id, title, course_code, lecturer_name, file_url, file_name, file_path, is_free, price, currency, is_active, created_at, created_by')
          .eq('university', uni)
          .eq('department', dept)
          .eq('is_active', true)
          .order('created_at', ascending: false);
          
      _all = (rows as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      _applyFilter(); 
      
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ErrorHandler.clean(e))));
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // ✅ ADD & EDIT LOGIC
  // ─────────────────────────────────────────────────────────────────────────────

  Future<void> _showCourseFormDialog({Map<String, dynamic>? existingCourse}) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogCtx) => _CourseFormDialog(existingCourse: existingCourse),
    );

    if (result != null) {
      if (existingCourse == null) {
        await _createCourse(
          title: result['title'],
          code: result['code'],
          lecturer: result['lecturer'],
          file: result['file'],
          isFree: result['isFree'],
          price: result['price'],
        );
      } else {
        await _updateCourse(
          id: existingCourse['id'].toString(),
          oldFilePath: existingCourse['file_path']?.toString(),
          title: result['title'],
          code: result['code'],
          lecturer: result['lecturer'],
          newFile: result['file'], // Could be null if they didn't pick a new file
          isFree: result['isFree'],
          price: result['price'],
        );
      }
    }
  }

  Future<void> _createCourse({
    required String title, required String code, required String lecturer,
    required PlatformFile file, required bool isFree, required num? price,
  }) async {
    setState(() => _busy = true);
    final uni = widget.university.trim();
    final dept = widget.department.trim();
    final storage = _sb.storage.from(COURSES_BUCKET);
    String? uploadedPath;
    try {
      final safeName = _safe(file.name);
      final ts = DateTime.now().millisecondsSinceEpoch;
      final path = '${_safe(uni)}/${_safe(dept)}/${code.toUpperCase()}_${ts}_$safeName';
      uploadedPath = path;
      
      if (kIsWeb) {
        await storage.uploadBinary(path, file.bytes!);
      } else {
        await storage.upload(path, File(file.path!));
      }
      final fileUrl = storage.getPublicUrl(path).toString();
      
      await _sb.from('courses').insert({
        'university': uni, 'department': dept, 'course_code': code,
        'title': title, 'course_title': title, 'lecturer_name': lecturer,
        'file_url': fileUrl, 'file_path': path, 'file_name': file.name,
        'is_free': isFree, 'price': isFree ? null : price,
        'currency': 'NGN', 'is_active': true, 'created_by': widget.userId, 
      });
      
      await _fetchCourses();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ Course uploaded!')));
    } catch (e) {
      if (uploadedPath != null) { try { await storage.remove([uploadedPath]); } catch (_) {} }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ErrorHandler.clean(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _updateCourse({
    required String id, required String? oldFilePath, required String title, 
    required String code, required String lecturer, required PlatformFile? newFile, 
    required bool isFree, required num? price,
  }) async {
    setState(() => _busy = true);
    final storage = _sb.storage.from(COURSES_BUCKET);
    String? newUploadedPath;
    String? newFileUrl;
    String? newFileName;

    try {
      // If user selected a new file to replace the old one
      if (newFile != null) {
        final uni = widget.university.trim();
        final dept = widget.department.trim();
        final safeName = _safe(newFile.name);
        final ts = DateTime.now().millisecondsSinceEpoch;
        newUploadedPath = '${_safe(uni)}/${_safe(dept)}/${code.toUpperCase()}_${ts}_$safeName';
        
        if (kIsWeb) {
          await storage.uploadBinary(newUploadedPath, newFile.bytes!);
        } else {
          await storage.upload(newUploadedPath, File(newFile.path!));
        }
        newFileUrl = storage.getPublicUrl(newUploadedPath).toString();
        newFileName = newFile.name;
      }

      final updates = {
        'title': title, 'course_title': title, 'course_code': code,
        'lecturer_name': lecturer, 'is_free': isFree, 'price': isFree ? null : price,
      };

      if (newFileUrl != null && newUploadedPath != null && newFileName != null) {
        updates['file_url'] = newFileUrl;
        updates['file_path'] = newUploadedPath;
        updates['file_name'] = newFileName;
      }

      await _sb.from('courses').update(updates).eq('id', id);

      // Clean up the old file from storage if we uploaded a new one
      if (newFile != null && oldFilePath != null && oldFilePath.isNotEmpty) {
        try { await storage.remove([oldFilePath]); } catch (_) {}
      }

      await _fetchCourses();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ Course updated successfully!')));
    } catch (e) {
      if (newUploadedPath != null) { try { await storage.remove([newUploadedPath]); } catch (_) {} }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ErrorHandler.clean(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // ✅ DELETE LOGIC
  // ─────────────────────────────────────────────────────────────────────────────

  Future<void> _deleteCourse(String id, String? filePath) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Course?'),
        content: const Text('Are you sure you want to permanently delete this course and its PDF file?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _busy = true);
    try {
      // Delete from database
      await _sb.from('courses').delete().eq('id', id);
      
      // Delete actual file from storage bucket
      if (filePath != null && filePath.isNotEmpty) {
        try { await _sb.storage.from(COURSES_BUCKET).remove([filePath]); } catch (_) {}
      }
      
      await _fetchCourses();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('🗑️ Course deleted.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ErrorHandler.clean(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showCourseLink(String url) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Course PDF Link'),
        content: SelectableText(url),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ Link copied')));
            },
            child: const Text('Copy'),
          ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ],
      ),
    );
  }

  void _showPayPrompt({required String title, required String amount}) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Paid Course'),
        content: Text('This course is ₦$amount.\n\nPayment flow comes next.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    ));

    if (_loading) {
      return SafeArea(
        child: Center(
          child: CircularProgressIndicator(color: cs.primary),
        ),
      );
    }

    return SafeArea(
      top: true,
      bottom: false,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isStaff ? 'Handouts / Courses' : 'Courses',
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: _busy ? null : _fetchCourses,
                      icon: Icon(Icons.refresh, color: c.textSecondary),
                    ),
                    if (_isStaff)
                      Container(
                        margin: const EdgeInsets.only(left: 8),
                        child: ElevatedButton.icon(
                          onPressed: _busy ? null : () => _showCourseFormDialog(),
                          icon: const Icon(Icons.cloud_upload_outlined, size: 18, color: Colors.white),
                          label: const Text('Upload', style: TextStyle(color: Colors.white)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: cs.primary,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            elevation: 0,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),

                if (_isStaff) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.divider),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _showOnlyMyUploads = false);
                              _applyFilter();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: !_showOnlyMyUploads ? cs.primary.withOpacity(0.1) : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text('All Courses', 
                                  style: TextStyle(
                                    color: !_showOnlyMyUploads ? cs.primary : c.textSecondary,
                                    fontWeight: !_showOnlyMyUploads ? FontWeight.bold : FontWeight.normal,
                                  )
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _showOnlyMyUploads = true);
                              _applyFilter();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: _showOnlyMyUploads ? cs.primary.withOpacity(0.1) : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Center(
                                child: Text('My Uploads', 
                                  style: TextStyle(
                                    color: _showOnlyMyUploads ? cs.primary : c.textSecondary,
                                    fontWeight: _showOnlyMyUploads ? FontWeight.bold : FontWeight.normal,
                                  )
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.divider),
                    ),
                    child: _loading
                        ? const Center(child: CircularProgressIndicator())
                        : _filtered.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.book_outlined, size: 56, color: c.iconMuted),
                                    const SizedBox(height: 12),
                                    Text(
                                      _showOnlyMyUploads ? "You haven't uploaded any courses yet." : 'No courses available yet',
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.textSecondary),
                                    ),
                                  ],
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                itemCount: _filtered.length,
                                separatorBuilder: (_, __) => Divider(height: 1, color: c.divider),
                                itemBuilder: (_, i) {
                                  final course = _filtered[i];
                                  final title = (course['title'] ?? course['course_title'] ?? '').toString();
                                  final code = (course['course_code'] ?? '').toString();
                                  final lecturer = (course['lecturer_name'] ?? '').toString();
                                  final fileName = (course['file_name'] ?? 'PDF').toString();
                                  final isFree = course['is_free'] == true;
                                  final price = course['price'];
                                  final currency = (course['currency'] ?? 'NGN').toString();
                                  final url = (course['file_url'] ?? '').toString();
                                  final isMyUpload = _isStaff && course['created_by'] == widget.userId;

                                  final badgeText = isFree
                                      ? 'FREE'
                                      : (currency.toUpperCase() == 'NGN' ? '₦${price ?? ''}' : '$currency ${price ?? ''}');

                                  return ListTile(
                                    leading: Container(
                                      width: 40, height: 40,
                                      decoration: BoxDecoration(
                                        color: cs.primary.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(Icons.menu_book_outlined, color: cs.primary, size: 20),
                                    ),
                                    title: Text(
                                      '$code — $title',
                                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: c.textPrimary),
                                    ),
                                    subtitle: Text(
                                      '$lecturer • $fileName',
                                      style: TextStyle(fontSize: 12, color: c.textSecondary),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: isFree
                                                ? Colors.green.withOpacity(isDark ? 0.2 : 0.12)
                                                : Colors.orange.withOpacity(isDark ? 0.2 : 0.12),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            badgeText,
                                            style: TextStyle(
                                              fontSize: 11, fontWeight: FontWeight.w700,
                                              color: isFree ? Colors.green : Colors.orange,
                                            ),
                                          ),
                                        ),
                                        // ✅ Add Edit & Delete Options for Staff owners
                                        if (isMyUpload) ...[
                                          const SizedBox(width: 8),
                                          PopupMenuButton<String>(
                                            icon: Icon(Icons.more_vert, color: c.textSecondary, size: 20),
                                            onSelected: (val) {
                                              if (val == 'edit') {
                                                _showCourseFormDialog(existingCourse: course);
                                              } else if (val == 'delete') {
                                                _deleteCourse(course['id'].toString(), course['file_path']?.toString());
                                              }
                                            },
                                            itemBuilder: (_) => [
                                              const PopupMenuItem(value: 'edit', child: Text('Edit Info / File')),
                                              const PopupMenuItem(value: 'delete', child: Text('Delete Course', style: TextStyle(color: Colors.red))),
                                            ],
                                          )
                                        ]
                                      ],
                                    ),
                                    onTap: () {
                                      if (url.isEmpty) return;
                                      if (!_isStaff && !isFree) {
                                        _showPayPrompt(title: title, amount: (price ?? '').toString());
                                        return;
                                      }
                                      _showCourseLink(url);
                                    },
                                  );
                                },
                              ),
                  ),
                ),
              ],
            ),
          ),
          if (_busy)
            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(0.12),
                child: const Center(child: CircularProgressIndicator()),
              ),
            ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ✅ DEDICATED DIALOG WIDGET (Handles Both Upload and Edit)
// ─────────────────────────────────────────────────────────────────────────────
class _CourseFormDialog extends StatefulWidget {
  final Map<String, dynamic>? existingCourse;
  
  const _CourseFormDialog({this.existingCourse});

  @override
  State<_CourseFormDialog> createState() => _CourseFormDialogState();
}

class _CourseFormDialogState extends State<_CourseFormDialog> {
  final titleCtrl = TextEditingController();
  final codeCtrl = TextEditingController();
  final lecturerCtrl = TextEditingController();
  final priceCtrl = TextEditingController();
  PlatformFile? picked;
  bool isFree = true;

  @override
  void initState() {
    super.initState();
    if (widget.existingCourse != null) {
      final c = widget.existingCourse!;
      titleCtrl.text = (c['title'] ?? c['course_title'] ?? '').toString();
      codeCtrl.text = (c['course_code'] ?? '').toString();
      lecturerCtrl.text = (c['lecturer_name'] ?? '').toString();
      isFree = c['is_free'] == true;
      if (!isFree && c['price'] != null) {
        priceCtrl.text = c['price'].toString();
      }
    }
  }

  @override
  void dispose() {
    titleCtrl.dispose();
    codeCtrl.dispose();
    lecturerCtrl.dispose();
    priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPdf() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );
    if (res == null) return;
    setState(() => picked = res.files.single);
  }

  void _submit() {
    final title = titleCtrl.text.trim();
    final code = codeCtrl.text.trim();
    final lecturer = lecturerCtrl.text.trim();
    
    if (title.isEmpty || code.isEmpty || lecturer.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill all text fields.')));
      return;
    }
    
    // If it's a NEW upload, file is required. If EDITING, file is optional (they can keep the old one).
    if (widget.existingCourse == null && picked == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Attach a PDF file.')));
      return;
    }
    
    num? price;
    if (!isFree) {
      final p = priceCtrl.text.trim();
      if (p.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a price or set as free.')));
        return;
      }
      price = num.tryParse(p);
      if (price == null || price <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invalid price.')));
        return;
      }
    }
    
    Navigator.pop(context, {
      'title': title,
      'code': code,
      'lecturer': lecturer,
      'file': picked,
      'isFree': isFree,
      'price': price,
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingCourse != null;
    final oldFileName = isEditing ? (widget.existingCourse!['file_name'] ?? 'Existing PDF') : '';

    return AlertDialog(
      title: Text(isEditing ? 'Edit Course' : 'Upload Course (PDF)'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Course Title')),
              const SizedBox(height: 10),
              TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Course Code')),
              const SizedBox(height: 10),
              TextField(controller: lecturerCtrl, decoration: const InputDecoration(labelText: 'Lecturer Name')),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(child: Text('Free course?', style: TextStyle(fontWeight: FontWeight.w600))),
                  Switch(value: isFree, onChanged: (v) => setState(() => isFree = v)),
                ],
              ),
              if (!isFree) ...[
                TextField(
                  controller: priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Price (₦)', hintText: 'e.g. 1500'),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickPdf,
                      icon: const Icon(Icons.attach_file),
                      label: Text(isEditing ? 'Replace PDF' : 'Attach PDF'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  if (picked != null) const Icon(Icons.check_circle, color: Colors.green),
                ],
              ),
              if (picked != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('New: ${picked!.name}',
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.primary),
                      overflow: TextOverflow.ellipsis),
                ),
              ] else if (isEditing) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Current: $oldFileName',
                      style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                      overflow: TextOverflow.ellipsis),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _submit,
          child: Text(isEditing ? 'Update' : 'Upload'),
        ),
      ],
    );
  }
}
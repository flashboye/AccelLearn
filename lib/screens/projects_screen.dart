// lib/screens/projects_screen.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'offline_pdf_screen.dart';
import 'paystack_webview_screen.dart';
import '../theme/app_colors.dart';
import '../utils/error_handler.dart'; // ✅ Error Handler is back!

const String PROJECTS_BUCKET = 'projects';

class ProjectsScreen extends StatefulWidget {
  final String role;
  final String userId;
  final String university;
  final String department;

  const ProjectsScreen({
    super.key,
    required this.role,
    required this.userId,
    required this.university,
    required this.department,
  });

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _sb = Supabase.instance.client;

  bool _loading = true;
  bool _busy = false;
  String _query = '';
  
  bool _showOnlyMyUploads = false; 

  List<Map<String, dynamic>> _all = [];
  List<Map<String, dynamic>> _filtered = [];
  final Set<String> _paidProjectIds = {};
  final Set<String> _offlineProjectIds = {};

  bool get _isStaff => widget.role.toLowerCase().trim() == 'staff';
  String _safe(String s) => s.replaceAll(RegExp(r'[^A-Za-z0-9_\-\.]'), '_');
  String _norm(String s) => s.trim().toLowerCase();

  @override
  void initState() {
    super.initState();
    if (_isStaff) {
      _showOnlyMyUploads = true; 
    }
    _bootstrap();
  }

  Future<void> _bootstrap() async => _fetchProjects();

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _safeRun(Future<void> Function() fn) async {
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      await fn();
    } catch (e) {
      _toast(ErrorHandler.clean(e));
    } finally {
      if (!mounted) return;
      setState(() => _busy = false);
    }
  }

  Map<String, dynamic> _asMap(dynamic data) {
    if (data == null) return {};
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      } catch (_) {}
    }
    return {'raw': data};
  }

  Future<Map<String, dynamic>> _invokeJson(String fn, {required Map<String, dynamic> body}) async {
    final res = await _sb.functions.invoke(fn, body: body);
    final map = _asMap(res.data);
    if (res.status < 200 || res.status >= 300) {
      final msg = (map['error'] ?? map['message'] ?? 'Request failed').toString();
      final details = (map['details'] ?? '').toString();
      throw Exception(details.isEmpty ? msg : '$msg • $details');
    }
    return map;
  }

  void _applyFilter([String? q]) {
    final query = (q ?? _query).trim().toLowerCase();
    if (!mounted) return;
    
    List<Map<String, dynamic>> baseList = _all;
    
    if (_isStaff && _showOnlyMyUploads) {
      baseList = _all.where((p) => p['uploaded_by'] == widget.userId).toList();
    }

    if (query.isEmpty) {
      setState(() => _filtered = List<Map<String, dynamic>>.from(baseList));
      return;
    }
    
    setState(() {
      _filtered = baseList.where((p0) {
        final t = (p0['title'] ?? '').toString().toLowerCase();
        final d = (p0['description'] ?? '').toString().toLowerCase();
        return t.contains(query) || d.contains(query);
      }).toList();
    });
  }

  Future<void> _fetchProjects() async {
    final uniKey = _norm(widget.university);
    final deptKey = _norm(widget.department);
    
    if (uniKey.isEmpty || deptKey.isEmpty) {
      if (mounted) {
        setState(() {
          _loading = false;
          _all = [];
          _filtered = [];
        });
      }
      return;
    }

    if (!mounted) return;
    setState(() => _loading = true);
    
    try {
      // ✅ Included file_path so we can delete/replace PDFs later
      final rows = await _sb
          .from('project_materials')
          .select('id, title, description, file_url, file_name, file_path, is_free, price, currency, is_active, created_at, uploaded_by')
          .eq('university', uniKey)
          .eq('department', deptKey)
          .eq('is_active', true)
          .order('created_at', ascending: false);
          
      _all = (rows as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      await _fetchPaidProjects();
      await _refreshOfflineCacheStatus();
      if (!mounted) return;
      
      _applyFilter(_query); 
    } catch (e) {
      _toast(ErrorHandler.clean(e));
    } finally {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _fetchPaidProjects() async {
    if (_isStaff) return;
    final rows = await _sb
        .from('project_purchases')
        .select('project_id')
        .eq('user_id', widget.userId)
        .eq('status', 'paid');
    _paidProjectIds
      ..clear()
      ..addAll((rows as List)
          .map((e) => (e as Map)['project_id'].toString())
          .where((id) => id.isNotEmpty));
  }

  Future<Directory> _cacheFolder() async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(dir.path, 'projects_cache'));
    if (!await folder.exists()) await folder.create(recursive: true);
    return folder;
  }

  Future<String> _localPdfPath({required String projectId, required String fileName}) async {
    final folder = await _cacheFolder();
    final safeName = fileName.toLowerCase().endsWith('.pdf') ? fileName : '$fileName.pdf';
    return p.join(folder.path, '$projectId-$safeName');
  }

  Future<void> _refreshOfflineCacheStatus() async {
    _offlineProjectIds.clear();
    final folder = await _cacheFolder();
    final files = folder.listSync().whereType<File>();
    for (final f in files) {
      final base = p.basename(f.path);
      final dash = base.indexOf('-');
      if (dash > 0) {
        final pid = base.substring(0, dash);
        if (pid.isNotEmpty) _offlineProjectIds.add(pid);
      }
    }
  }

  Future<String> _downloadToLocal({required String signedUrl, required String localPath}) async {
    final dio = Dio();
    final res = await dio.get<List<int>>(signedUrl,
        options: Options(responseType: ResponseType.bytes, followRedirects: true,
            receiveTimeout: const Duration(seconds: 30), sendTimeout: const Duration(seconds: 30)));
    final bytes = res.data;
    if (bytes == null || bytes.isEmpty) throw Exception('Failed to download file.');
    final f = File(localPath);
    await f.writeAsBytes(bytes, flush: true);
    return localPath;
  }

  Future<void> _openProject({required String projectId, required String fileName}) async {
    await _safeRun(() async {
      final map = await _invokeJson('project_signed_url', body: {'project_id': projectId, 'expires_in': 600});
      final signedUrl = (map['url'] ?? '').toString();
      final fnFromServer = (map['file_name'] ?? '').toString().trim();
      final finalFileName = fnFromServer.isNotEmpty ? fnFromServer : fileName;
      if (signedUrl.isEmpty) throw Exception('No signed url returned.');
      final localPath = await _localPdfPath(projectId: projectId, fileName: finalFileName);
      if (!await File(localPath).exists()) {
        await _downloadToLocal(signedUrl: signedUrl, localPath: localPath);
        _offlineProjectIds.add(projectId);
      }
      if (!mounted) return;
      await Navigator.push(context,
          MaterialPageRoute(builder: (_) => OfflinePdfScreen(filePath: localPath, title: finalFileName)));
    });
  }

  Future<void> _saveOffline({required String projectId, required String fileName}) async {
    await _safeRun(() async {
      final map = await _invokeJson('project_signed_url', body: {'project_id': projectId, 'expires_in': 600});
      final signedUrl = (map['url'] ?? '').toString();
      final fnFromServer = (map['file_name'] ?? '').toString().trim();
      final finalFileName = fnFromServer.isNotEmpty ? fnFromServer : fileName;
      if (signedUrl.isEmpty) throw Exception('No signed url returned.');
      final localPath = await _localPdfPath(projectId: projectId, fileName: finalFileName);
      await _downloadToLocal(signedUrl: signedUrl, localPath: localPath);
      _offlineProjectIds.add(projectId);
      if (mounted) setState(() {});
      _toast('✅ Saved offline');
    });
  }

  Future<void> _exportProjectPdf({required String projectId, required String fileName}) async {
    await _safeRun(() async {
      final map = await _invokeJson('project_signed_url', body: {'project_id': projectId, 'expires_in': 600});
      final signedUrl = (map['url'] ?? '').toString();
      final fnFromServer = (map['file_name'] ?? '').toString().trim();
      final finalFileName = fnFromServer.isNotEmpty ? fnFromServer : fileName;
      if (signedUrl.isEmpty) throw Exception('No signed url returned.');
      final cachedPath = await _localPdfPath(projectId: projectId, fileName: finalFileName);
      final cachedFile = File(cachedPath);
      if (!await cachedFile.exists()) {
        await _downloadToLocal(signedUrl: signedUrl, localPath: cachedPath);
        _offlineProjectIds.add(projectId);
      }
      final Uint8List bytes = await cachedFile.readAsBytes();
      final savedPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save PDF to…',
        fileName: finalFileName.toLowerCase().endsWith('.pdf') ? finalFileName : '$finalFileName.pdf',
        type: FileType.custom, allowedExtensions: const ['pdf'], bytes: bytes,
      );
      if (savedPath == null) return;
      _toast('✅ Exported successfully');
    });
  }

  Future<void> _clearOffline({required String projectId}) async {
    await _safeRun(() async {
      final folder = await _cacheFolder();
      final files = folder.listSync().whereType<File>();
      int removed = 0;
      for (final f in files) {
        if (p.basename(f.path).startsWith('$projectId-')) {
          try { await f.delete(); removed++; } catch (_) {}
        }
      }
      _offlineProjectIds.remove(projectId);
      if (mounted) setState(() {});
      _toast(removed > 0 ? '✅ Offline copy cleared' : 'No offline copy found');
    });
  }

  Future<void> _refreshAfterPaymentReturn() async {
    await _fetchPaidProjects();
    await _refreshOfflineCacheStatus();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _handleSuccessfulPayment({required String projectId, required String fileName}) async {
    await _refreshAfterPaymentReturn();
    final isNowPaid = _paidProjectIds.contains(projectId);
    if (!isNowPaid) {
      _toast('Payment is still syncing. Wait a few seconds and try again.');
      return;
    }
    _toast('✅ Payment verified');
    await _openProject(projectId: projectId, fileName: fileName);
  }

  Future<void> _startPaystackCheckout({required String projectId, required String fileName}) async {
    await _safeRun(() async {
      final map = await _invokeJson('paystack_checkout_url', body: {'project_id': projectId});
      if (map['already_paid'] == true) {
        await _handleSuccessfulPayment(projectId: projectId, fileName: fileName);
        return;
      }
      final authUrl = (map['authorization_url'] ?? '').toString();
      final ref = (map['reference'] ?? '').toString();
      if (authUrl.isEmpty || ref.isEmpty) throw Exception('Invalid Paystack response.');
      final paid = await Navigator.push<bool>(context,
          MaterialPageRoute(builder: (_) => PaystackWebViewScreen(authorizationUrl: authUrl, reference: ref)));
      await _refreshAfterPaymentReturn();
      final isNowPaid = _paidProjectIds.contains(projectId);
      if (paid == true || isNowPaid) {
        await _handleSuccessfulPayment(projectId: projectId, fileName: fileName);
      } else {
        _toast('Payment not confirmed yet. If you already paid, reopen and tap "Verify payment".');
      }
    });
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // ✅ ADD, EDIT & DELETE LOGIC
  // ─────────────────────────────────────────────────────────────────────────────

  Future<void> _showProjectFormDialog({Map<String, dynamic>? existingProject}) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogCtx) => _ProjectFormDialog(existingProject: existingProject),
    );

    if (result != null) {
      if (existingProject == null) {
        await _createProject(
          title: result['title'],
          desc: result['desc'],
          file: result['file'],
          isFree: result['isFree'],
          price: result['price'],
        );
      } else {
        await _updateProject(
          id: existingProject['id'].toString(),
          oldFilePath: existingProject['file_path']?.toString(),
          title: result['title'],
          desc: result['desc'],
          newFile: result['file'],
          isFree: result['isFree'],
          price: result['price'],
        );
      }
    }
  }

  Future<void> _createProject({
    required String title, required String desc,
    required PlatformFile file, required bool isFree, required num? price,
  }) async {
    setState(() => _busy = true);
    final uni = _norm(widget.university);
    final dept = _norm(widget.department);
    final storage = _sb.storage.from(PROJECTS_BUCKET);
    String? uploadedPath;
    
    try {
      final safeName = _safe(file.name);
      final ts = DateTime.now().millisecondsSinceEpoch;
      
      final path = '$uni/$dept/PROJ_${ts}_$safeName';
      uploadedPath = path;
      
      if (kIsWeb) {
        await storage.uploadBinary(path, file.bytes!);
      } else {
        await storage.upload(path, File(file.path!));
      }
      
      final fileUrl = storage.getPublicUrl(path).toString();
      
      await _sb.from('project_materials').insert({
        'university': uni, 
        'department': dept,
        'title': title, 
        'description': desc,
        'file_url': fileUrl, 
        'file_path': path, // Important for deletion
        'file_name': file.name,
        'is_free': isFree, 
        'price': isFree ? null : price,
        'currency': 'NGN', 
        'is_active': true, 
        'uploaded_by': widget.userId, 
      });
      
      await _fetchProjects();
      _toast(isFree ? '✅ Project uploaded (Free)' : '✅ Project uploaded (₦${price?.toString() ?? ''})');
      
    } catch (e) {
      if (uploadedPath != null) { try { await storage.remove([uploadedPath]); } catch (_) {} }
      _toast(ErrorHandler.clean(e));
    } finally {
      if (!mounted) return;
      setState(() => _busy = false);
    }
  }

  Future<void> _updateProject({
    required String id, required String? oldFilePath, required String title, 
    required String desc, required PlatformFile? newFile, 
    required bool isFree, required num? price,
  }) async {
    setState(() => _busy = true);
    final storage = _sb.storage.from(PROJECTS_BUCKET);
    String? newUploadedPath;
    String? newFileUrl;
    String? newFileName;

    try {
      if (newFile != null) {
        final uni = _norm(widget.university);
        final dept = _norm(widget.department);
        final safeName = _safe(newFile.name);
        final ts = DateTime.now().millisecondsSinceEpoch;
        newUploadedPath = '$uni/$dept/PROJ_${ts}_$safeName';
        
        if (kIsWeb) {
          await storage.uploadBinary(newUploadedPath, newFile.bytes!);
        } else {
          await storage.upload(newUploadedPath, File(newFile.path!));
        }
        newFileUrl = storage.getPublicUrl(newUploadedPath).toString();
        newFileName = newFile.name;
      }

      final updates = {
        'title': title, 'description': desc,
        'is_free': isFree, 'price': isFree ? null : price,
      };

      if (newFileUrl != null && newUploadedPath != null && newFileName != null) {
        updates['file_url'] = newFileUrl;
        updates['file_path'] = newUploadedPath;
        updates['file_name'] = newFileName;
      }

      await _sb.from('project_materials').update(updates).eq('id', id);

      if (newFile != null && oldFilePath != null && oldFilePath.isNotEmpty) {
        try { await storage.remove([oldFilePath]); } catch (_) {}
      }

      await _fetchProjects();
      _toast('✅ Project updated successfully!');
    } catch (e) {
      if (newUploadedPath != null) { try { await storage.remove([newUploadedPath]); } catch (_) {} }
      _toast(ErrorHandler.clean(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteProject(String id, String? filePath) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Project?'),
        content: const Text('Are you sure you want to permanently delete this project and its PDF file?'),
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
      await _sb.from('project_materials').delete().eq('id', id);
      if (filePath != null && filePath.isNotEmpty) {
        try { await _sb.storage.from(PROJECTS_BUCKET).remove([filePath]); } catch (_) {}
      }
      await _fetchProjects();
      _toast('🗑️ Project deleted.');
    } catch (e) {
      _toast(ErrorHandler.clean(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showPaySheet({
    required String projectId, required String title,
    required num amountNgn, required String fileName,
  }) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(top: BorderSide(color: c.divider)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: c.divider,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(isDark ? 0.2 : 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.lock_outline, color: Colors.orange, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(title,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.divider),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text('One-time purchase',
                        style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary))),
                    Text('₦${amountNgn.toStringAsFixed(0)}',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: c.textPrimary)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Not now'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _busy ? null : () async {
                        Navigator.pop(context);
                        await _startPaystackCheckout(projectId: projectId, fileName: fileName);
                      },
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Pay with Paystack'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('After payment, verification happens automatically.',
                  style: TextStyle(fontSize: 12, color: c.textSecondary)),
            ],
          ),
        ),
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
            padding: const EdgeInsets.all(16),
            child: RefreshIndicator(
              onRefresh: _fetchProjects,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Projects',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh',
                        onPressed: _busy ? null : _fetchProjects,
                        icon: Icon(Icons.refresh, color: c.textSecondary),
                      ),
                      if (_isStaff)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          child: ElevatedButton.icon(
                            onPressed: _busy ? null : () => _showProjectFormDialog(),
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
                  const SizedBox(height: 4),
                  Text(
                    '${widget.university} • ${widget.department}',
                    style: TextStyle(fontSize: 13, color: c.textSecondary),
                  ),
                  const SizedBox(height: 14),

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
                                  child: Text('All Projects', 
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
                    const SizedBox(height: 14),
                  ],

                  TextField(
                    key: ValueKey('projects_search_${widget.userId}'),
                    textInputAction: TextInputAction.search,
                    style: TextStyle(color: c.textPrimary),
                    onChanged: (v) { _query = v; _applyFilter(v); },
                    onSubmitted: (v) {
                      _query = v; _applyFilter(v);
                      FocusScope.of(context).unfocus();
                    },
                    decoration: InputDecoration(
                      hintText: 'Search projects by name...',
                      prefixIcon: Icon(Icons.search, color: c.iconMuted),
                      suffixIcon: IconButton(
                        icon: Icon(Icons.close, color: c.iconMuted),
                        onPressed: () {
                          _query = ''; _applyFilter('');
                          FocusScope.of(context).unfocus();
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: c.cardBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: c.divider),
                      ),
                      child: _filtered.isEmpty
                          ? ListView(
                              children: [
                                const SizedBox(height: 100),
                                Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.folder_open_outlined,
                                          size: 56, color: c.iconMuted),
                                      const SizedBox(height: 12),
                                      Text(
                                        _showOnlyMyUploads ? "You haven't uploaded any projects yet." : 'No projects available yet',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                          color: c.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              itemCount: _filtered.length,
                              separatorBuilder: (_, __) =>
                                  Divider(height: 1, color: c.divider),
                              itemBuilder: (_, i) {
                                final p0 = _filtered[i];
                                final id = (p0['id'] ?? '').toString();
                                final title = (p0['title'] ?? '').toString();
                                final desc = (p0['description'] ?? '').toString();
                                final fileName = (p0['file_name'] ?? 'project.pdf').toString();
                                final isFree = p0['is_free'] == true;
                                final priceRaw = p0['price'];
                                final currency = (p0['currency'] ?? 'NGN').toString();
                                final priceNum = (priceRaw is num) ? priceRaw : num.tryParse('$priceRaw') ?? 0;
                                final isPaid = _paidProjectIds.contains(id);
                                final isOffline = _offlineProjectIds.contains(id);
                                final isMyUpload = _isStaff && p0['uploaded_by'] == widget.userId;

                                final badgeText = isFree
                                    ? 'FREE'
                                    : (isPaid
                                        ? 'PAID'
                                        : (currency.toUpperCase() == 'NGN'
                                            ? '₦${priceNum.toStringAsFixed(0)}'
                                            : '$currency ${priceNum.toStringAsFixed(0)}'));

                                final badgeColor = isFree
                                    ? Colors.green
                                    : (isPaid ? cs.primary : Colors.orange);

                                return ListTile(
                                  leading: Container(
                                    width: 40, height: 40,
                                    decoration: BoxDecoration(
                                      color: cs.primary.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(Icons.picture_as_pdf, color: cs.primary, size: 20),
                                  ),
                                  title: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary),
                                  ),
                                  subtitle: Text(
                                    desc.isEmpty ? fileName : '$desc\n$fileName',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (!_isStaff && !isFree && isPaid)
                                        PopupMenuButton<String>(
                                          tooltip: 'Options',
                                          icon: Icon(Icons.more_vert, color: c.textSecondary),
                                          onSelected: (v) async {
                                            if (v == 'open') await _openProject(projectId: id, fileName: fileName);
                                            else if (v == 'offline') await _saveOffline(projectId: id, fileName: fileName);
                                            else if (v == 'export') await _exportProjectPdf(projectId: id, fileName: fileName);
                                            else if (v == 'clear') await _clearOffline(projectId: id);
                                          },
                                          itemBuilder: (_) => [
                                            const PopupMenuItem(value: 'open', child: Text('Open')),
                                            const PopupMenuItem(value: 'offline', child: Text('Save offline')),
                                            const PopupMenuItem(value: 'export', child: Text('Export to phone')),
                                            const PopupMenuDivider(),
                                            const PopupMenuItem(value: 'clear', child: Text('Clear offline copy')),
                                          ],
                                        ),
                                      if (isOffline) ...[
                                        const SizedBox(width: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: c.surface,
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(color: c.divider),
                                          ),
                                          child: Text('OFFLINE',
                                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: c.textSecondary)),
                                        ),
                                        const SizedBox(width: 6),
                                      ] else
                                        const SizedBox(width: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: badgeColor.withOpacity(isDark ? 0.2 : 0.12),
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(badgeText,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: badgeColor,
                                            )),
                                      ),
                                      // ✅ Add Edit & Delete Options for Staff owners
                                      if (isMyUpload) ...[
                                        const SizedBox(width: 8),
                                        PopupMenuButton<String>(
                                          icon: Icon(Icons.more_vert, color: c.textSecondary, size: 20),
                                          onSelected: (val) {
                                            if (val == 'edit') {
                                              _showProjectFormDialog(existingProject: p0);
                                            } else if (val == 'delete') {
                                              _deleteProject(id, p0['file_path']?.toString());
                                            }
                                          },
                                          itemBuilder: (_) => [
                                            const PopupMenuItem(value: 'edit', child: Text('Edit Info / File')),
                                            const PopupMenuItem(value: 'delete', child: Text('Delete Project', style: TextStyle(color: Colors.red))),
                                          ],
                                        )
                                      ]
                                    ],
                                  ),
                                  onTap: () {
                                    if (id.isEmpty) return;
                                    
                                    if (!_isStaff && !isFree && !isPaid) {
                                      _showPaySheet(projectId: id, title: title, amountNgn: priceNum, fileName: fileName);
                                      return;
                                    }
                                    _openProject(projectId: id, fileName: fileName);
                                  },
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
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
class _ProjectFormDialog extends StatefulWidget {
  final Map<String, dynamic>? existingProject;

  const _ProjectFormDialog({this.existingProject});

  @override
  State<_ProjectFormDialog> createState() => _ProjectFormDialogState();
}

class _ProjectFormDialogState extends State<_ProjectFormDialog> {
  final titleCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  final priceCtrl = TextEditingController();
  PlatformFile? picked;
  bool isFree = true;

  @override
  void initState() {
    super.initState();
    if (widget.existingProject != null) {
      final p = widget.existingProject!;
      titleCtrl.text = (p['title'] ?? '').toString();
      descCtrl.text = (p['description'] ?? '').toString();
      isFree = p['is_free'] == true;
      if (!isFree && p['price'] != null) {
        priceCtrl.text = p['price'].toString();
      }
    }
  }

  @override
  void dispose() {
    titleCtrl.dispose();
    descCtrl.dispose();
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
    final desc = descCtrl.text.trim();
    
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a project title.')));
      return;
    }

    if (widget.existingProject == null && picked == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please attach a PDF file.')));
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
      'desc': desc,
      'file': picked,
      'isFree': isFree,
      'price': price,
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingProject != null;
    final oldFileName = isEditing ? (widget.existingProject!['file_name'] ?? 'Existing PDF') : '';

    return AlertDialog(
      title: Text(isEditing ? 'Edit Project' : 'Upload Project (PDF)'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl, 
                decoration: const InputDecoration(labelText: 'Project Title'),
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl, 
                decoration: const InputDecoration(labelText: 'Short Description (Optional)'),
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Expanded(child: Text('Free project?', style: TextStyle(fontWeight: FontWeight.w600))),
                  Switch(value: isFree, onChanged: (v) => setState(() => isFree = v)),
                ],
              ),
              if (!isFree) ...[
                TextField(
                  controller: priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Price (₦)', hintText: 'e.g. 2500'),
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
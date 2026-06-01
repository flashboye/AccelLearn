// lib/screens/admin_dashboard.dart
import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart'; // ✅ replaces dart:html for mobile

/// Admin dashboard to view pending/approved questions, preview, approve, delete.
class AdminDashboardScreen extends StatefulWidget {
  final SupabaseClient supabase;

  const AdminDashboardScreen({super.key, required this.supabase});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  bool _loading = false;
  List<Map<String, dynamic>> _rows = [];
  String _tab = 'pending';
  String _search = '';
  String? _filterYear;
  String? _filterSession;

  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchRows();
  }

  Future<void> _fetchRows() async {
    setState(() => _loading = true);
    try {
      dynamic q = widget.supabase.from('questions').select('*');

      if (_tab == 'pending') {
        q = q.eq('approved', false);
      } else {
        q = q.eq('approved', true);
      }

      if (_filterYear != null && _filterYear!.isNotEmpty) q = q.eq('year', _filterYear);
      if (_filterSession != null && _filterSession!.isNotEmpty) q = q.eq('session', _filterSession);

      final s = _search.trim();
      if (s.isNotEmpty) {
        try {
          q = q.filter('title', 'ilike', '%$s%').or('course_code.ilike.%$s%');
        } catch (_) {
          try {
            q = q.filter('title', 'ilike', '%$s%');
          } catch (_) {
            q = q.eq('title', s).or('course_code.eq.$s');
          }
        }
      }

      try {
        q = q.order('timestamp', ascending: false);
      } catch (_) {}

      final resp = await q;
      final rows = <Map<String, dynamic>>[];

      if (resp is List) {
        for (final e in resp) {
          if (e is Map) rows.add(Map<String, dynamic>.from(e.cast<String, dynamic>()));
        }
      } else if (resp is Map && resp['data'] is List) {
        for (final e in (resp['data'] as List)) {
          if (e is Map) rows.add(Map<String, dynamic>.from(e.cast<String, dynamic>()));
        }
      }

      setState(() => _rows = rows);
    } catch (e, st) {
      debugPrint('fetchRows error: $e\n$st');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to load items: $e')));
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _approveItem(Map<String, dynamic> row) async {
    final id = row['id'];
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Approve question'),
        content: const Text('Are you sure you want to approve this question?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Approve')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _loading = true);
    try {
      await widget.supabase.from('questions').update({'approved': true}).eq('id', id).select();
      await _fetchRows();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Approved')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to approve: $e')));
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _deleteStorageObjectIfPossible(String? publicUrl) async {
    if (publicUrl == null || publicUrl.isEmpty) return;
    try {
      final uri = Uri.tryParse(publicUrl);
      if (uri == null) return;

      final segments = uri.pathSegments;
      final idxObject = segments.indexOf('object');
      if (idxObject >= 0 && idxObject + 2 < segments.length && segments[idxObject + 1] == 'public') {
        final bucket = segments[idxObject + 2];
        final pathSegments = segments.sublist(idxObject + 3);
        if (pathSegments.isEmpty) return;
        final path = pathSegments.join('/');
        final storage = widget.supabase.storage.from(bucket);
        await storage.remove([path]);
      }
    } catch (e) {
      debugPrint('deleteStorageObjectIfPossible error: $e');
    }
  }

  Future<void> _deleteItem(Map<String, dynamic> row) async {
    final id = row['id'];
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete question'),
        content: const Text('Delete this question permanently? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _loading = true);
    try {
      await _deleteStorageObjectIfPossible(row['question_url'] as String?);
      await _deleteStorageObjectIfPossible(row['answer_url'] as String?);
      await widget.supabase.from('questions').delete().eq('id', id);
      await _fetchRows();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Deleted')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
    } finally {
      setState(() => _loading = false);
    }
  }

  /// ✅ Cross-platform safe file opening
  Future<void> _openPublicUrl(String? url) async {
  if (url == null || url.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No public URL available')),
    );
    return;
  }

  try {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open link')),
      );
    }
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Invalid URL: $e')),
    );
  }
  }


  Widget _buildFilters() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search title or code',
                ),
                onChanged: (v) => _search = v,
                onSubmitted: (_) => _fetchRows(),
              ),
            ),
            const SizedBox(width: 12),
            DropdownButton<String>(
              value: _filterYear,
              hint: const Text('Year'),
              items: <String?>[null, '100 Level', '200 Level', '300 Level', '400 Level', '500 Level']
                  .map((y) => DropdownMenuItem<String>(
                        value: y ?? '',
                        child: Text(y ?? 'All years'),
                      ))
                  .toList(),
              onChanged: (v) => setState(() {
                _filterYear = (v != null && v.isEmpty) ? null : v;
                _fetchRows();
              }),
            ),
            const SizedBox(width: 8),
            DropdownButton<String>(
              value: _filterSession,
              hint: const Text('Session'),
              items: <String?>[
                null,
                '2022/2023 Session',
                '2023/2024 Session',
                '2024/2025 Session',
                '2025/2026 Session'
              ]
                  .map((s) => DropdownMenuItem<String>(
                        value: s ?? '',
                        child: Text(s ?? 'All sessions'),
                      ))
                  .toList(),
              onChanged: (v) => setState(() {
                _filterSession = (v != null && v.isEmpty) ? null : v;
                _fetchRows();
              }),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _fetchRows,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildRowCard(Map<String, dynamic> r) {
    final title = (r['title'] ?? '').toString();
    final code = (r['course_code'] ?? '').toString();
    final year = (r['year'] ?? '').toString();
    final session = (r['session'] ?? '').toString();
    final uploader = (r['uploaded_by'] ?? r['upload_role'] ?? '').toString();
    final qUrl = (r['question_url'] ?? '').toString();
    final aUrl = (r['answer_url'] ?? '').toString();

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        title: Text(title.isNotEmpty ? title : '(No title)'),
        subtitle: Text('$code • $year • $session\nUploaded by: $uploader',
            maxLines: 2, overflow: TextOverflow.ellipsis),
        isThreeLine: true,
        trailing: Wrap(
          spacing: 8,
          children: [
            IconButton(
              tooltip: 'Preview question',
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: qUrl.isNotEmpty ? () => _openPublicUrl(qUrl) : null,
            ),
            IconButton(
              tooltip: 'Preview answer',
              icon: const Icon(Icons.note),
              onPressed: aUrl.isNotEmpty ? () => _openPublicUrl(aUrl) : null,
            ),
            if (_tab == 'pending')
              IconButton(
                tooltip: 'Approve',
                icon: const Icon(Icons.check_circle, color: Colors.green),
                onPressed: () => _approveItem(r),
              ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: () => _deleteItem(r),
            ),
          ],
        ),
        onTap: () {
          if (qUrl.isNotEmpty) _openPublicUrl(qUrl);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin — Questions'),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _tab = 'pending';
                _fetchRows();
              });
            },
            child: Text('Pending',
                style: TextStyle(color: _tab == 'pending' ? Colors.white : Colors.white70)),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _tab = 'approved';
                _fetchRows();
              });
            },
            child: Text('Approved',
                style: TextStyle(color: _tab == 'approved' ? Colors.white : Colors.white70)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            _buildFilters(),
            if (_loading) const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _fetchRows,
                child: _rows.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: const [
                          SizedBox(height: 60),
                          Center(child: Text('No items found')),
                        ],
                      )
                    : ListView.builder(
                        itemCount: _rows.length,
                        itemBuilder: (_, i) => _buildRowCard(_rows[i]),
                      ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton:
          FloatingActionButton(onPressed: _fetchRows, child: const Icon(Icons.refresh)),
    );
  }
}

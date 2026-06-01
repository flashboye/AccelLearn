// lib/screens/qna_admin.dart
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:http/http.dart' as http;

const String SUPABASE_BUCKET = 'questions';
const _appBarColor = Colors.blueAccent;

class QnaAdminScreen extends StatefulWidget {
  final SupabaseClient supabase;
  final bool isAdmin; // ✅ Added this to separate Staff vs Admin views

  const QnaAdminScreen({
    super.key, 
    required this.supabase,
    this.isAdmin = false, // Defaults to false (Staff view) for safety!
  });

  @override
  State<QnaAdminScreen> createState() => _QnaAdminScreenState();
}

class _QnaAdminScreenState extends State<QnaAdminScreen> {
  
  // ✅ SMART QUERY: Fetches data based on who is looking at the screen
  Stream<List<Map<String, dynamic>>> _pendingStream() {
    final userId = widget.supabase.auth.currentUser?.id;
    var query = widget.supabase.from('questions').stream(primaryKey: ['id']);

    if (widget.isAdmin) {
      // 👑 ADMIN VIEW: Show ALL unapproved questions from everyone
      return query.eq('approved', false);
    } else {
      // 👨‍🏫 STAFF VIEW: Show ONLY their own uploads (both approved and pending)
      return query.eq('uploaded_by', userId ?? '');
    }
  }

  Future<void> _updateApproval(String id, bool approved, {String status = 'Approved'}) async {
    try {
      await widget.supabase.from('questions').update({
        'approved': approved,
        'status': approved ? status : 'Rejected',
      }).eq('id', id);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(approved ? 'Approved' : 'Rejected')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: $e')));
    }
  }

  Future<Uint8List?> _fetchBytes(String url) async {
    try {
      if (url.isEmpty) return null;
      final r = await http.get(Uri.parse(url));
      if (r.statusCode == 200) {
        return r.bodyBytes;
      }
    } catch (e) {
      // ignore
    }
    return null;
  }

  Future<void> _openPdf(BuildContext context, String url, String title) async {
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No file available')));
      return;
    }
    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));
    final bytes = await _fetchBytes(url);
    Navigator.pop(context);
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to load file')));
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _PdfViewerScreen(bytes: bytes, title: title)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // ✅ Dynamic title based on role
        title: Text(widget.isAdmin ? 'Pending Approvals' : 'My Uploads'),
        backgroundColor: _appBarColor,
        centerTitle: true,
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: _pendingStream(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snapshot.data!;
          if (rows.isEmpty) {
            return Center(child: Text(widget.isAdmin ? 'No pending approvals' : 'You haven\'t uploaded anything yet.'));
          }

          // sort newest first by timestamp (if present)
          rows.sort((a, b) {
            final at = (a['timestamp'] ?? '').toString();
            final bt = (b['timestamp'] ?? '').toString();
            return bt.compareTo(at);
          });

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (context, idx) {
              final r = rows[idx];
              final id = (r['id'] ?? '').toString();
              final title = r['title'] ?? '';
              final code = r['course_code'] ?? '';
              final year = r['year'] ?? '';
              final session = r['session'] ?? '';
              final qUrl = r['question_url'] ?? '';
              final aUrl = r['answer_url'] ?? '';
              
              // ✅ Check status
              final isApproved = r['approved'] == true;
              final statusStr = (r['status'] ?? (isApproved ? 'Approved' : 'Pending')).toString();

              return Card(
                elevation: 4,
                margin: const EdgeInsets.symmetric(vertical: 8),
                child: ExpansionTile(
                  title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('$code • $year • $session'),
                  children: [
                    ListTile(
                      leading: const Icon(Icons.picture_as_pdf, color: Colors.red),
                      title: const Text('Question File'),
                      onTap: () => _openPdf(context, qUrl, 'Question'),
                    ),
                    if ((aUrl).toString().isNotEmpty)
                      ListTile(
                        leading: const Icon(Icons.note, color: Colors.green),
                        title: const Text('Answer File'),
                        onTap: () => _openPdf(context, aUrl, 'Answer'),
                      ),
                    
                    // ✅ DYNAMIC UI: Show buttons for Admin, show Status Badge for Staff
                    if (widget.isAdmin)
                      ButtonBar(
                        children: [
                          TextButton.icon(
                            icon: const Icon(Icons.check_circle, color: Colors.green),
                            label: const Text('Approve'),
                            onPressed: () => _updateApproval(id, true, status: 'Approved'),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.cancel, color: Colors.red),
                            label: const Text('Reject'),
                            onPressed: () => _updateApproval(id, false, status: 'Rejected'),
                          ),
                        ],
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                        child: Row(
                          children: [
                            const Text('Status: ', style: TextStyle(fontWeight: FontWeight.bold)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: isApproved ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: isApproved ? Colors.green : Colors.orange),
                              ),
                              child: Text(
                                statusStr,
                                style: TextStyle(
                                  color: isApproved ? Colors.green.shade700 : Colors.orange.shade700,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            )
                          ],
                        ),
                      )
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// Local PDF viewer used by admin screen
class _PdfViewerScreen extends StatelessWidget {
  final Uint8List bytes;
  final String title;

  const _PdfViewerScreen({required this.bytes, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SfPdfViewer.memory(bytes),
    );
  }
}
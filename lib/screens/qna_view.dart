// lib/screens/qna_view.dart
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:http/http.dart' as http;

import 'question_viewer_screen.dart';
import 'quiz_setup_screen.dart';
import 'premium_screen.dart'; // ✅ ADDED: Needed to route free users to upgrade
import '../theme/app_colors.dart'; 
import '../utils/error_handler.dart'; 

// ✅ ADDED: Import the Ad Helper
import '../ad_helper.dart';

class QnaViewScreen extends StatefulWidget {
  final bool isPremium;
  final SupabaseClient supabase;
  final String? university;
  final String? department;

  final Future<void> Function({
    required double scorePercent,
    required double earnedPoints,
    required String courseCode,
  })? onQuizCompleted;

  const QnaViewScreen({
    super.key,
    required this.isPremium,
    required this.supabase,
    this.university,
    this.department,
    this.onQuizCompleted, 
  });

  @override
  State<QnaViewScreen> createState() => _QnaViewScreenState();
}

class _QnaViewScreenState extends State<QnaViewScreen> {
  String? _selectedSession;
  String? _selectedSemester;
  bool _loading = false;

  List<Map<String, dynamic>> _rows = [];
  Set<String> _favorites = {};
  Set<String> _hasStructured = {};
  Set<String> _offlineKeys = {}; 

  static const _favBox = 'qna_favorites';
  static const _cacheBox = 'qna_cache';
  static const _offlineBox = 'offline_questions'; 

  final List<String> sessions = [
    '2022/2023', '2023/2024', '2024/2025', '2025/2026'
  ];

  final List<String> semesters = ['First Semester', 'Second Semester'];

  @override
  void initState() {
    super.initState();
    _loadFavoritesAndOffline();
    
    // ✅ ADDED: Preload the ad quietly when they open this screen (if they are free)
    if (!widget.isPremium) {
      AdHelper.loadInterstitialAd();
    }
  }

  Future<void> _loadFavoritesAndOffline() async {
    final fBox = await Hive.openBox(_favBox);
    final oBox = await Hive.openBox(_offlineBox);
    setState(() {
      _favorites = fBox.keys.map((e) => e.toString()).toSet();
      _offlineKeys = oBox.keys.map((e) => e.toString()).toSet();
    });
  }

  Future<void> _toggleFavorite(Map<String, dynamic> row) async {
    final box = await Hive.openBox(_favBox);
    final id = row['id'].toString();

    if (_favorites.contains(id)) {
      await box.delete(id);
      _favorites.remove(id);
      _showSnack("Removed from favorites");
    } else {
      await box.put(id, row);
      _favorites.add(id);
      _showSnack("Saved to favorites");
    }
    setState(() {});
  }

  // ✅ ADDED: The Premium Lock for Offline Downloads
  void _handleOfflineSaveAttempt(String setId) {
    if (widget.isPremium) {
      _downloadForOffline(setId); // Only let Premium users proceed
    } else {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.of(context).cardBg,
          title: const Row(
            children: [
              Icon(Icons.wifi_off, color: Colors.orange),
              SizedBox(width: 8),
              Text('Offline Mode Locked'),
            ],
          ),
          content: const Text(
            'Save data by reading offline! Upgrading to Premium allows you to download all past questions directly to your phone.\n\nWould you like to upgrade now?',
            style: TextStyle(height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
              onPressed: () {
                Navigator.pop(ctx); // Close dialog
                // Navigate to premium screen
                Navigator.push(context, MaterialPageRoute(builder: (_) => const PremiumScreen()));
              },
              child: const Text('Upgrade to Premium', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _downloadForOffline(String setId) async {
    _showSnack("Downloading questions... Please wait.");
    try {
      final resp = await widget.supabase
          .from('question_items')
          .select()
          .eq('question_set_id', setId)
          .order('question_number', ascending: true);
      
      final items = (resp as List).cast<Map<String, dynamic>>();
      
      final box = await Hive.openBox(_offlineBox);
      await box.put(setId, items); 
      
      setState(() => _offlineKeys.add(setId));
      _showSnack("✅ Saved! You can now study this offline.");
    } catch (e) {
      debugPrint("Offline download error: $e");
      _showSnack(ErrorHandler.clean(e));
    }
  }

  Future<void> _removeOffline(String setId) async {
    final box = await Hive.openBox(_offlineBox);
    await box.delete(setId);
    setState(() => _offlineKeys.remove(setId));
    _showSnack("Removed from offline storage.");
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _fetchCourses() async {
    if (_selectedSession == null || _selectedSemester == null) {
      _showSnack("Select session and semester");
      return;
    }
    setState(() => _loading = true);

    try {
      dynamic query = widget.supabase.from('questions').select().eq('approved', true);
      query = query.eq('session', _selectedSession!);
      query = query.eq('semester', _selectedSemester!);

      if (widget.university != null && widget.university!.trim().isNotEmpty) {
        query = query.eq('university', widget.university!);
      }
      if (widget.department != null && widget.department!.trim().isNotEmpty) {
        query = query.eq('department', widget.department!);
      }

      query = query.order('course_code', ascending: true);
      
      final resp = await query.timeout(const Duration(seconds: 5));
      
      final rows = (resp as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

      final box = await Hive.openBox(_cacheBox);
      final freshIds = rows.map((r) => r['id'].toString()).toSet();
      
      for (final r in rows) { await box.put(r['id'].toString(), r); }

      setState(() { _rows = rows; _loading = false; });
      _checkStructuredAvailability(freshIds.toList());
      
    } catch (e) {
      setState(() => _loading = false);
      
      _showSnack("${ErrorHandler.clean(e)} Showing saved courses.");
      
      final box = await Hive.openBox(_cacheBox);
      final cached = <Map<String, dynamic>>[];
      
      for (final key in box.keys) {
        final val = box.get(key);
        if (val is Map) {
          final r = Map<String, dynamic>.from(val);
          
          bool match = true;
          if (r['session'] != _selectedSession) match = false;
          if (r['semester'] != _selectedSemester) match = false;
          if (widget.university != null && widget.university!.trim().isNotEmpty && r['university'] != widget.university) match = false;
          if (widget.department != null && widget.department!.trim().isNotEmpty && r['department'] != widget.department) match = false;
          
          if (match) cached.add(r);
        }
      }
      
      setState(() => _rows = cached);
      if (cached.isNotEmpty) {
        _checkStructuredAvailability(cached.map((r) => r['id'].toString()).toList());
      }
    }
  }

  Future<void> _checkStructuredAvailability(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      final resp = await widget.supabase
          .from('question_items')
          .select('question_set_id')
          .inFilter('question_set_id', ids)
          .timeout(const Duration(seconds: 5)); 

      final structured = (resp as List)
          .whereType<Map>()
          .map((e) => e['question_set_id'].toString())
          .toSet();

      setState(() => _hasStructured = structured);
    } catch (e) {
      debugPrint("Structured check error (likely offline): $e");
    }
  }

  void _openPaper(Map<String, dynamic> r) {
    final id = r['id'].toString();
    final isStructured = _hasStructured.contains(id) || _offlineKeys.contains(id); 
    final isFav = _favorites.contains(id);
    final isOffline = _offlineKeys.contains(id);
    
    final hasQuestionPdf = (r['question_url'] ?? '').toString().trim().isNotEmpty;
    final hasAnswerPdf = (r['answer_url'] ?? '').toString().trim().isNotEmpty;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40, height: 4, margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r['title'] ?? 'Untitled',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.of(context).textPrimary)),
                          Text('${r['course_code'] ?? ''} · ${r['session'] ?? ''}',
                              style: TextStyle(fontSize: 13, color: AppColors.of(context).textSecondary)),
                        ],
                      ),
                    ),
                    if (isStructured)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.teal.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.teal.withOpacity(0.4)),
                        ),
                        child: const Text('📋 Structured',
                            style: TextStyle(fontSize: 10, color: Colors.teal, fontWeight: FontWeight.bold)),
                      ),
                  ],
                ),
              ),
              const Divider(),
              if (isStructured)
                _BottomSheetOption(
                  icon: Icons.menu_book_outlined, color: const Color(0xFF0D47A1),
                  title: 'Read Questions', subtitle: 'Browse structured questions',
                  onTap: () {
                    Navigator.pop(ctx);
                    
                    // ✅ UPDATED: Hit Free Users with an Ad before loading the Structured Questions!
                    void openStructured() {
                      Navigator.push(context, MaterialPageRoute(
                        builder: (_) => QuestionViewerScreen(
                          questionSetId: id, courseTitle: r['title'] ?? '',
                          courseCode: r['course_code'] ?? '', isPremium: widget.isPremium,
                          supabase: widget.supabase, questionUrl: r['question_url'] ?? '',
                          answerUrl: r['answer_url'] ?? '',
                        ),
                      ));
                    }

                    if (!widget.isPremium) {
                      AdHelper.showInterstitialAd(
                        onAdClosed: () {
                          AdHelper.loadInterstitialAd(); // Preload next
                          openStructured();
                        },
                      );
                    } else {
                      openStructured(); // Premium passes right through
                    }
                  },
                ),
              if (isStructured && widget.isPremium)
                _BottomSheetOption(
                  icon: Icons.quiz_outlined, color: Colors.green,
                  title: 'Start Quiz', subtitle: 'Test yourself on this paper',
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(context, MaterialPageRoute(
                      builder: (_) => QuizSetupScreen(
                        questionSetId: id, courseTitle: r['title'] ?? '',
                        courseCode: r['course_code'] ?? '', supabase: widget.supabase,
                        onQuizCompleted: widget.onQuizCompleted,
                      ),
                    ));
                  },
                ),
                
              if (isStructured)
                // ✅ UPDATED: This now triggers the Premium Lock check
                _BottomSheetOption(
                  icon: isOffline ? Icons.cloud_done : Icons.cloud_download_outlined, 
                  color: isOffline ? Colors.indigo : Colors.blueGrey,
                  title: isOffline ? 'Saved for Offline' : 'Download for Offline', 
                  subtitle: isOffline ? 'Tap to remove from device' : 'Save structured questions to device',
                  onTap: () { 
                    Navigator.pop(ctx); 
                    isOffline ? _removeOffline(id) : _handleOfflineSaveAttempt(id); 
                  },
                ),

              if (hasQuestionPdf)
                _BottomSheetOption(
                  icon: Icons.picture_as_pdf_outlined, color: Colors.red,
                  title: 'View PDF', subtitle: 'Open original question paper',
                  onTap: () { Navigator.pop(ctx); _openPdf(id, r['question_url'] ?? '', false); },
                ),
                
              if (widget.isPremium && hasAnswerPdf)
                _BottomSheetOption(
                  icon: Icons.description_outlined, color: Colors.teal,
                  title: 'View Answer PDF', subtitle: 'Open model answer sheet',
                  onTap: () { Navigator.pop(ctx); _openPdf(id, r['answer_url'] ?? '', true); },
                ),
                
              _BottomSheetOption(
                icon: isFav ? Icons.favorite : Icons.favorite_border, color: Colors.pink,
                title: isFav ? 'Remove from Favorites' : 'Save to Favorites',
                subtitle: isFav ? 'Remove this paper from saved' : 'Save for quick access later',
                onTap: () { Navigator.pop(ctx); _toggleFavorite(r); },
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  // ✅ UPDATED: Intercepts Free Users opening Raw PDFs with an Ad
  Future<void> _openPdf(String id, String url, bool isAnswer) async {
    if (url.trim().isEmpty) { _showSnack("No file available"); return; }
    
    // The core function to open the PDF
    Future<void> showPdfViewer() async {
      final box = await Hive.openBox(_cacheBox);
      final key = isAnswer ? '$id-answer' : '$id-question';
      Uint8List? bytes;

      try {
        if (widget.isPremium && box.containsKey(key)) { 
          // Only Premium gets offline PDF caching
          final cached = box.get(key);
          if (cached is List<int>) bytes = Uint8List.fromList(cached); 
        } else {
          _showSnack("Loading PDF...");
          final res = await http.get(Uri.parse(url));
          if (res.statusCode == 200) {
            bytes = res.bodyBytes;
            if (widget.isPremium) await box.put(key, bytes.toList());
          } else { _showSnack("Failed to load PDF"); return; }
        }
        
        if (bytes == null) return;
        final pdfBytes = bytes;

        Navigator.push(context, MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(isAnswer ? 'Answer' : 'Question')),
            body: SfPdfViewer.memory(pdfBytes),
          ),
        ));
      } catch (e) { 
        _showSnack(ErrorHandler.clean(e)); 
      }
    }

    // ✅ Hit Free Users with an Ad before loading the PDF!
    if (!widget.isPremium) {
      AdHelper.showInterstitialAd(
        onAdClosed: () {
          AdHelper.loadInterstitialAd(); // Preload the next one
          showPdfViewer();
        },
      );
    } else {
      showPdfViewer(); // Premium passes right through
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Past Questions")),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(16),
            elevation: 3,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  DropdownButtonFormField<String>(
                    value: _selectedSession,
                    decoration: const InputDecoration(labelText: "Session", border: OutlineInputBorder()),
                    items: sessions.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                    onChanged: (v) => setState(() => _selectedSession = v),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _selectedSemester,
                    decoration: const InputDecoration(labelText: "Semester", border: OutlineInputBorder()),
                    items: semesters.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                    onChanged: (v) => setState(() => _selectedSemester = v),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.search),
                      label: const Text("Fetch Results"),
                      onPressed: _fetchCourses,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _rows.isEmpty
                    ? const Center(child: Text("No courses found"))
                    : ListView.builder(
                        itemCount: _rows.length,
                        itemBuilder: (context, i) {
                          final r = _rows[i];
                          final id = r['id'].toString();
                          final isFav = _favorites.contains(id);
                          final isStructured = _hasStructured.contains(id) || _offlineKeys.contains(id);

                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _openPaper(r),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                child: Row(
                                  children: [
                                    IconButton(
                                      icon: Icon(isFav ? Icons.favorite : Icons.favorite_border,
                                          color: isFav ? Colors.red : null),
                                      onPressed: () => _toggleFavorite(r),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(r['title'] ?? 'No Title',
                                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.of(context).textPrimary)),
                                          const SizedBox(height: 2),
                                          Text(r['course_code'] ?? 'No Code',
                                            style: TextStyle(fontSize: 12, color: AppColors.of(context).textSecondary)),
                                          const SizedBox(height: 4),
                                          if (isStructured)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: Colors.teal.withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: Colors.teal.withOpacity(0.4)),
                                              ),
                                              child: const Text('📋 Structured',
                                                  style: TextStyle(fontSize: 10, color: Colors.teal, fontWeight: FontWeight.bold)),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (_offlineKeys.contains(id))
                                      const Padding(
                                        padding: EdgeInsets.only(right: 12),
                                        child: Icon(Icons.cloud_done, color: Colors.indigo, size: 20),
                                      ),
                                    const Icon(Icons.chevron_right, color: Colors.grey, size: 22),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _BottomSheetOption extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _BottomSheetOption({
    required this.icon, required this.color, required this.title,
    required this.subtitle, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 40, height: 40, alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
      trailing: const Icon(Icons.chevron_right, color: Colors.grey, size: 18),
      onTap: onTap,
    );
  }
}
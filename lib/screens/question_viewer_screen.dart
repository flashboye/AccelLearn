// lib/screens/question_viewer_screen.dart
import 'dart:async'; // ✅ ADDED: Required for the 10-minute ad timer
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:http/http.dart' as http;
import 'package:hive/hive.dart';
import 'package:screen_protector/screen_protector.dart'; 
import '../theme/app_colors.dart';
import 'premium_screen.dart';

// ✅ ADDED: Import the Ad Helper
import '../ad_helper.dart';

class QuestionViewerScreen extends StatefulWidget {
  final String questionSetId;
  final String courseTitle;
  final String courseCode;
  final bool isPremium;
  final SupabaseClient supabase;
  final String questionUrl;
  final String answerUrl;

  const QuestionViewerScreen({
    super.key,
    required this.questionSetId,
    required this.courseTitle,
    required this.courseCode,
    required this.isPremium,
    required this.supabase,
    required this.questionUrl,
    required this.answerUrl,
  });

  @override
  State<QuestionViewerScreen> createState() => _QuestionViewerScreenState();
}

class _QuestionViewerScreenState extends State<QuestionViewerScreen>
    with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> _items = [];
  Map<String, dynamic> _header = {};
  bool _loading = true;
  late TabController _tabController;
  bool _answersVisible = false;
  late bool _isPremium;
  
  // ✅ ADDED: The Ad Loop Timer
  Timer? _adLoopTimer;
  
  static const _cacheBox = 'qna_cache';
  static const _offlineBox = 'offline_questions'; // ✅ Reference offline box

  @override
  void initState() {
    super.initState();
    ScreenProtector.preventScreenshotOn(); 
    _isPremium = widget.isPremium;
    _tabController = TabController(length: 2, vsync: this);
    
    // ✅ ADDED: Start the Ad Logic for Free Users
    if (!_isPremium) {
      _startAdMonetization();
    }
    
    _loadItems();
  }

  @override
  void dispose() { 
    ScreenProtector.preventScreenshotOff(); 
    _tabController.dispose(); 
    _adLoopTimer?.cancel(); // ✅ ADDED: Kill the timer when they leave the screen
    super.dispose(); 
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // ✅ ADDED: AD MONETIZATION LOGIC (10-Minute Loop)
  // ─────────────────────────────────────────────────────────────────────────────
  void _startAdMonetization() {
    // 1. Preload the first ad silently
    AdHelper.loadInterstitialAd();

    // 2. Start the 10-minute timer (600 seconds)
    _adLoopTimer = Timer.periodic(const Duration(minutes: 10), (timer) {
      if (!mounted || _isPremium) {
        timer.cancel(); // Stop bugging them if they upgraded or left!
        return;
      }
      
      // Every 10 minutes, pop the ad!
      AdHelper.showInterstitialAd(
        onAdClosed: () {
          // As soon as they close it, start preloading the next one for 10 mins from now
          AdHelper.loadInterstitialAd();
        },
      );
    });
  }

  // ✅ UPDATED: Offline-First Fetching Logic (Now locked for free users!)
  Future<void> _loadItems() async {
    setState(() => _loading = true);
    try {
      final box = await Hive.openBox(_offlineBox);
      List<Map<String, dynamic>> items = [];

      // ✅ ADDED: Security check. Free users cannot load from the offline cache anymore.
      if (_isPremium && box.containsKey(widget.questionSetId)) {
        // ⚡ Fast path: Load instantly from device storage (Premium Only)
        final cached = box.get(widget.questionSetId) as List;
        items = cached.map((e) => Map<String, dynamic>.from(e)).toList();
        debugPrint("Loaded structured questions from local offline cache!");
      } else {
        // 🌐 Slow path: Fetch from Supabase (Forces free users to use data)
        final resp = await widget.supabase
            .from('question_items')
            .select()
            .eq('question_set_id', widget.questionSetId)
            .order('question_number', ascending: true);
        items = (resp as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }

      if (items.isNotEmpty) {
        final opts = items.first['options'];
        if (opts is Map && opts.containsKey('header')) {
          _header = Map<String, dynamic>.from(opts['header'] as Map);
        }
      }
      
      setState(() { _items = items; _loading = false; });
    } catch (e) {
      setState(() => _loading = false);
      _showSnack("Failed to load questions. Check your internet connection.");
    }
  }

  void _showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Map<int, List<Map<String, dynamic>>> get _grouped {
    final Map<int, List<Map<String, dynamic>>> map = {};
    for (final item in _items) {
      final qNum = (item['question_number'] as num).toInt();
      map.putIfAbsent(qNum, () => []).add(item);
    }
    return map;
  }

  // ✅ UPDATED: The PDF Viewer logic. Intercepts free users!
  Future<void> _openPdf(String url, String title) async {
    if (url.trim().isEmpty) { _showSnack("No PDF available"); return; }
    
    // The function that actually opens the PDF
    Future<void> showPdfViewer() async {
      final box = await Hive.openBox(_cacheBox);
      final key = '${widget.questionSetId}-$title';
      Uint8List? bytes;
      
      try {
        // ✅ ADDED: Free users cannot use the cached PDF bytes, they must download it fresh
        if (_isPremium && box.containsKey(key)) { 
          final cached = box.get(key);
          if (cached is List<int>) bytes = Uint8List.fromList(cached); 
        } else {
          _showSnack("Loading PDF..."); // Tell free users it's downloading
          final res = await http.get(Uri.parse(url));
          if (res.statusCode == 200) {
            bytes = res.bodyBytes;
            // Only Premium users get to save it for next time!
            if (_isPremium) await box.put(key, bytes.toList());
          } else { _showSnack("Failed to load PDF"); return; }
        }
        
        if (bytes == null) return;
        final pdfBytes = bytes;
        Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
          appBar: AppBar(title: Text(title)),
          body: SfPdfViewer.memory(pdfBytes),
        )));
      } catch (e) { _showSnack("Error opening PDF"); }
    }

    // ✅ ADDED: Intercept Free Users with the Interstitial Ad!
    if (!_isPremium) {
      AdHelper.showInterstitialAd(
        onAdClosed: () {
          // As soon as the ad is closed, start loading another one for the 10 min loop
          AdHelper.loadInterstitialAd();
          showPdfViewer(); // Open the PDF now!
        },
      );
    } else {
      showPdfViewer(); // Premium users get it instantly
    }
  }

  // ✅ ADDED: The "Save Offline" Lock Dialog
  void _handleOfflineSaveAttempt() {
    if (_isPremium) {
      _showSnack("Premium Active: This document is automatically cached for offline use!");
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
            'Save data by reading offline! Upgrading to Premium allows you to download all past questions and marking guides directly to your phone.\n\nWould you like to upgrade now?',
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
                Navigator.pop(ctx);
                _openPremiumScreen();
              },
              child: const Text('Upgrade to Premium', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }
  }

  void _openPremiumScreen() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => PremiumScreen(
      onPremiumActivated: () => setState(() { 
        _isPremium = true; 
        _answersVisible = true; 
        _adLoopTimer?.cancel(); // ✅ Stop the ad loop if they upgrade!
      }),
    )));
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: c.pageBg,
      appBar: AppBar(
        backgroundColor: isDark ? c.surface : cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.courseCode, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text(widget.courseTitle,
                style: const TextStyle(fontSize: 11, color: Colors.white70),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
        actions: [
          // ✅ ADDED: The Save Offline Icon (Which triggers the lock)
          IconButton(
            icon: Icon(
              _isPremium ? Icons.offline_pin : Icons.download_for_offline_outlined, 
              color: _isPremium ? Colors.greenAccent : Colors.white70
            ),
            tooltip: 'Save for Offline',
            onPressed: _handleOfflineSaveAttempt,
          ),
          
          if (_isPremium)
            IconButton(
              icon: Icon(_answersVisible ? Icons.visibility_off : Icons.visibility, color: Colors.white),
              tooltip: _answersVisible ? 'Hide Answers' : 'Show Answers',
              onPressed: () => setState(() => _answersVisible = !_answersVisible),
            ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf, color: Colors.white70),
            tooltip: 'View original PDF',
            onPressed: () => _openPdf(widget.questionUrl, 'Question Paper'),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [Tab(text: 'Questions'), Tab(text: 'Answer Sheet')],
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: cs.primary))
          : TabBarView(
              controller: _tabController,
              children: [_buildQuestionsTab(), _buildAnswersTab()],
            ),
    );
  }

  Widget _buildQuestionsTab() {
    if (_items.isEmpty) {
      return Center(child: Text("No structured questions available.",
          style: TextStyle(color: AppColors.of(context).textSecondary)));
    }
    final grouped = _grouped;
    final qNumbers = grouped.keys.toList()..sort();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        if (_header.isNotEmpty) _buildPaperHeader(),
        const SizedBox(height: 12),
        ...qNumbers.map((qNum) => _QuestionGroupWidget(
          questionNumber: qNum,
          subQuestions: grouped[qNum]!,
          isPremium: _isPremium,
          showAnswers: _answersVisible,
        )),
        const SizedBox(height: 60),
      ],
    );
  }

  Widget _buildAnswersTab() {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    if (!_isPremium) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(isDark ? 0.15 : 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lock, size: 56, color: Colors.orange),
              ),
              const SizedBox(height: 20),
              Text('Premium Feature',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: c.textPrimary)),
              const SizedBox(height: 10),
              Text(
                'Upgrade to Premium to access model answers, explanations and marking guides.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: c.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 8),
              Text('₦1,499.99/month — cancel anytime',
                  style: TextStyle(fontSize: 13, color: c.textHint, fontStyle: FontStyle.italic)),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _openPremiumScreen,
                  icon: const Icon(Icons.workspace_premium, color: Colors.white),
                  label: const Text('Upgrade to Premium',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _tabController.animateTo(0),
                icon: Icon(Icons.visibility_outlined, size: 16, color: c.textSecondary),
                label: Text('See the questions first', style: TextStyle(color: c.textSecondary)),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: c.divider),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      return Center(child: Text("No answers available yet.", style: TextStyle(color: c.textSecondary)));
    }

    final grouped = _grouped;
    final qNumbers = grouped.keys.toList()..sort();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.teal.withOpacity(isDark ? 0.15 : 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.teal.withOpacity(0.4)),
          ),
          child: Row(children: [
            const Icon(Icons.check_circle_outline, color: Colors.teal, size: 20),
            const SizedBox(width: 8),
            Text('Model Answers — ${widget.courseCode}',
                style: const TextStyle(color: Colors.teal, fontWeight: FontWeight.bold, fontSize: 14)),
          ]),
        ),
        ...qNumbers.map((qNum) => _AnswerGroupWidget(
          questionNumber: qNum, subQuestions: grouped[qNum]!)),
        if (widget.answerUrl.isNotEmpty) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _openPdf(widget.answerUrl, 'Answer Sheet'),
            icon: const Icon(Icons.picture_as_pdf, color: Colors.teal),
            label: const Text('View Answer PDF', style: TextStyle(color: Colors.teal)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.teal),
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
        const SizedBox(height: 60),
      ],
    );
  }

  Widget _buildPaperHeader() {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final uni = _header['university'] ?? '';
    final faculty = _header['faculty'] ?? '';
    final dept = _header['department'] ?? '';
    final instructions = _header['instructions'] ?? '';
    final time = _header['time_allowed'] ?? '';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.primary.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (uni.isNotEmpty)
            Text(uni.toUpperCase(), textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: cs.primary)),
          if (faculty.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(faculty, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.textSecondary)),
          ],
          if (dept.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(dept, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.textSecondary)),
          ],
          const SizedBox(height: 10),
          Divider(color: c.divider),
          const SizedBox(height: 6),
          Text(widget.courseCode, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: cs.primary)),
          Text(widget.courseTitle, textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: c.textPrimary)),
          if (time.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.timer_outlined, size: 14, color: c.textSecondary),
                const SizedBox(width: 4),
                Text('Time: $time', style: TextStyle(fontSize: 12, color: c.textSecondary)),
              ],
            ),
          ],
          if (instructions.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.withOpacity(0.4)),
              ),
              child: Text('INSTRUCTION: $instructions',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: c.textPrimary, fontStyle: FontStyle.italic)),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// QUESTION GROUP WIDGET
// ─────────────────────────────────────────────

class _QuestionGroupWidget extends StatelessWidget {
  final int questionNumber;
  final List<Map<String, dynamic>> subQuestions;
  final bool isPremium;
  final bool showAnswers;

  const _QuestionGroupWidget({
    required this.questionNumber, required this.subQuestions,
    required this.isPremium, required this.showAnswers,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: cs.primary.withOpacity(0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(6)),
                child: Text('Q$questionNumber',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
              ),
              const SizedBox(width: 10),
              Text('${subQuestions.length} part(s)', style: TextStyle(fontSize: 12, color: c.textSecondary)),
              const Spacer(),
              Text(
                '${subQuestions.fold<double>(0, (s, q) => s + ((q['marks'] as num?)?.toDouble() ?? 0))} mks',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: cs.primary),
              ),
            ]),
          ),
          ...subQuestions.map((sq) {
            final opts = sq['options'];
            final subLabel = opts is Map ? (opts['sub_label'] ?? '').toString() : '';
            final type = sq['question_type'] ?? 'theory';
            final marks = (sq['marks'] as num?)?.toDouble() ?? 1.0;
            final marksLabel = marks == marks.truncateToDouble()
                ? '${marks.toInt()} mks' : '$marks mks';
            return _SubQuestionWidget(
              label: subLabel, questionNumber: questionNumber,
              type: type, questionText: sq['question_text'] ?? '',
              marksLabel: marksLabel,
              options: opts is Map ? opts['choices'] as List? : null,
              correctAnswer: sq['correct_answer'],
              explanation: sq['explanation'],
              isPremium: isPremium, showAnswer: showAnswers,
            );
          }),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// SUB-QUESTION WIDGET
// ─────────────────────────────────────────────

class _SubQuestionWidget extends StatelessWidget {
  final String label;
  final int questionNumber;
  final String type;
  final String questionText;
  final String marksLabel;
  final List? options;
  final String? correctAnswer;
  final String? explanation;
  final bool isPremium;
  final bool showAnswer;

  const _SubQuestionWidget({
    required this.label, required this.questionNumber, required this.type,
    required this.questionText, required this.marksLabel,
    this.options, this.correctAnswer, this.explanation,
    required this.isPremium, required this.showAnswer,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final isMcq = type == 'mcq';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('($label)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.teal)),
              const SizedBox(width: 8),
              Expanded(child: Text(questionText, style: TextStyle(fontSize: 14, height: 1.5, color: c.textPrimary))),
              const SizedBox(width: 8),
              Text('($marksLabel)', style: TextStyle(fontSize: 11, color: c.textHint, fontStyle: FontStyle.italic)),
            ],
          ),

          if (isMcq && options != null) ...[
            const SizedBox(height: 10),
            ...List.generate(options!.length, (i) {
              final optLabel = String.fromCharCode(65 + i);
              final optText = options![i].toString();
              final isCorrect = isPremium && showAnswer && correctAnswer == optText;
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isCorrect ? Colors.green.withOpacity(isDark ? 0.2 : 0.08) : c.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: isCorrect ? Colors.green.withOpacity(0.5) : c.divider),
                ),
                child: Row(children: [
                  Container(
                    width: 24, height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isCorrect ? Colors.green : c.divider,
                      shape: BoxShape.circle,
                    ),
                    child: Text(optLabel, style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.bold,
                        color: isCorrect ? Colors.white : c.textSecondary)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(optText, style: TextStyle(fontSize: 13, color: c.textPrimary))),
                  if (isCorrect) const Icon(Icons.check_circle, color: Colors.green, size: 16),
                ]),
              );
            }),
          ],

          if (isPremium && showAnswer) ...[
            if (!isMcq && correctAnswer != null && correctAnswer!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.teal.withOpacity(isDark ? 0.15 : 0.07),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.teal.withOpacity(0.4)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.check_circle_outline, color: Colors.teal, size: 14),
                      const SizedBox(width: 4),
                      const Text('Model Answer', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.teal)),
                    ]),
                    const SizedBox(height: 4),
                    Text(correctAnswer!, style: TextStyle(fontSize: 13, height: 1.5, color: c.textPrimary)),
                  ],
                ),
              ),
            ],
            if (explanation != null && explanation!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(isDark ? 0.12 : 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.withOpacity(0.4)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_outline, color: Colors.amber, size: 14),
                    const SizedBox(width: 6),
                    Expanded(child: Text(explanation!,
                        style: TextStyle(fontSize: 12, color: c.textPrimary, height: 1.4))),
                  ],
                ),
              ),
            ],
          ],

          if (!isPremium && (correctAnswer?.isNotEmpty ?? false)) ...[
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.lock_outline, size: 13, color: Colors.orange),
              const SizedBox(width: 4),
              Text('Answer available for Premium users',
                  style: TextStyle(fontSize: 11, color: Colors.orange.shade700)),
            ]),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// ANSWER GROUP WIDGET
// ─────────────────────────────────────────────

class _AnswerGroupWidget extends StatelessWidget {
  final int questionNumber;
  final List<Map<String, dynamic>> subQuestions;

  const _AnswerGroupWidget({required this.questionNumber, required this.subQuestions});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.teal.withOpacity(isDark ? 0.15 : 0.07),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: Colors.teal, borderRadius: BorderRadius.circular(6)),
              child: Text('Q$questionNumber',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
            ),
          ),
          ...subQuestions.map((sq) {
            final opts = sq['options'];
            final subLabel = opts is Map ? (opts['sub_label'] ?? '').toString() : '';
            final answer = sq['correct_answer'] ?? '';
            final explanation = sq['explanation'] ?? '';
            final type = sq['question_type'] ?? 'theory';
            final isMcq = type == 'mcq';

            return Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider))),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('($subLabel)', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.teal, fontSize: 13)),
                  const SizedBox(height: 6),
                  if (answer.isEmpty)
                    Text('No answer provided yet',
                        style: TextStyle(fontSize: 13, color: c.textHint, fontStyle: FontStyle.italic))
                  else if (isMcq)
                    Text('Correct Answer: $answer',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.teal))
                  else
                    Text(answer, style: TextStyle(fontSize: 13, height: 1.5, color: c.textPrimary)),

                  if (explanation.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.amber.withOpacity(isDark ? 0.12 : 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber.withOpacity(0.4)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.lightbulb_outline, color: Colors.amber, size: 14),
                          const SizedBox(width: 6),
                          Expanded(child: Text(explanation,
                              style: TextStyle(fontSize: 12, color: c.textPrimary, height: 1.4))),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
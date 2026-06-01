// lib/screens/quiz_setup_screen.dart
import 'package:flutter/material.dart';
import 'package:hive/hive.dart'; // ✅ Added for offline storage
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_colors.dart';
import '../utils/error_handler.dart'; // ✅ Added global error handler
import 'quiz_screen.dart';

class QuizSetupScreen extends StatefulWidget {
  final String? questionSetId;
  final List<String>? questionSetIds;
  final String courseTitle;
  final String courseCode;
  final SupabaseClient supabase;
  final List<Map<String, dynamic>>? preloadedItems;

  final Future<void> Function({
    required double scorePercent,
    required double earnedPoints,
    required String courseCode,
  })? onQuizCompleted;

  const QuizSetupScreen({
    super.key,
    this.questionSetId,
    this.questionSetIds,
    required this.courseTitle,
    required this.courseCode,
    required this.supabase,
    this.preloadedItems,
    this.onQuizCompleted, 
  });

  @override
  State<QuizSetupScreen> createState() => _QuizSetupScreenState();
}

class _QuizSetupScreenState extends State<QuizSetupScreen> {
  List<Map<String, dynamic>> _allItems = [];
  bool _loading = true;
  int? _selectedCount;
  bool _isTimed = false;
  int _selectedDuration = 30;
  final List<int> _durationOptions = [15, 30, 45, 60];

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  // ✅ UPDATED: Checks local offline cache first!
  Future<void> _loadItems() async {
    if (widget.preloadedItems != null) {
      setState(() { _allItems = widget.preloadedItems!; _loading = false; });
      return;
    }
    try {
      final ids = widget.questionSetIds ??
          (widget.questionSetId != null ? [widget.questionSetId!] : []);
      if (ids.isEmpty) { setState(() => _loading = false); return; }

      final box = await Hive.openBox('offline_questions');
      List<Map<String, dynamic>> items = [];
      bool fullyCached = true;

      // 1. Check if all requested question sets are saved on the device
      for (final id in ids) {
        if (box.containsKey(id)) {
          final cached = box.get(id) as List;
          items.addAll(cached.map((e) => Map<String, dynamic>.from(e)));
        } else {
          fullyCached = false;
          break;
        }
      }

      // 2. If they are all offline, load them instantly!
      if (fullyCached && items.isNotEmpty) {
        debugPrint("Loaded Quiz Setup from local offline cache!");
      } 
      // 3. Otherwise, fetch from Supabase (with a 5-second timeout)
      else {
        final resp = await widget.supabase
            .from('question_items')
            .select('id, question_type, question_text, options, correct_answer, explanation, question_number, marks, question_set_id')
            .inFilter('question_set_id', ids)
            .order('question_number', ascending: true)
            .timeout(const Duration(seconds: 5));
            
        items = (resp as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }

      setState(() {
        _allItems = items;
        _loading = false;
      });
      
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("${ErrorHandler.clean(e)} You must download this paper first to take it offline."),
          backgroundColor: Colors.orange.shade800,
        ));
      }
    }
  }

  int get _availableCount => _allItems.length;
  int get _quizCount => _selectedCount ?? _availableCount;

  void _startQuiz() {
    if (_allItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("No questions available")));
      return;
    }
    final shuffled = List<Map<String, dynamic>>.from(_allItems)..shuffle();
    Navigator.push(context, MaterialPageRoute(builder: (_) => QuizScreen(
      questions: shuffled.take(_quizCount).toList(),
      courseTitle: widget.courseTitle,
      courseCode: widget.courseCode,
      questionSetId: widget.questionSetId ?? widget.questionSetIds!.first,
      supabase: widget.supabase,
      isTimed: _isTimed,
      durationMinutes: _isTimed ? _selectedDuration : null,
      onQuizCompleted: widget.onQuizCompleted, 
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
            const Text('Quiz Setup', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text(widget.courseCode, style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: cs.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Course banner ──
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark
                            ? [c.surface, c.cardBg]
                            : [cs.primary, cs.primary.withOpacity(0.75)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: isDark ? Border.all(color: c.divider) : null,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.quiz_outlined, color: isDark ? cs.primary : Colors.white, size: 36),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.courseTitle,
                                  style: TextStyle(
                                      color: isDark ? c.textPrimary : Colors.white,
                                      fontWeight: FontWeight.bold, fontSize: 15),
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 4),
                              Text('$_availableCount question(s) available',
                                  style: TextStyle(color: isDark ? c.textSecondary : Colors.white70, fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  Text('How many questions?',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: c.textPrimary)),
                  const SizedBox(height: 4),
                  Text('Questions will be randomly selected',
                      style: TextStyle(fontSize: 13, color: c.textSecondary)),
                  const SizedBox(height: 14),

                  Wrap(
                    spacing: 10, runSpacing: 10,
                    children: [
                      ...[10, 20, 30].map((count) {
                        final available = count <= _availableCount;
                        return _CountChip(
                          label: '$count',
                          selected: _selectedCount == count,
                          disabled: !available,
                          onTap: available ? () => setState(() => _selectedCount = count) : null,
                        );
                      }).toList(),
                      _CountChip(
                        label: 'All ($_availableCount)',
                        selected: _selectedCount == null,
                        disabled: false,
                        onTap: () => setState(() => _selectedCount = null),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),

                  Text('Timer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: c.textPrimary)),
                  const SizedBox(height: 12),

                  Container(
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.divider),
                    ),
                    child: SwitchListTile(
                      title: Text('Enable countdown timer', style: TextStyle(color: c.textPrimary)),
                      subtitle: Text(
                        _isTimed ? 'Quiz will end when time runs out' : 'Take as long as you need',
                        style: TextStyle(fontSize: 12, color: c.textSecondary),
                      ),
                      value: _isTimed,
                      activeColor: cs.primary,
                      onChanged: (v) => setState(() => _isTimed = v),
                    ),
                  ),

                  if (_isTimed) ...[
                    const SizedBox(height: 16),
                    Text('Duration', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: c.textPrimary)),
                    const SizedBox(height: 10),
                    Row(
                      children: _durationOptions.map((d) {
                        final sel = _selectedDuration == d;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedDuration = d),
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: sel ? cs.primary : c.cardBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: sel ? cs.primary : c.divider),
                              ),
                              child: Column(children: [
                                Text('$d', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18,
                                    color: sel ? Colors.white : c.textPrimary)),
                                Text('min', style: TextStyle(fontSize: 11,
                                    color: sel ? Colors.white70 : c.textSecondary)),
                              ]),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],

                  const SizedBox(height: 40),

                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cs.primary.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: cs.primary.withOpacity(0.25)),
                    ),
                    child: Row(children: [
                      Icon(Icons.info_outline, color: cs.primary, size: 18),
                      const SizedBox(width: 10),
                      Expanded(child: Text(
                        _isTimed
                            ? '$_quizCount questions · $_selectedDuration minutes · Answers shown at end'
                            : '$_quizCount questions · No time limit · Answers shown at end',
                        style: TextStyle(fontSize: 13, color: cs.primary),
                      )),
                    ]),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity, height: 54,
                    child: ElevatedButton.icon(
                      onPressed: _availableCount == 0 ? null : _startQuiz,
                      icon: const Icon(Icons.play_arrow, color: Colors.white),
                      label: const Text('Start Quiz',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: cs.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _CountChip extends StatelessWidget {
  final String label;
  final bool selected;
  final bool disabled;
  final VoidCallback? onTap;

  const _CountChip({required this.label, required this.selected, required this.disabled, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? cs.primary : disabled ? c.surface : c.cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: selected ? cs.primary : c.divider),
        ),
        child: Text(label, style: TextStyle(
          fontWeight: FontWeight.bold, fontSize: 14,
          color: selected ? Colors.white : disabled ? c.textHint : c.textPrimary,
        )),
      ),
    );
  }
}
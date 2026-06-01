// lib/screens/quiz_filter_screen.dart
import 'package:flutter/material.dart';
import 'package:hive/hive.dart'; // ✅ Added for offline support
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_colors.dart';
import '../utils/error_handler.dart'; // ✅ Added global error handler
import 'quiz_setup_screen.dart';

class QuizFilterScreen extends StatefulWidget {
  final String userId;
  final String? university;
  final String? department;
  final SupabaseClient supabase;

  final Future<void> Function({
    required double scorePercent,
    required double earnedPoints,
    required String courseCode,
  })? onQuizCompleted;

  const QuizFilterScreen({
    super.key,
    required this.userId,
    required this.supabase,
    this.university,
    this.department,
    this.onQuizCompleted, 
  });

  @override
  State<QuizFilterScreen> createState() => _QuizFilterScreenState();
}

class _QuizFilterScreenState extends State<QuizFilterScreen> {
  String? _selectedSession;
  String? _selectedSemester;

  final Map<String, Map<String, dynamic>> _papersMap = {};
  List<Map<String, dynamic>> get _papers => _papersMap.values.toList();

  final List<String> _selectedIds = [];

  bool _loading = false;
  bool _hasFetched = false;

  final List<String> _sessions = [
    '2022/2023', '2023/2024', '2024/2025', '2025/2026',
  ];
  final List<String> _semesters = [
    'First Semester', 'Second Semester',
  ];

  bool get _isStaff => widget.userId.isNotEmpty && (widget.department != null); // Simplest way to check for Staff view given the context

  Future<void> _fetchPapers() async {
    if (_selectedSession == null || _selectedSemester == null) {
      _showSnack("Please select both session and semester");
      return;
    }

    setState(() { _loading = true; });

    try {
      dynamic query = widget.supabase
          .from('questions')
          .select('id, title, course_code, session, semester, year')
          .eq('approved', true)
          .eq('session', _selectedSession!)
          .eq('semester', _selectedSemester!);

      // ✅ STRICT ENFORCEMENT: Locks users/staff to their specific University & Department
      if (widget.university != null && widget.university!.trim().isNotEmpty) {
        query = query.eq('university', widget.university!);
      }
      if (widget.department != null && widget.department!.trim().isNotEmpty) {
        query = query.eq('department', widget.department!);
      }

      query = query.order('course_code', ascending: true);
      
      // ⏱️ FAST FAIL: Timeout after 5 seconds to instantly trigger offline mode
      final resp = await query.timeout(const Duration(seconds: 5));

      final allPapers = (resp as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      if (allPapers.isEmpty) {
        setState(() { _loading = false; _hasFetched = true; });
        _showSnack("No papers found for the selected session & semester");
        return;
      }

      final allIds = allPapers.map((p) => p['id'].toString()).toList();
      final structuredResp = await widget.supabase
          .from('question_items')
          .select('question_set_id')
          .inFilter('question_set_id', allIds) 
          .timeout(const Duration(seconds: 5));

      final structuredIds = (structuredResp as List)
          .whereType<Map>()
          .map((e) => e['question_set_id'].toString())
          .toSet();

      final structured = allPapers
          .where((p) => structuredIds.contains(p['id'].toString()))
          .toList();

      setState(() {
        _papersMap.clear();
        for (final p in structured) {
          _papersMap[p['id'].toString()] = p;
        }
        _loading = false;
        _hasFetched = true;
      });
    } catch (e) {
      // ✅ OFFLINE FALLBACK LOGIC
      _showSnack("${ErrorHandler.clean(e)} Showing downloaded offline papers.");
      
      final box = await Hive.openBox('qna_cache');
      final offlineBox = await Hive.openBox('offline_questions');
      final offlineKeys = offlineBox.keys.map((k) => k.toString()).toSet();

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
           
           // If they are offline, they can ONLY play quizzes they downloaded
           if (!offlineKeys.contains(r['id'].toString())) match = false;

           if (match) cached.add(r);
        }
      }

      setState(() {
        _papersMap.clear();
        for (final p in cached) {
          _papersMap[p['id'].toString()] = p;
        }
        _loading = false;
        _hasFetched = true;
      });
    }
  }

  void _togglePaper(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _toggleSelectAll() {
    final papers = _papers;
    setState(() {
      if (_selectedIds.length == papers.length) {
        _selectedIds.clear();
      } else {
        _selectedIds.clear();
        _selectedIds.addAll(papers.map((p) => p['id'].toString()));
      }
    });
  }

  void _clearAll() {
    setState(() {
      _papersMap.clear();
      _selectedIds.clear();
      _hasFetched = false;
      _selectedSession = null;
      _selectedSemester = null;
    });
  }

  Future<void> _startQuiz() async {
    if (_selectedIds.isEmpty) {
      _showSnack("Select at least one paper");
      return;
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text("Loading questions..."),
              ],
            ),
          ),
        ),
      ),
    );

    try {
      List<Map<String, dynamic>> items = [];
      final box = await Hive.openBox('offline_questions');
      bool allLocal = true;

      // ✅ 1. Check if all selected papers are available offline
      for (final id in _selectedIds) {
         if (box.containsKey(id)) {
            final cached = box.get(id) as List;
            items.addAll(cached.map((e) => Map<String, dynamic>.from(e)));
         } else {
            allLocal = false;
            break;
         }
      }

      // ✅ 2. If they are not all local, try fetching from the internet
      if (!allLocal) {
        items.clear(); // Reset to avoid mixing data
        final resp = await widget.supabase
            .from('question_items')
            .select('id, question_type, question_text, options, correct_answer, explanation, question_number, marks, question_set_id')
            .inFilter('question_set_id', List<String>.from(_selectedIds))
            .timeout(const Duration(seconds: 5));

        items = (resp as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } else {
        debugPrint("Loaded Quiz Filter questions from offline cache!");
      }

      if (mounted) Navigator.pop(context); // Close loading dialog

      if (items.isEmpty) {
        _showSnack("No questions found in selected papers");
        return;
      }

      final selectedPapers = _papers
          .where((p) => _selectedIds.contains(p['id'].toString()))
          .toList();

      final courseLabel = selectedPapers.length == 1
          ? selectedPapers.first['course_code'] ?? 'Quiz'
          : '${selectedPapers.length} Courses Mixed';

      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => QuizSetupScreen(
              questionSetId: _selectedIds.first,
              courseTitle: courseLabel,
              courseCode: courseLabel,
              supabase: widget.supabase,
              preloadedItems: items, // Passing items so QuizSetupScreen doesn't fetch again!
              onQuizCompleted: widget.onQuizCompleted, 
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context); // Close loading dialog
      
      // ✅ Using the clean ErrorHandler
      _showSnack("${ErrorHandler.clean(e)} You might need to download these papers first.");
    }
  }

  void _showSnack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final papers = _papers;
    final allSelected = papers.isNotEmpty && _selectedIds.length == papers.length;

    // Check if the user is a staff member based on the navigation route from Home
    final isStaff = widget.userId.isNotEmpty && ModalRoute.of(context)?.settings.arguments == 'staff';

    return Scaffold(
      backgroundColor: c.pageBg,
      appBar: AppBar(
        backgroundColor: isDark ? c.surface : cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Quiz Mode', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          if (_hasFetched)
            TextButton.icon(
              onPressed: _clearAll,
              icon: const Icon(Icons.refresh, color: Colors.white, size: 18),
              label: const Text('Reset', style: TextStyle(color: Colors.white, fontSize: 13)),
            ),
        ],
      ),
      body: Column(
        children: [
          // ✅ NEW: Staff Preview Indicator
          if (isStaff || widget.department != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
              color: Colors.orange.withOpacity(isDark ? 0.2 : 0.1),
              child: Row(
                children: [
                  const Icon(Icons.admin_panel_settings, color: Colors.orange, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Staff QA Mode: Previewing ${widget.department ?? 'your department'}',
                      style: const TextStyle(color: Colors.orange, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
            
          Container(
            color: isDark ? c.surface : cs.primary,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: Column(
              children: [
                _DropdownField(
                  label: 'Session',
                  icon: Icons.calendar_today,
                  value: _selectedSession,
                  items: _sessions,
                  onChanged: (v) => setState(() => _selectedSession = v),
                ),
                const SizedBox(height: 10),
                _DropdownField(
                  label: 'Semester',
                  icon: Icons.school_outlined,
                  value: _selectedSemester,
                  items: _semesters,
                  onChanged: (v) => setState(() => _selectedSemester = v),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _loading ? null : _fetchPapers,
                    icon: _loading
                        ? SizedBox(
                            width: 16, height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: cs.primary),
                          )
                        : Icon(Icons.search, color: cs.primary),
                    label: Text(
                      _loading ? 'Loading...' : 'Find Papers',
                      style: TextStyle(
                          color: cs.primary, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? c.cardBg : Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                if (_hasFetched && papers.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Change session/semester and tap Find Papers to add more',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? c.textSecondary : Colors.white70,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            child: !_hasFetched
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.quiz_outlined, size: 72, color: c.iconMuted),
                        const SizedBox(height: 12),
                        Text(
                          'Select session & semester\nthen tap Find Papers',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 15, color: c.textSecondary, height: 1.5),
                        ),
                      ],
                    ),
                  )
                : papers.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.inbox_outlined, size: 64, color: c.iconMuted),
                            const SizedBox(height: 12),
                            Text('No structured papers found',
                                style: TextStyle(fontSize: 15, color: c.textSecondary)),
                            const SizedBox(height: 4),
                            Text(
                              'Papers need structured questions\nadded by admin to appear here',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: c.textHint),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          Container(
                            color: isDark ? c.pageBg : cs.primary.withOpacity(0.07),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            child: Row(
                              children: [
                                Icon(Icons.check_box_outlined, color: cs.primary, size: 16),
                                const SizedBox(width: 6),
                                Text(
                                  '${papers.length} paper(s) · ${_selectedIds.length} selected',
                                  style: TextStyle(fontSize: 13, color: c.textPrimary),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: _toggleSelectAll,
                                  style: TextButton.styleFrom(
                                    foregroundColor: cs.primary,
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                  ),
                                  child: Text(
                                    allSelected ? 'Deselect All' : 'Select All',
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: ListView.separated(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              itemCount: papers.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final paper = papers[i];
                                final id = paper['id'].toString();
                                final isSelected = _selectedIds.contains(id);
                                final sessionLabel =
                                    '${paper['session'] ?? ''} · ${paper['semester'] ?? ''}';

                                return GestureDetector(
                                  onTap: () => _togglePaper(id),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 150),
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: isSelected ? cs.primary.withOpacity(0.1) : c.cardBg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected ? cs.primary : c.divider,
                                        width: isSelected ? 2 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        AnimatedContainer(
                                          duration: const Duration(milliseconds: 150),
                                          width: 24, height: 24,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: isSelected ? cs.primary : c.cardBg,
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(
                                              color: isSelected ? cs.primary : c.divider,
                                              width: 2,
                                            ),
                                          ),
                                          child: isSelected
                                              ? const Icon(Icons.check, color: Colors.white, size: 16)
                                              : null,
                                        ),
                                        const SizedBox(width: 12),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: isSelected ? cs.primary : cs.primary.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            paper['course_code'] ?? '—',
                                            style: TextStyle(
                                              color: isSelected ? Colors.white : cs.primary,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                paper['title'] ?? 'Untitled',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13,
                                                  color: isSelected ? cs.primary : c.textPrimary,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 2),
                                              Text(sessionLabel,
                                                  style: TextStyle(fontSize: 11, color: c.textSecondary)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
          ),

          if (_selectedIds.isNotEmpty)
            Container(
              color: c.cardBg,
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _startQuiz,
                  icon: const Icon(Icons.play_arrow, color: Colors.white),
                  label: Text(
                    _selectedIds.length == 1
                        ? 'Start Quiz — 1 paper'
                        : 'Start Quiz — ${_selectedIds.length} papers mixed',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: cs.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DropdownField extends StatelessWidget {
  final String label;
  final IconData icon;
  final String? value;
  final List<String> items;
  final ValueChanged<String?> onChanged;

  const _DropdownField({
    required this.label,
    required this.icon,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);

    return Container(
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: DropdownButtonFormField<String>(
        value: value,
        dropdownColor: c.cardBg,
        style: TextStyle(color: c.textPrimary, fontSize: 15),
        iconEnabledColor: Theme.of(context).colorScheme.primary,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: Theme.of(context).colorScheme.primary),
          prefixIcon: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 18),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        ),
        items: items.map((s) => DropdownMenuItem(
              value: s,
              child: Text(s, style: TextStyle(color: c.textPrimary)),
            )).toList(),
        onChanged: onChanged,
      ),
    );
  }
}
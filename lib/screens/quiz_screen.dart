// lib/screens/quiz_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:screen_protector/screen_protector.dart'; // ✅ Added for screenshot protection
import 'package:hive_flutter/hive_flutter.dart'; // ✅ Added to check Premium status

import '../theme/app_colors.dart';
import 'quiz_results_screen.dart';

// ✅ ADDED: Import the Ad Helper
import '../ad_helper.dart';

class QuizScreen extends StatefulWidget {
  final List<Map<String, dynamic>> questions;
  final String courseTitle;
  final String courseCode;
  final String questionSetId;
  final SupabaseClient supabase;
  final bool isTimed;
  final int? durationMinutes;

  final Future<void> Function({
    required double scorePercent,
    required double earnedPoints, 
    required String courseCode,
  })? onQuizCompleted;

  const QuizScreen({
    super.key,
    required this.questions,
    required this.courseTitle,
    required this.courseCode,
    required this.questionSetId,
    required this.supabase,
    required this.isTimed,
    this.durationMinutes,
    this.onQuizCompleted,
  });

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  int _currentIndex = 0;
  
  final Map<int, dynamic> _answers = {}; 
  final Set<int> _revealedTheory = {}; 
  final Map<int, TextEditingController> _theoryControllers = {};

  bool _quizFinished = false;
  Timer? _timer;
  int _secondsRemaining = 0;
  int _secondsElapsed = 0;

  @override
  void initState() {
    super.initState();
    
    // ✅ Turn ON the screenshot shield when the quiz starts!
    ScreenProtector.preventScreenshotOn(); 
    
    // ✅ Secretly load the Full Screen Ad if they are a free user
    _preloadAdIfNotPremium();
    
    if (widget.isTimed && widget.durationMinutes != null) {
      _secondsRemaining = widget.durationMinutes! * 60;
      _startTimer();
    } else {
      _startElapsedTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final ctrl in _theoryControllers.values) {
      ctrl.dispose();
    }
    
    // ✅ Turn OFF the shield when they leave the quiz
    ScreenProtector.preventScreenshotOff(); 
    
    super.dispose();
  }

  // ✅ ADDED: Function to check Hive and quietly preload the ad
  Future<void> _preloadAdIfNotPremium() async {
    try {
      final box = await Hive.openBox('userBox');
      final isPremium = box.get('isPremium', defaultValue: false) == true;
      if (!isPremium) {
        AdHelper.loadInterstitialAd();
      }
    } catch (e) {
      debugPrint("Failed to preload ad: $e");
    }
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _secondsElapsed++;
        if (_secondsRemaining > 0) { _secondsRemaining--; }
        else { _timer?.cancel(); _finishQuiz(); }
      });
    });
  }

  void _startElapsedTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _secondsElapsed++);
    });
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  bool _canProceedFromCurrentQuestion() {
    final q = widget.questions[_currentIndex];
    if (q['question_type'] == 'mcq') return true; 

    final theoryData = _answers[_currentIndex] as Map<String, dynamic>?;
    final text = theoryData?['text']?.toString().trim() ?? '';
    final score = theoryData?['score'];

    if (text.isNotEmpty && score == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('⚠️ You typed an answer! Please reveal the guide and grade it before moving on.', 
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          backgroundColor: Colors.orange.shade800,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false; 
    }
    return true; 
  }

  void _goNext() {
    if (!mounted) return;
    if (!_canProceedFromCurrentQuestion()) return; 

    if (_currentIndex < widget.questions.length - 1) {
      setState(() => _currentIndex++);
    } else {
      _confirmSubmit();
    }
  }

  void _goPrev() { 
    if (!_canProceedFromCurrentQuestion()) return; 
    if (_currentIndex > 0) setState(() => _currentIndex--); 
  }

  void _jumpTo(int index) { 
    if (!_canProceedFromCurrentQuestion()) return; 
    setState(() => _currentIndex = index); 
    Navigator.pop(context); 
  }

  // ✅ UPDATED: Now checks for premium before showing the Results screen
  void _finishQuiz() async {
    if (_quizFinished) return;
    _timer?.cancel();
    setState(() => _quizFinished = true);

    // This is the function that actually moves the user to the results screen
    void navigateToResults() {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => QuizResultsScreen(
        questions: widget.questions,
        answers: _answers,
        courseTitle: widget.courseTitle,
        courseCode: widget.courseCode,
        questionSetId: widget.questionSetId,
        supabase: widget.supabase,
        isTimed: widget.isTimed,
        durationMinutes: widget.durationMinutes,
        timeTakenSeconds: _secondsElapsed,
        onQuizCompleted: widget.onQuizCompleted,
      )));
    }

    try {
      final box = await Hive.openBox('userBox');
      final isPremium = box.get('isPremium', defaultValue: false) == true;

      if (isPremium) {
        // Premium users skip the ad and go straight to the results
        navigateToResults();
      } else {
        // Free users get hit with the Interstitial Ad first!
        AdHelper.showInterstitialAd(
          onAdClosed: () {
            // Once they close the ad, it immediately takes them to their score
            navigateToResults();
          },
        );
      }
    } catch (e) {
      // Fallback: If checking Hive fails for some reason, just show the results so they don't get stuck
      navigateToResults();
    }
  }

  void _confirmSubmit() {
    if (!_canProceedFromCurrentQuestion()) return; 

    int answeredCount = 0;
    for (int i = 0; i < widget.questions.length; i++) {
      if (_answers.containsKey(i)) {
        if (widget.questions[i]['question_type'] != 'mcq') {
           if (_answers[i] is Map && _answers[i]['score'] != null) answeredCount++;
        } else {
           answeredCount++;
        }
      }
    }
    
    final unanswered = widget.questions.length - answeredCount;
    
    if (unanswered > 0) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Submit Quiz?'),
          content: Text('You have $unanswered uncompleted question(s). They will be marked incorrect.\n\nSubmit anyway?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Continue Quiz')),
            ElevatedButton(
              onPressed: () { Navigator.pop(ctx); _finishQuiz(); },
              child: const Text('Submit', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
    } else { 
      _finishQuiz(); 
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;

    final q = widget.questions[_currentIndex];
    final opts = q['options'];
    final type = q['question_type'] ?? 'theory';
    final isMcq = type == 'mcq';
    final choices = opts is Map ? opts['choices'] as List? : null;
    final subLabel = opts is Map ? (opts['sub_label'] ?? '').toString() : '';
    final qNum = (q['question_number'] as num?)?.toInt() ?? 0;
    final questionText = q['question_text'] ?? '';
    
    final marksLabel = isMcq ? '3 pts' : '1 pt'; 

    final isLast = _currentIndex == widget.questions.length - 1;

    final timerDanger = widget.isTimed && _secondsRemaining < 60;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: c.pageBg,
      appBar: AppBar(
        backgroundColor: isDark ? c.surface : cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.courseCode, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            Text('${_currentIndex + 1} of ${widget.questions.length}',
                style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        actions: [
          if (widget.isTimed)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: timerDanger ? Colors.red.withOpacity(0.25) : Colors.white.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(children: [
                Icon(Icons.timer_outlined, color: timerDanger ? Colors.red : Colors.white, size: 16),
                const SizedBox(width: 4),
                Text(_formatTime(_secondsRemaining),
                    style: TextStyle(color: timerDanger ? Colors.red : Colors.white,
                        fontWeight: FontWeight.bold, fontSize: 14)),
              ]),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(_formatTime(_secondsElapsed),
                  style: const TextStyle(color: Colors.white70, fontSize: 13)),
            ),
          TextButton(
            onPressed: _confirmSubmit,
            child: const Text('Submit', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      drawer: _QuizNavigationDrawer(
        questions: widget.questions, answers: _answers,
        currentIndex: _currentIndex, onJump: _jumpTo,
      ),
      body: Column(
        children: [
          LinearProgressIndicator(
            value: (_currentIndex + 1) / widget.questions.length,
            backgroundColor: cs.primary.withOpacity(0.15),
            valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
            minHeight: 4,
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.divider),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: cs.primary, borderRadius: BorderRadius.circular(6)),
                            child: Text('Q$qNum$subLabel',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isMcq ? Colors.green.withOpacity(0.15) : Colors.purple.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(isMcq ? 'MCQ' : 'Theory',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold,
                                    color: isMcq ? Colors.green : Colors.purple)),
                          ),
                          const Spacer(),
                          Text('($marksLabel)',
                              style: TextStyle(fontSize: 12, color: c.textSecondary, fontStyle: FontStyle.italic)),
                        ]),
                        const SizedBox(height: 14),
                        Text(questionText, style: TextStyle(fontSize: 15, height: 1.6, color: c.textPrimary)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  if (isMcq && choices != null)
                    ..._buildMcqOptions(choices, c, cs)
                  else
                    _buildTheoryFlashcard(q, c, cs),

                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),

          Container(
            padding: const EdgeInsets.all(12),
            color: c.cardBg,
            child: Row(children: [
              if (_currentIndex > 0) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _goPrev,
                    icon: const Icon(Icons.arrow_back, size: 18),
                    label: const Text('Previous'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cs.primary,
                      side: BorderSide(color: cs.primary),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: isLast ? _confirmSubmit : _goNext,
                  icon: Icon(isLast ? Icons.check_circle_outline : Icons.arrow_forward, color: Colors.white, size: 18),
                  label: Text(isLast ? 'Submit Quiz' : 'Next',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isLast ? Colors.green : cs.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ]),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildMcqOptions(List choices, AppColors c, ColorScheme cs) {
    return List.generate(choices.length, (i) {
      final optLabel = String.fromCharCode(65 + i);
      final optText = choices[i].toString();
      final isSelected = _answers[_currentIndex] == optText;

      return GestureDetector(
        onTap: () {
          setState(() => _answers[_currentIndex] = optText);
          Future.delayed(const Duration(milliseconds: 400), () {
            if (mounted && _answers[_currentIndex] == optText) _goNext();
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? cs.primary.withOpacity(0.1) : c.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSelected ? cs.primary : c.divider, width: isSelected ? 2 : 1),
          ),
          child: Row(children: [
            Container(
              width: 32, height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected ? cs.primary : c.surface,
                shape: BoxShape.circle,
              ),
              child: Text(optLabel, style: TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 14,
                  color: isSelected ? Colors.white : c.textSecondary)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(optText, style: TextStyle(
                fontSize: 14,
                color: isSelected ? cs.primary : c.textPrimary,
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal))),
            if (isSelected) Icon(Icons.check_circle, color: cs.primary, size: 20),
          ]),
        ),
      );
    });
  }

  Widget _buildTheoryFlashcard(Map<String, dynamic> q, AppColors c, ColorScheme cs) {
    final isRevealed = _revealedTheory.contains(_currentIndex);
    final theoryData = _answers[_currentIndex] as Map<String, dynamic>? ?? {'text': '', 'score': null};
    final currentText = theoryData['text'] as String;
    final currentScore = theoryData['score'] as double?;

    final controller = _theoryControllers.putIfAbsent(
      _currentIndex,
      () => TextEditingController(text: currentText),
    );

    final markingGuide = q['correct_answer']?.toString().trim() ?? q['explanation']?.toString().trim() ?? 'No marking guide provided by lecturer.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: c.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isRevealed ? c.divider : cs.primary.withOpacity(0.5)),
          ),
          child: TextField(
            controller: controller,
            readOnly: isRevealed, 
            maxLines: 5,
            onChanged: (v) => _answers[_currentIndex] = {'text': v, 'score': currentScore},
            style: TextStyle(fontSize: 14, height: 1.6, color: isRevealed ? c.textSecondary : c.textPrimary),
            decoration: InputDecoration(
              hintText: 'Type your answer here before revealing the guide...',
              hintStyle: TextStyle(color: c.textHint),
              contentPadding: const EdgeInsets.all(16),
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 20),

        if (!isRevealed)
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton.icon(
              onPressed: () {
                if (currentText.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: const Text('⚠️ Please type your answer before revealing the guide!'),
                      backgroundColor: Colors.orange.shade800,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  return;
                }
                setState(() => _revealedTheory.add(_currentIndex));
              },
              icon: const Icon(Icons.visibility_outlined, color: Colors.white),
              label: const Text('Reveal Marking Guide', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: cs.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          )
        else ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.teal.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.teal.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.menu_book, color: Colors.teal, size: 18),
                    SizedBox(width: 8),
                    Text('Official Marking Guide', style: TextStyle(color: Colors.teal, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 12),
                Text(markingGuide, style: TextStyle(fontSize: 14, height: 1.5, color: c.textPrimary)),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('How accurately did you answer?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: c.textPrimary)),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildGradeButton(
                label: 'Missed it', color: Colors.red, icon: Icons.cancel_outlined, 
                score: 0.0, isSelected: currentScore == 0.0, currentText: currentText,
              ),
              const SizedBox(width: 8),
              _buildGradeButton(
                label: 'Partial', color: Colors.orange, icon: Icons.thumbs_up_down_outlined, 
                score: 0.5, isSelected: currentScore == 0.5, currentText: currentText,
              ),
              const SizedBox(width: 8),
              _buildGradeButton(
                label: 'Nailed it', color: Colors.green, icon: Icons.check_circle_outline, 
                score: 1.0, isSelected: currentScore == 1.0, currentText: currentText,
              ),
            ],
          )
        ],
      ],
    );
  }

  Widget _buildGradeButton({
    required String label, required Color color, required IconData icon, 
    required double score, required bool isSelected, required String currentText
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _answers[_currentIndex] = {'text': currentText, 'score': score});
          Future.delayed(const Duration(milliseconds: 500), () {
            if (mounted) _goNext();
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? color : color.withOpacity(0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isSelected ? color : color.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              Icon(icon, color: isSelected ? Colors.white : color, size: 22),
              const SizedBox(height: 4),
              Text(label, style: TextStyle(
                color: isSelected ? Colors.white : color,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              )),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuizNavigationDrawer extends StatelessWidget {
  final List<Map<String, dynamic>> questions;
  final Map<int, dynamic> answers;
  final int currentIndex;
  final void Function(int) onJump;

  const _QuizNavigationDrawer({
    required this.questions, required this.answers,
    required this.currentIndex, required this.onJump,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;
    
    int answered = 0;
    for (int i = 0; i < questions.length; i++) {
      if (answers.containsKey(i)) {
        if (questions[i]['question_type'] != 'mcq') {
           if (answers[i] is Map && answers[i]['score'] != null) answered++;
        } else {
           answered++;
        }
      }
    }
    final total = questions.length;

    return Drawer(
      backgroundColor: c.cardBg,
      child: Column(children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
          color: cs.primary,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Questions', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 6),
              Text('$answered of $total completed', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: total > 0 ? answered / total : 0,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 5, crossAxisSpacing: 8, mainAxisSpacing: 8),
            itemCount: questions.length,
            itemBuilder: (_, i) {
              
              bool isAnswered = false;
              if (answers.containsKey(i)) {
                if (questions[i]['question_type'] != 'mcq') {
                  isAnswered = answers[i] is Map && answers[i]['score'] != null;
                } else {
                  isAnswered = true;
                }
              }
              
              final isCurrent = i == currentIndex;
              return GestureDetector(
                onTap: () => onJump(i),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isCurrent ? cs.primary
                        : isAnswered ? Colors.green.withOpacity(0.2)
                        : c.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isCurrent ? cs.primary
                          : isAnswered ? Colors.green
                          : c.divider,
                    ),
                  ),
                  child: Text('${i + 1}', style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 13,
                    color: isCurrent ? Colors.white
                        : isAnswered ? Colors.green
                        : c.textSecondary,
                  )),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            _LegendDot(color: cs.primary, label: 'Current'),
            const SizedBox(width: 16),
            _LegendDot(color: Colors.green, label: 'Completed'),
            const SizedBox(width: 16),
            _LegendDot(color: AppColors.of(context).divider, label: 'Pending'),
          ]),
        ),
      ]),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(fontSize: 11, color: AppColors.of(context).textSecondary)),
    ]);
  }
}
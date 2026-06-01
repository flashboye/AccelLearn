// lib/screens/quiz_results_screen.dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_colors.dart';

class QuizResultsScreen extends StatefulWidget {
  final List<Map<String, dynamic>> questions;
  final Map<int, dynamic> answers; 
  final String courseTitle;
  final String courseCode;
  final String questionSetId;
  final SupabaseClient supabase;
  final bool isTimed;
  final int? durationMinutes;
  final int timeTakenSeconds;

  final Future<void> Function({
    required double scorePercent,
    required double earnedPoints, 
    required String courseCode,
  })? onQuizCompleted;

  const QuizResultsScreen({
    super.key,
    required this.questions, required this.answers,
    required this.courseTitle, required this.courseCode,
    required this.questionSetId, required this.supabase,
    required this.isTimed, this.durationMinutes,
    required this.timeTakenSeconds,
    this.onQuizCompleted, 
  });

  @override
  State<QuizResultsScreen> createState() => _QuizResultsScreenState();
}

class _QuizResultsScreenState extends State<QuizResultsScreen> {
  bool _saving = true;
  bool _saved = false;
  bool _showReview = false;
  
  late double _earnedScore; 
  late double _totalPossibleScore; 
  late double _scorePercent;
  late String _grade;

  @override
  void initState() {
    super.initState();
    _calculateScore();
    _saveResult();
  }

  void _calculateScore() {
    double earned = 0.0;
    double possible = 0.0;
    
    for (int i = 0; i < widget.questions.length; i++) {
      final q = widget.questions[i];
      final type = q['question_type'] ?? 'theory';
      final isMcq = type == 'mcq';
      
      // ✅ REVERTED: We strictly use the App's Gamification logic (3 for MCQ, 1 for Theory)
      // The original exam 'marks' field is completely ignored for scoring purposes.
      final double questionWeight = isMcq ? 3.0 : 1.0;
      possible += questionWeight;

      final userAnswer = widget.answers[i];
      if (userAnswer == null) continue;
      
      if (isMcq) {
        final correctAnswer = q['correct_answer'];
        if (correctAnswer != null && userAnswer.toString().trim() == correctAnswer.toString().trim()) {
          earned += questionWeight; 
        }
      } else {
        if (userAnswer is Map) {
          final score = userAnswer['score'] as double?;
          if (score != null) {
            earned += (score * questionWeight); 
          }
        }
      }
    }
    
    _earnedScore = earned;
    _totalPossibleScore = possible;
    _scorePercent = possible > 0 ? (earned / possible * 100) : 0;
    _grade = _getGrade(_scorePercent);
  }

  String _getGrade(double p) {
    if (p >= 70) return 'A'; if (p >= 60) return 'B';
    if (p >= 50) return 'C'; if (p >= 45) return 'D'; return 'F';
  }

  Color _getGradeColor(String g) {
    switch (g) {
      case 'A': return Colors.green; case 'B': return Colors.lightGreen;
      case 'C': return Colors.orange; case 'D': return Colors.deepOrange;
      default: return Colors.red;
    }
  }

  String _getGradeMessage(String g) {
    switch (g) {
      case 'A': return 'Excellent! Outstanding performance 🎉';
      case 'B': return 'Very Good! Keep it up 👍';
      case 'C': return 'Good. A bit more practice will help 📚';
      case 'D': return 'Fair. Review the answers carefully 🔍';
      default: return 'Keep studying. You can do better! 💪';
    }
  }

  String _formatTime(int seconds) {
    final m = seconds ~/ 60; final s = seconds % 60;
    return m == 0 ? '${s}s' : '${m}m ${s}s';
  }

  Future<void> _saveResult() async {
    try {
      final user = widget.supabase.auth.currentUser;
      if (user == null) { setState(() => _saving = false); return; }

      final answersJson = List.generate(widget.questions.length, (i) {
        final q = widget.questions[i];
        final opts = q['options'];
        final subLabel = opts is Map ? (opts['sub_label'] ?? '').toString() : '';
        final qNum = (q['question_number'] as num?)?.toInt() ?? 0;
        
        var safeAnswer = widget.answers[i];
        if (q['question_type'] != 'mcq' && safeAnswer is Map) {
           final text = safeAnswer['text'] ?? '';
           final score = safeAnswer['score'];
           String gradeLabel = "Missed it (0.0)";
           if (score == 1.0) gradeLabel = "Nailed it (1.0)";
           else if (score == 0.5) gradeLabel = "Partially Correct (0.5)";
           safeAnswer = "Answer: $text\nSelf-Grade: $gradeLabel";
        }
        
        return {
          'question_index': i, 'question_label': 'Q$qNum$subLabel',
          'question_text': q['question_text'], 'question_type': q['question_type'],
          'user_answer': safeAnswer, 'correct_answer': q['correct_answer'],
          'explanation': q['explanation'], 'marks': q['marks'],
        };
      });

      await widget.supabase.from('quiz_attempts').insert({
        'user_id': user.id, 'question_set_id': widget.questionSetId,
        'course_code': widget.courseCode, 'course_title': widget.courseTitle,
        'total_questions': widget.questions.length, 'correct_answers': _earnedScore,
        'score_percent': double.parse(_scorePercent.toStringAsFixed(1)),
        'timed': widget.isTimed, 'duration_minutes': widget.durationMinutes,
        'time_taken_seconds': widget.timeTakenSeconds, 'answers': answersJson,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });

      setState(() { _saving = false; _saved = true; });

      if (widget.onQuizCompleted != null) {
        await widget.onQuizCompleted!(
          scorePercent: _scorePercent,
          earnedPoints: _earnedScore, 
          courseCode: widget.courseCode,
        );
      }
    } catch (e) {
      debugPrint("Failed to save quiz result: $e");
      setState(() => _saving = false);
    }
  }

  String _formatScore(double score) {
    if (score == score.truncateToDouble()) return score.toInt().toString();
    return score.toString();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final gradeColor = _getGradeColor(_grade);

    return Scaffold(
      backgroundColor: c.pageBg,
      appBar: AppBar(
        backgroundColor: isDark ? c.surface : cs.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Quiz Results', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text(widget.courseCode, style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        actions: [
          if (_saving)
            const Padding(padding: EdgeInsets.only(right: 16),
                child: SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)))
          else if (_saved)
            const Padding(padding: EdgeInsets.only(right: 16),
                child: Icon(Icons.cloud_done, color: Colors.white70)),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [gradeColor.withOpacity(0.85), gradeColor],
                begin: Alignment.topLeft, end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [BoxShadow(color: gradeColor.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: Column(children: [
              Container(
                width: 80, height: 80,
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.25), shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(_grade, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 36)),
              ),
              const SizedBox(height: 14),
              Text('${_formatScore(_earnedScore)} / ${_formatScore(_totalPossibleScore)} pts',
                  style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
              Text('${_scorePercent.toStringAsFixed(1)}%',
                  style: const TextStyle(color: Colors.white70, fontSize: 16)),
              const SizedBox(height: 8),
              Text(_getGradeMessage(_grade),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 14)),
            ]),
          ),

          const SizedBox(height: 16),

          Row(children: [
            _StatCard(icon: Icons.timer_outlined, label: 'Time Taken', value: _formatTime(widget.timeTakenSeconds), color: cs.primary),
            const SizedBox(width: 10),
            _StatCard(icon: Icons.check_circle_outline, label: 'Earned Pts', value: _formatScore(_earnedScore), color: Colors.green),
            const SizedBox(width: 10),
            _StatCard(icon: Icons.cancel_outlined, label: 'Lost Pts', value: _formatScore(_totalPossibleScore - _earnedScore), color: Colors.red),
          ]),

          const SizedBox(height: 20),

          GestureDetector(
            onTap: () => setState(() => _showReview = !_showReview),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.divider),
              ),
              child: Row(children: [
                Icon(Icons.rate_review_outlined, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(child: Text('Review Answers',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: c.textPrimary))),
                Icon(_showReview ? Icons.expand_less : Icons.expand_more, color: c.textSecondary),
              ]),
            ),
          ),

          if (_showReview) ...[
            const SizedBox(height: 10),
            ...List.generate(widget.questions.length, (i) {
              final q = widget.questions[i];
              final opts = q['options'];
              final subLabel = opts is Map ? (opts['sub_label'] ?? '').toString() : '';
              final qNum = (q['question_number'] as num?)?.toInt() ?? 0;
              final type = q['question_type'] ?? 'theory';
              final isMcq = type == 'mcq';
              final correctAnswer = q['correct_answer'] ?? '';
              final explanation = q['explanation'] ?? '';
              final userAnswer = widget.answers[i];
              final choices = opts is Map ? opts['choices'] as List? : null;
              
              bool isCorrect = false;
              bool isPartial = false;
              String? theoryText;
              
              if (isMcq) {
                isCorrect = userAnswer != null && userAnswer.toString().trim() == correctAnswer.toString().trim();
              } else {
                if (userAnswer is Map) {
                  theoryText = userAnswer['text'];
                  final score = userAnswer['score'];
                  if (score == 1.0) isCorrect = true;
                  if (score == 0.5) isPartial = true;
                }
              }

              return _ReviewCard(
                index: i, questionLabel: 'Q$qNum$subLabel',
                questionText: q['question_text'] ?? '', type: type,
                choices: choices, userAnswer: isMcq ? userAnswer : theoryText,
                correctAnswer: correctAnswer, explanation: explanation,
                isCorrect: isCorrect, isPartial: isPartial, isMcq: isMcq,
              );
            }),
          ],

          const SizedBox(height: 24),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
              icon: Icon(Icons.home_outlined, color: cs.primary),
              label: Text('Back to Dashboard', style: TextStyle(color: cs.primary)),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: cs.primary),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ]),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _StatCard({required this.icon, required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: c.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.divider),
        ),
        child: Column(children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: color)),
          Text(label, style: TextStyle(fontSize: 11, color: c.textSecondary), textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final int index;
  final String questionLabel;
  final String questionText;
  final String type;
  final List? choices;
  final dynamic userAnswer; 
  final String correctAnswer;
  final String explanation;
  final bool isCorrect;
  final bool isPartial;
  final bool isMcq;

  const _ReviewCard({
    required this.index, required this.questionLabel, required this.questionText,
    required this.type, this.choices, this.userAnswer, required this.correctAnswer,
    required this.explanation, required this.isCorrect, required this.isPartial, required this.isMcq,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    Color statusColor = Colors.red;
    String statusText = 'Incorrect';
    IconData statusIcon = Icons.cancel;
    
    final skipped = userAnswer == null || userAnswer.toString().trim().isEmpty;

    if (skipped) {
      statusColor = c.textSecondary;
      statusText = 'Skipped';
      statusIcon = Icons.remove_circle_outline;
    } else if (isCorrect) {
      statusColor = Colors.green;
      statusText = isMcq ? 'Correct' : 'Nailed it (1.0)';
      statusIcon = Icons.check_circle;
    } else if (isPartial) {
      statusColor = Colors.orange;
      statusText = 'Partial (0.5)';
      statusIcon = Icons.thumbs_up_down;
    } else if (!isMcq) {
      statusText = 'Missed it (0.0)';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: skipped ? c.divider : statusColor.withOpacity(0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: skipped ? c.surface : statusColor.withOpacity(isDark ? 0.15 : 0.06),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                    color: AppColors.of(context).cardBg == c.cardBg
                        ? Theme.of(context).colorScheme.primary
                        : Colors.indigo,
                    borderRadius: BorderRadius.circular(5)),
                child: Text(questionLabel,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
              ),
              const Spacer(),
              Icon(statusIcon, color: statusColor, size: 20),
              const SizedBox(width: 4),
              Text(
                statusText,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: statusColor),
              ),
            ]),
          ),

          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(questionText, style: TextStyle(fontSize: 13, height: 1.5, color: c.textPrimary)),
                const SizedBox(height: 10),

                if (isMcq && choices != null)
                  ...List.generate(choices!.length, (i) {
                    final optLabel = String.fromCharCode(65 + i);
                    final optText = choices![i].toString();
                    final isUserChoice = userAnswer == optText;
                    final isCorrectChoice = correctAnswer == optText;

                    Color bg, border;
                    if (isCorrectChoice) {
                      bg = Colors.green.withOpacity(isDark ? 0.2 : 0.08);
                      border = Colors.green.withOpacity(0.5);
                    } else if (isUserChoice) {
                      bg = Colors.red.withOpacity(isDark ? 0.2 : 0.08);
                      border = Colors.red.withOpacity(0.5);
                    } else {
                      bg = c.surface;
                      border = c.divider;
                    }

                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: border)),
                      child: Row(children: [
                        Text('$optLabel. ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: c.textPrimary)),
                        Expanded(child: Text(optText, style: TextStyle(fontSize: 13, color: c.textPrimary))),
                        if (isCorrectChoice) const Icon(Icons.check_circle, color: Colors.green, size: 16),
                        if (isUserChoice && !isCorrectChoice) const Icon(Icons.cancel, color: Colors.red, size: 16),
                      ]),
                    );
                  }),

                if (!isMcq) ...[
                  if (userAnswer != null && userAnswer.toString().trim().isNotEmpty) ...[
                    Text('Your answer:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: c.textSecondary)),
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(isDark ? 0.15 : 0.06),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blue.withOpacity(0.4)),
                      ),
                      child: Text(userAnswer.toString(), style: TextStyle(fontSize: 13, height: 1.4, color: c.textPrimary)),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (correctAnswer.isNotEmpty) ...[
                    Text('Marking Guide:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: c.textSecondary)),
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.teal.withOpacity(isDark ? 0.15 : 0.06),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.teal.withOpacity(0.4)),
                      ),
                      child: Text(correctAnswer, style: TextStyle(fontSize: 13, height: 1.4, color: c.textPrimary)),
                    ),
                  ],
                ],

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
          ),
        ],
      ),
    );
  }
}
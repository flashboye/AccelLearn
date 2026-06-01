// lib/services/stats_service.dart
//
// ─────────────────────────────────────────────────────────────────────────────
// WHAT THIS SERVICE DOES:
//
// Manages user streaks, points and syncs them between Hive (local) and
// Supabase (cloud). Called from HomeScreen on load and after quiz completion.
//
// STREAK LOGIC:
//   - Each day the user opens the app → streak +1
//   - If they miss a day → streak resets to 1
//   - Last active date is stored to detect missed days
//
// POINTS LOGIC:
//   - Daily login      → +5 pts
//   - Quiz completed   → Exactly the raw points earned (MCQ = 3, Theory = 1)
//   - Save a favorite  → +2 pts
//
// FIX: streak is now always seeded from Supabase before any calculation,
// so switching accounts on the same device never bleeds one user's streak
// into another user's session.
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StatsService {
  static const _hiveBox = 'statsBox';

  final SupabaseClient _sb;

  StatsService(this._sb);

  // ─────────────────────────────────────────────
  // LOAD STATS
  // Returns current stats from Hive (fast) then
  // syncs with Supabase in the background.
  // ─────────────────────────────────────────────

  Future<UserStats> loadStats(String userId) async {
    final box = await Hive.openBox(_hiveBox);

    // Load from Hive first for instant display
    final local = UserStats(
      streakDays: box.get('streak_days', defaultValue: 0) as int,
      totalPoints: box.get('total_points', defaultValue: 0) as int,
      quizzesTaken: box.get('quizzes_taken', defaultValue: 0) as int,
      averageScore:
          (box.get('average_score', defaultValue: 0.0) as num).toDouble(),
      lastActiveDate: box.get('last_active_date') as String?,
    );

    // Sync from Supabase in background
    _syncFromSupabase(userId, box)
        .catchError((e) => debugPrint("Stats sync error: $e"));

    return local;
  }

  // ─────────────────────────────────────────────
  // SYNC FROM SUPABASE → HIVE
  // ─────────────────────────────────────────────

  Future<void> _syncFromSupabase(String userId, Box box) async {
    try {
      final resp = await _sb
          .from('user_stats')
          .select()
          .eq('user_id', userId)
          .maybeSingle();

      if (resp != null) {
        await box.putAll({
          'streak_days': resp['streak_days'] ?? 0,
          'total_points': resp['total_points'] ?? 0,
          'quizzes_taken': resp['quizzes_taken'] ?? 0,
          'average_score':
              (resp['average_score'] as num?)?.toDouble() ?? 0.0,
          'last_active_date': resp['last_active_date'],
          // FIX: store which user these stats belong to
          'stats_user_id': userId,
        });
      }
    } catch (e) {
      debugPrint("Supabase stats sync error: $e");
    }
  }

  // ─────────────────────────────────────────────
  // RECORD DAILY LOGIN
  //
  // FIX: Always fetches from Supabase first so the streak
  // is always the correct value for THIS user, regardless
  // of which account was previously on this device.
  // ─────────────────────────────────────────────

  Future<UserStats> recordDailyLogin(String userId) async {
    final box = await Hive.openBox(_hiveBox);

    // ── FIX: detect account switch and wipe local cache ──
    final cachedUserId = box.get('stats_user_id') as String?;
    if (cachedUserId != null && cachedUserId != userId) {
      // Different user on this device — clear all local stats
      await box.deleteAll([
        'streak_days',
        'total_points',
        'quizzes_taken',
        'average_score',
        'last_active_date',
        'stats_user_id',
      ]);
      debugPrint('StatsService: account switched, cleared local stats cache');
    }

    // ── FIX: always pull this user's stats from Supabase first ──
    try {
      final remote = await _sb
          .from('user_stats')
          .select()
          .eq('user_id', userId)
          .maybeSingle();

      if (remote != null) {
        await box.putAll({
          'streak_days': remote['streak_days'] ?? 0,
          'total_points': remote['total_points'] ?? 0,
          'quizzes_taken': remote['quizzes_taken'] ?? 0,
          'average_score':
              (remote['average_score'] as num?)?.toDouble() ?? 0.0,
          'last_active_date': remote['last_active_date'],
          'stats_user_id': userId,
        });
      }
    } catch (e) {
      debugPrint('StatsService: could not fetch remote stats: $e');
    }

    // ── Now calculate streak using the correct (Supabase-seeded) values ──
    final today = _todayString();
    final lastActive = box.get('last_active_date') as String?;

    int streak = box.get('streak_days', defaultValue: 0) as int;
    int points = box.get('total_points', defaultValue: 0) as int;
    int quizzesTaken = box.get('quizzes_taken', defaultValue: 0) as int;
    double averageScore =
        (box.get('average_score', defaultValue: 0.0) as num).toDouble();

    bool awardedToday = false;

    if (lastActive == null) {
      // First time ever for this user
      streak = 1;
      points += 5;
      awardedToday = true;
    } else {
      // FIX: Parse both dates and compare as DateTime to avoid format
      // mismatches (Supabase may return "2026-04-10T00:00:00" while
      // _todayString() returns "2026-04-10"). String equality would fail
      // and the streak would reset to 1 on every app open.
      final lastDate = DateTime.tryParse(lastActive);
      final todayDate = DateTime.tryParse(today);

      if (lastDate != null && todayDate != null) {
        // Normalize both to date-only (strip time component)
        final lastDay = DateTime(lastDate.year, lastDate.month, lastDate.day);
        final todayDay = DateTime(todayDate.year, todayDate.month, todayDate.day);
        final diff = todayDay.difference(lastDay).inDays;

        if (diff == 0) {
          // Same day — already logged in today, no change
          awardedToday = false;
        } else if (diff == 1) {
          // Consecutive day — increment streak
          streak++;
          points += 5;
          awardedToday = true;
        } else if (diff > 1) {
          // Missed one or more days — reset streak to 1
          streak = 1;
          points += 5;
          awardedToday = true;
        }
        // diff < 0 means clock went backwards — ignore silently
      }
    }

    // Save to Hive
    await box.putAll({
      'streak_days': streak,
      'total_points': points,
      'quizzes_taken': quizzesTaken,
      'average_score': averageScore,
      'last_active_date': today,
      'stats_user_id': userId, // FIX: always stamp user id
    });

    // Sync to Supabase
    _upsertSupabaseStats(
      userId: userId,
      streakDays: streak,
      totalPoints: points,
      quizzesTaken: quizzesTaken,
      averageScore: averageScore,
      lastActiveDate: today,
    ).catchError((e) => debugPrint("Stats upsert error: $e"));

    // Send daily login notification only on first login of the day
    if (awardedToday) {
      _createNotification(
        userId: userId,
        title: '🔥 Day $streak streak!',
        body: streak == 1
            ? 'Welcome back! You earned 5 points for logging in today.'
            : 'Amazing! $streak days in a row. Keep it up! +5 points',
        type: 'daily_reminder',
      ).catchError((e) => debugPrint("Notification error: $e"));
    }

    return UserStats(
      streakDays: streak,
      totalPoints: points,
      quizzesTaken: quizzesTaken,
      averageScore: averageScore,
      lastActiveDate: today,
    );
  }

  // ─────────────────────────────────────────────
  // RECORD QUIZ COMPLETION
  // ✅ UPDATED: Now receives the raw points earned (e.g. 17.5 pts) 
  // instead of calculating massive flat bonuses from a percentage.
  // ─────────────────────────────────────────────

  Future<UserStats> recordQuizCompletion({
    required String userId,
    required double scorePercent,
    required double earnedPoints, // ✅ New parameter for scalable points
    required String courseCode,
  }) async {
    final box = await Hive.openBox(_hiveBox);

    int points = box.get('total_points', defaultValue: 0) as int;
    int quizzesTaken = box.get('quizzes_taken', defaultValue: 0) as int;
    double currentAvg =
        (box.get('average_score', defaultValue: 0.0) as num).toDouble();
    int streak = box.get('streak_days', defaultValue: 0) as int;
    final lastActive = box.get('last_active_date') as String?;

    // ✅ Add the exact raw points earned from the quiz directly to their lifetime total.
    // We round to an integer because `total_points` is an `int` in the database.
    points += earnedPoints.round(); 
    
    quizzesTaken++;

    // Recalculate running average
    final newAvg = quizzesTaken == 1
        ? scorePercent
        : ((currentAvg * (quizzesTaken - 1)) + scorePercent) / quizzesTaken;

    final roundedAvg = double.parse(newAvg.toStringAsFixed(1));

    // Save to Hive
    await box.putAll({
      'total_points': points,
      'quizzes_taken': quizzesTaken,
      'average_score': roundedAvg,
      'stats_user_id': userId,
    });

    // Sync to Supabase
    await _upsertSupabaseStats(
      userId: userId,
      streakDays: streak,
      totalPoints: points,
      quizzesTaken: quizzesTaken,
      averageScore: roundedAvg,
      lastActiveDate: lastActive ?? _todayString(),
    );

    // ✅ Generate Notification showing points earned
    final formattedEarned = earnedPoints == earnedPoints.truncateToDouble() 
        ? earnedPoints.toInt().toString() 
        : earnedPoints.toString();

    final notifBody = scorePercent == 100
        ? '🏆 Flawless! $courseCode quiz complete! Score: 100%. +$formattedEarned pts earned.'
        : '$courseCode quiz complete! Score: ${scorePercent.toStringAsFixed(1)}%. +$formattedEarned pts earned.';

    await _createNotification(
      userId: userId,
      title: '📝 Quiz Completed',
      body: notifBody,
      type: 'quiz_milestone',
    );

    // Return updated stats so HomeScreen can refresh immediately
    return UserStats(
      streakDays: streak,
      totalPoints: points,
      quizzesTaken: quizzesTaken,
      averageScore: roundedAvg,
      lastActiveDate: lastActive ?? _todayString(),
    );
  }

  // ─────────────────────────────────────────────
  // AWARD POINTS (generic — for favorites etc)
  // ─────────────────────────────────────────────

  Future<void> awardPoints({
    required String userId,
    required int points,
    required String reason,
  }) async {
    final box = await Hive.openBox(_hiveBox);

    int current = box.get('total_points', defaultValue: 0) as int;
    int streak = box.get('streak_days', defaultValue: 0) as int;
    int quizzesTaken = box.get('quizzes_taken', defaultValue: 0) as int;
    double averageScore =
        (box.get('average_score', defaultValue: 0.0) as num).toDouble();
    final lastActive = box.get('last_active_date') as String?;

    current += points;
    await box.put('total_points', current);

    await _upsertSupabaseStats(
      userId: userId,
      streakDays: streak,
      totalPoints: current,
      quizzesTaken: quizzesTaken,
      averageScore: averageScore,
      lastActiveDate: lastActive ?? _todayString(),
    );
  }

  // ─────────────────────────────────────────────
  // FETCH UNREAD NOTIFICATION COUNT
  // ─────────────────────────────────────────────

  Future<int> getUnreadCount(String userId) async {
    try {
      final resp = await _sb
          .from('notifications')
          .select('id')
          .eq('user_id', userId)
          .eq('is_read', false);

      return (resp as List).length;
    } catch (e) {
      return 0;
    }
  }

  // ─────────────────────────────────────────────
  // CHECK PREMIUM EXPIRY
  // Creates a reminder notification if expiring in ≤ 3 days
  // ─────────────────────────────────────────────

  Future<void> checkPremiumExpiry({
    required String userId,
    required DateTime? premiumExpiresAt,
  }) async {
    if (premiumExpiresAt == null) return;

    final daysLeft = premiumExpiresAt.difference(DateTime.now()).inDays;

    if (daysLeft <= 3 && daysLeft >= 0) {
      await _createNotification(
        userId: userId,
        title: '⚠️ Premium Expiring Soon',
        body: daysLeft == 0
            ? 'Your Premium subscription expires today! Renew now to keep access.'
            : 'Your Premium subscription expires in $daysLeft day(s). Tap to renew.',
        type: 'premium_expiry',
      );
    }
  }

  // ─────────────────────────────────────────────
  // PRIVATE HELPERS
  // ─────────────────────────────────────────────

  String _todayString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  Future<void> _upsertSupabaseStats({
    required String userId,
    required int streakDays,
    required int totalPoints,
    required int quizzesTaken,
    required double averageScore,
    required String lastActiveDate,
  }) async {
    try {
      await _sb.from('user_stats').upsert({
        'user_id': userId,
        'streak_days': streakDays,
        'total_points': totalPoints,
        'quizzes_taken': quizzesTaken,
        'average_score': averageScore,
        'last_active_date': lastActiveDate,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      debugPrint("Supabase stats upsert error: $e");
    }
  }

  Future<void> _createNotification({
    required String userId,
    required String title,
    required String body,
    required String type,
  }) async {
    try {
      await _sb.from('notifications').insert({
        'user_id': userId,
        'title': title,
        'body': body,
        'type': type,
        'is_read': false,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      debugPrint("Create notification error: $e");
    }
  }
}

// ─────────────────────────────────────────────
// USER STATS MODEL
// ─────────────────────────────────────────────

class UserStats {
  final int streakDays;
  final int totalPoints;
  final int quizzesTaken;
  final double averageScore;
  final String? lastActiveDate;

  const UserStats({
    required this.streakDays,
    required this.totalPoints,
    required this.quizzesTaken,
    required this.averageScore,
    this.lastActiveDate,
  });

  static const empty = UserStats(
    streakDays: 0,
    totalPoints: 0,
    quizzesTaken: 0,
    averageScore: 0,
  );
}
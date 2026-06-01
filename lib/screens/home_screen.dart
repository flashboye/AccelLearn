// lib/screens/home_screen.dart
import 'dart:async'; // ✅ Added for TimeoutExceptions
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:showcaseview/showcaseview.dart'; 
import 'package:permission_handler/permission_handler.dart';

import 'profile_screen.dart'; 
import 'settings_screen.dart';
import 'notifications_screen.dart';
import '../screens/qna.dart' as qna_router;
import 'courses_screen.dart';
import 'projects_screen.dart';
import 'premium_screen.dart'; 
import 'support_screen.dart'; 
import '../services/stats_service.dart';
import '../theme/app_colors.dart';
import 'quiz_filter_screen.dart';

import '../utils/error_handler.dart'; 
import '../services/notification_service.dart'; 

// ✅ ADDED: Import the Ad Banner Widget
import '../ad_banner_widget.dart';



// ─────────────────────────────────────────────────────────────────────────────
// ✅ WRAPPER: Required to initialize the Showcase feature
// ─────────────────────────────────────────────────────────────────────────────
class HomeScreen extends StatelessWidget {
  final String role;
  const HomeScreen({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    return ShowCaseWidget(
      builder: (context) => _HomeScreenContent(role: role),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// HOME SCREEN CONTENT
// ─────────────────────────────────────────────────────────────────────────────
class _HomeScreenContent extends StatefulWidget {
  final String role;
  const _HomeScreenContent({required this.role});

  @override
  State<_HomeScreenContent> createState() => _HomeScreenContentState();
}

class _HomeScreenContentState extends State<_HomeScreenContent> {
  int _selectedIndex = 0;

  String userId = "";
  String userName = "";
  String userEmail = "";
  String userRole = "";
  String userUniversity = "";
  String userDepartment = "";
  bool isPremium = false;
  DateTime? premiumExpiresAt;
  String? userAvatarId;

  UserStats _stats = UserStats.empty;
  int _unreadNotifications = 0;
  late final StatsService _statsService;
  final supabase = Supabase.instance.client;

  // KEYS FOR THE SPOTLIGHT TUTORIAL
  final GlobalKey _profileKey = GlobalKey();
  final GlobalKey _statsKey = GlobalKey();
  final GlobalKey _gridKey = GlobalKey();
  final GlobalKey _quizKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _statsService = StatsService(supabase);
    _requestAppPermissions(); 
    _loadUser();
  }

  // 🛡️ BULLETPROOFING: Wrapped in try/catch to prevent native OS permission crashes
  Future<void> _requestAppPermissions() async {
    try {
      await Permission.notification.request();
      await [
        Permission.storage,
        Permission.photos, 
      ].request();
    } catch (e) {
      debugPrint("Permission request failed silently: $e");
    }
  }

  Future<void> _loadUser({bool isRefresh = false}) async {
    final authUser = supabase.auth.currentUser;

    if (authUser == null) {
      return;
    }

    userId = authUser.id;
    
    // 🛡️ BULLETPROOFING: Protect against Firebase init crashes
    try {
      NotificationService.initialize(userId);
    } catch (e) {
      debugPrint("Notification init failed, continuing anyway: $e");
    }

    // 🛡️ BULLETPROOFING: Hive Corruption Shield
    late Box box;
    try {
      box = await Hive.openBox('userBox');
    } catch (e) {
      debugPrint("Hive corruption detected, wiping box: $e");
      await Hive.deleteBoxFromDisk('userBox');
      box = await Hive.openBox('userBox');
    }

    // ⚡ Fast Path: Instantly load cached UI from Hive first so the app doesn't hang
    userName = (box.get('name') ?? "").toString();
    userEmail = (box.get('email') ?? authUser.email ?? "").toString();
    userRole = (box.get('role') ?? widget.role).toString();
    userUniversity = (box.get('university') ?? "").toString();
    userDepartment = (box.get('department') ?? "").toString();
    isPremium = box.get('isPremium', defaultValue: false) == true;
    userAvatarId = box.get('avatar_id') as String?;

    // ⚡ IMMEDIATELY render the UI with cached data — no waiting for network
    if (mounted) setState(() {});

    final hasSeenHomeTutorial = box.get('hasSeenHomeTutorial', defaultValue: false) as bool;

    // 🌐 Slow Path: Try fetching fresh profile data from Supabase (silent background update)
    try {
      final resp = await supabase
          .from('users')
          .select('name,email,role,university,department,is_premium,premium_expires_at,avatar_id')
          .eq('id', userId)
          .maybeSingle()
          .timeout(const Duration(seconds: 5)); // ⏱️ Fast Fail Timeout

      if (resp != null) {
        userName = (resp['name'] ?? userName).toString();
        userEmail = (resp['email'] ?? userEmail).toString();
        userRole = (resp['role'] ?? userRole).toString();
        userUniversity = (resp['university'] ?? userUniversity).toString();
        userDepartment = (resp['department'] ?? userDepartment).toString();
        isPremium = resp['is_premium'] == true;
        premiumExpiresAt = resp['premium_expires_at'] != null
            ? DateTime.tryParse(resp['premium_expires_at'])
            : null;
        userAvatarId = resp['avatar_id'] as String?;

        await box.putAll({
          'name': userName,
          'email': userEmail,
          'role': userRole,
          'university': userUniversity,
          'department': userDepartment,
          'isPremium': isPremium,
          'avatar_id': userAvatarId,
        });
      }
    } catch (e) {
      debugPrint("HomeScreen profile fetch error: ${ErrorHandler.clean(e)}");
      if (isRefresh && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("${ErrorHandler.clean(e)} Loading from offline cache."),
          backgroundColor: Colors.orange.shade800,
        ));
      }
    }

    if (!hasSeenHomeTutorial && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startTutorial();
        box.put('hasSeenHomeTutorial', true);
      });
    }

    // 🌐 Try fetching Gamification Stats (with Fast Fail)
    if (userId.isNotEmpty) {
      try {
        final stats = await _statsService.recordDailyLogin(userId).timeout(const Duration(seconds: 5));
        final unread = await _statsService.getUnreadCount(userId).timeout(const Duration(seconds: 5));
        await _statsService.checkPremiumExpiry(
          userId: userId,
          premiumExpiresAt: premiumExpiresAt,
        ).timeout(const Duration(seconds: 5));
        
        if (mounted) {
          setState(() {
            _stats = stats;
            _unreadNotifications = unread;
          });
        }
      } catch (e) {
        debugPrint("HomeScreen stats fetch error: ${ErrorHandler.clean(e)}");
      }
    }
  }

  void _startTutorial() {
    List<GlobalKey> keys = [_profileKey, _statsKey, _gridKey];
    if (isPremium) {
      keys.add(_quizKey);
    }
    // 🛡️ BULLETPROOFING: Ensure the showcase context is still mounted
    if (mounted) {
      ShowCaseWidget.of(context).startShowCase(keys);
    }
  }

  Future<void> _reloadAvatarFromCache() async {
    try {
      final box = await Hive.openBox('userBox');
      final newAvatarId = box.get('avatar_id') as String?;
      final newName = (box.get('name') ?? userName).toString();
      if (mounted) {
        setState(() {
          userAvatarId = newAvatarId;
          userName = newName;
        });
      }
    } catch (e) {
      debugPrint("Avatar reload failed: $e");
    }
  }

  Future<void> _onQuizCompleted({
    required double scorePercent,
    required double earnedPoints,
    required String courseCode,
  }) async {
    if (userId.isEmpty) return;
    try {
      final updated = await _statsService.recordQuizCompletion(
        userId: userId,
        scorePercent: scorePercent,
        earnedPoints: earnedPoints, 
        courseCode: courseCode,
      ).timeout(const Duration(seconds: 5));
      
      final unread = await _statsService.getUnreadCount(userId).timeout(const Duration(seconds: 5));
      if (mounted) {
        setState(() {
          _stats = updated;
          _unreadNotifications = unread;
        });
      }
    } catch (e) {
       debugPrint("Failed to sync quiz points: ${ErrorHandler.clean(e)}");
    }
  }

  Color _getThemeColor() {
    switch (userUniversity.toLowerCase()) {
      case "unical":
      case "university of calabar":
        return const Color(0xFF4A148C);
      case "unicross":
      case "university of cross river state":
        return const Color(0xFF0D47A1);
      case "university of uyo":
      case "uu":
        return const Color(0xFFE65100);
      default:
        return const Color(0xFF0D47A1);
    }
  }

  void _openProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    if (mounted) {
      _reloadAvatarFromCache();
    }
  }

  void _openSettings() => Navigator.push(context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()));

  void _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => NotificationsScreen(userId: userId)),
    );
    try {
      final unread = await _statsService.getUnreadCount(userId).timeout(const Duration(seconds: 5));
      if (mounted) setState(() => _unreadNotifications = unread);
    } catch (e) {
      debugPrint("Notifications unread fetch error: $e");
    }
  }
  
  void _openPremiumUpgrade() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PremiumScreen()),
    );
  }

  Future<void> _logout() async {
    try {
      // Delete completely to prevent corruption on next user login
      await Hive.deleteBoxFromDisk('userBox');
      await Hive.deleteBoxFromDisk('statsBox');
      await supabase.auth.signOut().timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint("Logout error (likely offline): ${ErrorHandler.clean(e)}");
    } finally {
      if (mounted) Navigator.pushReplacementNamed(context, "/login");
    }
  }

  void _onCardTap(String title) {
    switch (title) {
      case "Q&A":
        setState(() => _selectedIndex = 3);
        break;
      case "Courses":
      case "Handouts":
        setState(() => _selectedIndex = 1);
        break;
      case "Projects":
        setState(() => _selectedIndex = 2);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = _getThemeColor();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roleLower = userRole.toLowerCase().trim();



    final List<Widget> studentPages = [
      _DashboardPage(
        userName: userName,
        userRole: userRole,
        userUniversity: userUniversity,
        isPremium: isPremium,
        stats: _stats,
        themeColor: themeColor,
        onCardTap: _onCardTap,
        onPremiumTap: _openPremiumUpgrade,
        onRefresh: () => _loadUser(isRefresh: true),
        statsKey: _statsKey, 
        gridKey: _gridKey,
        quizKey: _quizKey,
        onQuizTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => QuizFilterScreen(
              userId: userId,
              university: userUniversity,
              department: userDepartment,
              supabase: supabase,
              onQuizCompleted: _onQuizCompleted,
            ),
          ),
        ),
      ),
      CoursesScreen(role: "student", userId: userId, university: userUniversity, department: userDepartment),
      ProjectsScreen(role: "student", userId: userId, university: userUniversity, department: userDepartment),
      qna_router.QnaRouterScreen(
        isPremium: isPremium,
        role: "student",
        userId: userId,
        university: userUniversity,
        department: userDepartment,
        onQuizCompleted: _onQuizCompleted,
      ),
    ];

    final List<Widget> staffPages = [
      _DashboardPage(
        userName: userName,
        userRole: userRole,
        userUniversity: userUniversity,
        isPremium: true,
        stats: _stats,
        themeColor: themeColor,
        onCardTap: _onCardTap,
        onPremiumTap: _openPremiumUpgrade,
        onRefresh: () => _loadUser(isRefresh: true), 
        statsKey: _statsKey,
        gridKey: _gridKey,
        quizKey: _quizKey,
        onQuizTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => QuizFilterScreen(
              userId: userId,
              university: userUniversity,
              department: userDepartment,
              supabase: supabase,
              onQuizCompleted: _onQuizCompleted,
            ),
          ),
        ),
      ),
      CoursesScreen(role: "staff", userId: userId, university: userUniversity, department: userDepartment),
      ProjectsScreen(role: "staff", userId: userId, university: userUniversity, department: userDepartment),
      qna_router.QnaRouterScreen(
        isPremium: true,
        role: "staff",
        userId: userId,
        university: userUniversity,
        department: userDepartment,
        onQuizCompleted: _onQuizCompleted,
      ),
    ];

    // 🛡️ BULLETPROOFING: Protect against Index Out of Bounds if role hot-swaps
    final activePages = roleLower == "staff" ? staffPages : studentPages;
    final safeIndex = _selectedIndex < activePages.length ? _selectedIndex : 0;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const SupportScreen()),
          );
        },
        backgroundColor: themeColor,
        foregroundColor: Colors.white,
        elevation: 4,
        tooltip: "Help & Support",
        child: const Icon(Icons.support_agent_rounded, size: 28),
      ),

      appBar: safeIndex == 0
          ? AppBar(
              backgroundColor: isDark ? const Color(0xFF121824) : themeColor,
              foregroundColor: Colors.white,
              elevation: 0,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    roleLower == "staff" ? "Staff Dashboard" : "Student Dashboard",
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  if (userUniversity.isNotEmpty)
                    Text(userUniversity,
                        style: const TextStyle(fontSize: 11, color: Colors.white70),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
              actions: [
                Stack(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.notifications_outlined, color: Colors.white),
                      onPressed: _openNotifications,
                    ),
                    if (_unreadNotifications > 0)
                      Positioned(
                        right: 6,
                        top: 6,
                        child: Container(
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                            border: Border.all(color: themeColor, width: 1.5),
                          ),
                          child: Text(
                            _unreadNotifications > 9 ? '9+' : '$_unreadNotifications',
                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                  ],
                ),

                Showcase(
                  key: _profileKey,
                  title: 'Your Profile',
                  description: 'Tap here to manage your account, settings, and avatar.',
                  child: GestureDetector(
                    onTap: _openProfile,
                    child: Container(
                      margin: const EdgeInsets.only(right: 12),
                      child: userAvatarId != null
                          // 🛡️ Safe Avatar Rendering check
                          ? AvatarWidget(avatarId: userAvatarId, size: 34)
                          : CircleAvatar(
                              radius: 17,
                              backgroundColor: Colors.white24,
                              child: Text(
                                userName.isNotEmpty ? userName[0].toUpperCase() : "U",
                                style: const TextStyle(
                                    color: Colors.white, fontWeight: FontWeight.bold),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            )
          : null,

      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: themeColor),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () { Navigator.pop(context); _openProfile(); },
                    child: userAvatarId != null
                        ? AvatarWidget(avatarId: userAvatarId, size: 60)
                        : CircleAvatar(
                            radius: 30,
                            backgroundColor: Colors.white30,
                            child: Text(
                              userName.isNotEmpty ? userName[0].toUpperCase() : "U",
                              style: const TextStyle(color: Colors.white, fontSize: 24),
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(userName,
                            style: const TextStyle(
                                fontSize: 17,
                                color: Colors.white,
                                fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 2),
                        Text(userEmail,
                            style: const TextStyle(
                                fontSize: 12, color: Colors.white70),
                            overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 6),
                        if (isPremium)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF9A825),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.workspace_premium,
                                    color: Colors.black87, size: 12),
                                SizedBox(width: 3),
                                Text('Premium',
                                    style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black87)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            
            if (!isPremium)
              ListTile(
                leading: const Icon(Icons.workspace_premium, color: Color(0xFFF9A825)),
                title: const Text("Upgrade to Premium", style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () { 
                  Navigator.pop(context); 
                  _openPremiumUpgrade(); 
                },
              ),
            
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text("Profile"),
              onTap: () { Navigator.pop(context); _openProfile(); },
            ),
            ListTile(
              leading: const Icon(Icons.notifications_outlined),
              title: const Text("Notifications"),
              trailing: _unreadNotifications > 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(10)),
                      child: Text('$_unreadNotifications',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold)),
                    )
                  : null,
              onTap: () { Navigator.pop(context); _openNotifications(); },
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text("Settings"),
              onTap: () { Navigator.pop(context); _openSettings(); },
            ),
            ListTile(
              leading: const Icon(Icons.question_answer_outlined),
              title: const Text("Q&A"),
              onTap: () {
                Navigator.pop(context);
                setState(() => _selectedIndex = 3);
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text("Logout",
                  style: TextStyle(color: Colors.red)),
              onTap: _logout,
            ),
          ],
        ),
      ),

      body: IndexedStack(
        index: safeIndex,
        children: activePages,
      ),

      // ✅ ADDED: The Column wrapping your BottomNavBar and the new Ad Banner
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BottomNavigationBar(
            currentIndex: safeIndex,
            selectedItemColor: themeColor,
            unselectedItemColor: Colors.grey,
            onTap: (i) {
              if (i < activePages.length) setState(() => _selectedIndex = i);
            },
            type: BottomNavigationBarType.fixed,
            elevation: 12,
            items: roleLower == "staff"
                ? const [
                    BottomNavigationBarItem(
                        icon: Icon(Icons.home_outlined),
                        activeIcon: Icon(Icons.home),
                        label: "Home"),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.insert_drive_file_outlined),
                        activeIcon: Icon(Icons.insert_drive_file),
                        label: "Handouts"),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.work_outline),
                        activeIcon: Icon(Icons.work),
                        label: "Projects"),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.question_answer_outlined),
                        activeIcon: Icon(Icons.question_answer),
                        label: "Q&A"),
                  ]
                : const [
                    BottomNavigationBarItem(
                        icon: Icon(Icons.home_outlined),
                        activeIcon: Icon(Icons.home),
                        label: "Home"),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.book_outlined),
                        activeIcon: Icon(Icons.book),
                        label: "Courses"),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.work_outline),
                        activeIcon: Icon(Icons.work),
                        label: "Projects"),
                    BottomNavigationBarItem(
                        icon: Icon(Icons.question_answer_outlined),
                        activeIcon: Icon(Icons.question_answer),
                        label: "Q&A"),
                  ],
          ),
          
          // ✅ ADDED: Only show the Ad Banner if the user is NOT Premium
          if (!isPremium) const AdBannerWidget(),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// DASHBOARD PAGE
// ─────────────────────────────────────────────

class _DashboardPage extends StatelessWidget {
  final String userName;
  final String userRole;
  final String userUniversity;
  final bool isPremium;
  final UserStats stats;
  final Color themeColor;
  final void Function(String) onCardTap;
  final VoidCallback onQuizTap;
  final VoidCallback onPremiumTap; 
  final Future<void> Function() onRefresh; 
  
  final GlobalKey statsKey;
  final GlobalKey gridKey;
  final GlobalKey quizKey;

  const _DashboardPage({
    required this.userName,
    required this.userRole,
    required this.userUniversity,
    required this.isPremium,
    required this.stats,
    required this.themeColor,
    required this.onCardTap,
    required this.onQuizTap,
    required this.onPremiumTap, 
    required this.onRefresh,
    required this.statsKey,
    required this.gridKey,
    required this.quizKey,
  });

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _firstName() {
    if (userName.isEmpty) return 'there';
    return userName.split(' ').first;
  }

  @override
  Widget build(BuildContext context) {
    final isStaff = userRole.toLowerCase().trim() == 'staff';
    final c = AppColors.of(context);

    return RefreshIndicator(
      color: themeColor,
      onRefresh: onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(), 
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
               children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${_greeting()},',
                          style: TextStyle(
                              fontSize: 14, color: Colors.grey.shade600)),
                      Text(_firstName(),
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: c.textPrimary)),
                    ],
                  ),
                ),
                if (isPremium)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFFF9A825), Color(0xFFFFD54F)]),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.workspace_premium,
                            color: Colors.black87, size: 14),
                        SizedBox(width: 4),
                        Text('Premium',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.black87)),
                      ],
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 20),

            Showcase(
              key: statsKey,
              title: 'Track Your Progress',
              description: 'Log in daily to build your streak and earn points by taking quizzes.',
              child: Row(
                children: [
                  _StatTile(
                      icon: Icons.local_fire_department,
                      iconColor: Colors.deepOrange,
                      value: '${stats.streakDays}',
                      label: 'Day Streak'),
                  const SizedBox(width: 10),
                  _StatTile(
                      icon: Icons.star_rounded,
                      iconColor: const Color(0xFFF9A825),
                      value: '${stats.totalPoints}',
                      label: 'Points'),
                  const SizedBox(width: 10),
                  _StatTile(
                      icon: Icons.quiz_outlined,
                      iconColor: Colors.green,
                      value: '${stats.quizzesTaken}',
                      label: 'Quizzes'),
                  const SizedBox(width: 10),
                  _StatTile(
                      icon: Icons.trending_up,
                      iconColor: const Color(0xFF0D47A1),
                      value: '${stats.averageScore.toStringAsFixed(0)}%',
                      label: 'Avg Score'),
                ],
              ),
            ),

            const SizedBox(height: 24),

            if (isPremium) ...[
              Showcase(
                key: quizKey,
                title: 'Test Your Knowledge',
                description: 'Take timed quizzes to prepare for your exams.',
                child: GestureDetector(
                  onTap: onQuizTap,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [themeColor, themeColor.withOpacity(0.75)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                            color: themeColor.withOpacity(0.35),
                            blurRadius: 16,
                            offset: const Offset(0, 6))
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(Icons.quiz,
                              color: Colors.white, size: 32),
                        ),
                        const SizedBox(width: 16),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Start a Quiz',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18)),
                              SizedBox(height: 4),
                              Text(
                                  'Test yourself on past questions\nand track your progress',
                                  style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                      height: 1.4)),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios,
                            color: Colors.white70, size: 18),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],

            Text(isStaff ? 'Quick Access' : 'Explore',
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: c.textPrimary)),
            const SizedBox(height: 12),

            Showcase(
              key: gridKey,
              title: 'Study Materials',
              description: 'Access your structured past questions, handouts, and research projects here.',
              child: GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.15,
                children: isStaff
                    ? [
                        _FeatureCard(
                            title: 'Q&A',
                            subtitle: 'Browse past questions',
                            icon: Icons.question_answer_outlined,
                            color: const Color(0xFFFF6F00),
                            onTap: () => onCardTap('Q&A')),
                        _FeatureCard(
                            title: 'Handouts',
                            subtitle: 'Course materials',
                            icon: Icons.insert_drive_file_outlined,
                            color: const Color(0xFF1565C0),
                            onTap: () => onCardTap('Handouts')),
                        _FeatureCard(
                            title: 'Projects',
                            subtitle: 'Research & projects',
                            icon: Icons.work_outline,
                            color: const Color(0xFF00695C),
                            onTap: () => onCardTap('Projects')),
                      ]
                    : [
                        _FeatureCard(
                            title: 'Past Questions',
                            subtitle: 'Browse & study',
                            icon: Icons.picture_as_pdf_outlined,
                            color: const Color(0xFF0D47A1),
                            onTap: () => onCardTap('Q&A')),
                        _FeatureCard(
                            title: 'Courses',
                            subtitle: 'Your course materials',
                            icon: Icons.book_outlined,
                            color: const Color(0xFF283593),
                            onTap: () => onCardTap('Courses')),
                        _FeatureCard(
                            title: 'Projects',
                            subtitle: 'Research & materials',
                            icon: Icons.work_outline,
                            color: const Color(0xFFE65100),
                            onTap: () => onCardTap('Projects')),
                        if (!isPremium)
                          _FeatureCard(
                              title: 'Go Premium',
                              subtitle: 'Unlock answers & quiz',
                              icon: Icons.workspace_premium,
                              color: const Color(0xFFF9A825),
                              onTap: onPremiumTap), 
                      ],
              ),
            ),

            const SizedBox(height: 24),

            if (stats.streakDays > 0)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.deepOrange.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: Colors.deepOrange.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    const Text('🔥', style: TextStyle(fontSize: 28)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stats.streakDays == 1
                                ? "You're on a 1-day streak!"
                                : '${stats.streakDays}-day streak! Keep it going!',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: c.textPrimary),
                          ),
                          Text(
                              'Come back tomorrow to keep your streak alive',
                              style: TextStyle(
                                  fontSize: 12, color: c.textSecondary)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  const _StatTile(
      {required this.icon,
      required this.iconColor,
      required this.value,
      required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.of(context).cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.of(context).divider),
        ),
        child: Column(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(height: 5),
            Text(value,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: AppColors.of(context).textPrimary)),
            Text(label,
                style: TextStyle(
                    fontSize: 9,
                    color: AppColors.of(context).textSecondary),
                textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _FeatureCard(
      {required this.title,
      required this.subtitle,
      required this.icon,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: color.withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const Spacer(),
            Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14)),
            const SizedBox(height: 2),
            Text(subtitle,
                style: const TextStyle(
                    color: Colors.white70, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
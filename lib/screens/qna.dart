// lib/screens/qna.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Child screens
import 'qna_upload.dart';
import 'qna_admin.dart';
import 'qna_view.dart';

/// QnA router that shows different tabs depending on role:
/// - staff: Upload + Browse
/// - admin: Pending + Browse
/// - student: Browse only
///
/// NOTE: No Scaffold/AppBar here to avoid duplicate headers when embedded
/// inside HomeScreen (IndexedStack).
class QnaRouterScreen extends StatefulWidget {
  final bool isPremium;
  final String role; // 'staff' | 'admin' | 'student'
  final String userId;
  final String? university;
  final String? department;

  // ✅ FIX: Updated callback to include earnedPoints for the StatsService
  final Future<void> Function({
    required double scorePercent,
    required double earnedPoints,
    required String courseCode,
  })? onQuizCompleted;

  const QnaRouterScreen({
    super.key,
    required this.isPremium,
    required this.role,
    required this.userId,
    this.university,
    this.department,
    this.onQuizCompleted, 
  });

  @override
  State<QnaRouterScreen> createState() => _QnaRouterScreenState();
}

class _QnaRouterScreenState extends State<QnaRouterScreen>
    with AutomaticKeepAliveClientMixin {
  int _currentIndex = 0;
  late final SupabaseClient supabase;

  @override
  void initState() {
    super.initState();
    supabase = Supabase.instance.client;
  }

  @override
  bool get wantKeepAlive => true;

  List<_TabItem> _tabsForRole() {
    final role = widget.role.toLowerCase().trim();
    final tabs = <_TabItem>[];

    if (role == 'staff') {
      tabs.add(
        _TabItem(
          title: 'Upload',
          icon: Icons.upload_file,
          widget: QnaUploadScreen(supabase: supabase, userId: widget.userId),
        ),
      );
      tabs.add(
        _TabItem(
          title: 'Browse',
          icon: Icons.search,
          widget: QnaViewScreen(
            isPremium: widget.isPremium,
            supabase: supabase,
            university: widget.university,
            department: widget.department,
            onQuizCompleted: widget.onQuizCompleted,
          ),
        ),
      );
    } else if (role == 'admin') {
      tabs.add(
        _TabItem(
          title: 'Pending',
          icon: Icons.pending_actions,
          widget: QnaAdminScreen(supabase: supabase),
        ),
      );
      tabs.add(
        _TabItem(
          title: 'Browse',
          icon: Icons.search,
          widget: QnaViewScreen(
            isPremium: widget.isPremium,
            supabase: supabase,
            university: widget.university,
            department: widget.department,
            onQuizCompleted: widget.onQuizCompleted,
          ),
        ),
      );
    } else {
      // student (or default)
      tabs.add(
        _TabItem(
          title: 'Browse',
          icon: Icons.search,
          widget: QnaViewScreen(
            isPremium: widget.isPremium,
            supabase: supabase,
            university: widget.university,
            department: widget.department,
            onQuizCompleted: widget.onQuizCompleted,
          ),
        ),
      );
    }

    return tabs;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final tabs = _tabsForRole();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: SafeArea(
        top: true,
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 8),

            Expanded(
              child: IndexedStack(
                index: _currentIndex.clamp(0, tabs.length - 1),
                children: tabs.map((t) => t.widget).toList(),
              ),
            ),

            if (tabs.length > 1)
              Material(
                elevation: 10,
                child: BottomNavigationBar(
                  currentIndex: _currentIndex,
                  selectedItemColor: const Color(0xFF008080),
                  unselectedItemColor: Colors.grey,
                  type: BottomNavigationBarType.fixed,
                  items: tabs
                      .map(
                        (t) => BottomNavigationBarItem(
                          icon: Icon(t.icon),
                          label: t.title == 'Browse' ? 'Browse' : t.title,
                        ),
                      )
                      .toList(),
                  onTap: (i) => setState(() => _currentIndex = i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TabItem {
  final String title;
  final IconData icon;
  final Widget widget;
  _TabItem({required this.title, required this.icon, required this.widget});
}
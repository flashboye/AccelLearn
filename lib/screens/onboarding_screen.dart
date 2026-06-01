// lib/screens/onboarding_screen.dart
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../theme/app_colors.dart';
import 'login_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    final box = await Hive.openBox('userBox');
    await box.put('hasSeenOnboarding', true);

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  void _nextPage() {
    if (_currentPage < 2) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    } else {
      _finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: c.pageBg,
      body: SafeArea(
        child: Column(
          children: [
            // ── Skip Button ──
            Align(
              alignment: Alignment.topRight,
              child: TextButton(
                onPressed: _finishOnboarding,
                child: Text(
                  "Skip",
                  style: TextStyle(
                      color: c.textSecondary, fontWeight: FontWeight.w600),
                ),
              ),
            ),

            // ── Swipeable Pages ──
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _currentPage = index),
                children: [
                  _OnboardingPage(
                    title: "Track Your Progress",
                    description:
                        "Watch your streak grow and earn points as you study every day.",
                    mockWidget: const _MockStatsRow(),
                    arrowAlignment: Alignment.topCenter,
                    c: c,
                    cs: cs,
                  ),
                  _OnboardingPage(
                    title: "Everything You Need",
                    description:
                        "Access structured past questions, handouts, and project materials instantly.",
                    mockWidget: const _MockFeatureGrid(),
                    arrowAlignment: Alignment.bottomCenter,
                    c: c,
                    cs: cs,
                  ),
                  _OnboardingPage(
                    title: "Test Your Knowledge",
                    description:
                        "Take timed quizzes on past questions to ensure you are exam-ready.",
                    mockWidget: const _MockQuizBanner(),
                    arrowAlignment: Alignment.centerRight,
                    c: c,
                    cs: cs,
                  ),
                ],
              ),
            ),

            // ── Bottom Controls ──
            Padding(
              padding: const EdgeInsets.all(32.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Dot Indicators
                  Row(
                    children: List.generate(
                      3,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.only(right: 8),
                        height: 8,
                        width: _currentPage == index ? 24 : 8,
                        decoration: BoxDecoration(
                          color: _currentPage == index ? cs.primary : c.divider,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),

                  // Next / Get Started Button
                  ElevatedButton(
                    onPressed: _nextPage,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: cs.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                      elevation: 0,
                    ),
                    child: Text(
                      _currentPage == 2 ? "Get Started" : "Next",
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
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

// ─────────────────────────────────────────────
// PAGE LAYOUT TEMPLATE
// ─────────────────────────────────────────────

class _OnboardingPage extends StatelessWidget {
  final String title;
  final String description;
  final Widget mockWidget;
  final Alignment arrowAlignment;
  final AppColors c;
  final ColorScheme cs;

  const _OnboardingPage({
    required this.title,
    required this.description,
    required this.mockWidget,
    required this.arrowAlignment,
    required this.c,
    required this.cs,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // The visual mockup with a pointing arrow
          SizedBox(
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                mockWidget,
                Align(
                  alignment: arrowAlignment,
                  child: const _BouncingArrow(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 48),

          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: c.textPrimary,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 16),

          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              color: c.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// THE ANIMATED ARROW
// ─────────────────────────────────────────────

class _BouncingArrow extends StatefulWidget {
  const _BouncingArrow();

  @override
  State<_BouncingArrow> createState() => _BouncingArrowState();
}

class _BouncingArrowState extends State<_BouncingArrow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);

    _animation = Tween<double>(begin: -8, end: 8).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _animation.value),
          child: child,
        );
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.4),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: const Icon(Icons.arrow_downward_rounded,
            color: Colors.white, size: 24),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// MOCK UI COMPONENTS (Mimics HomeScreen)
// ─────────────────────────────────────────────

class _MockStatsRow extends StatelessWidget {
  const _MockStatsRow();

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildStatBox(Icons.local_fire_department, Colors.deepOrange, "12", "Streak", c),
        const SizedBox(width: 12),
        _buildStatBox(Icons.star_rounded, const Color(0xFFF9A825), "450", "Points", c),
        const SizedBox(width: 12),
        _buildStatBox(Icons.quiz_outlined, Colors.green, "8", "Quizzes", c),
      ],
    );
  }

  Widget _buildStatBox(IconData icon, Color color, String val, String label, AppColors c) {
    return Container(
      width: 75,
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.divider),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(val, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: c.textPrimary)),
          Text(label, style: TextStyle(fontSize: 10, color: c.textSecondary)),
        ],
      ),
    );
  }
}

class _MockFeatureGrid extends StatelessWidget {
  const _MockFeatureGrid();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildCard("Past Questions", Icons.picture_as_pdf_outlined, const Color(0xFF0D47A1)),
            const SizedBox(width: 12),
            _buildCard("Courses", Icons.book_outlined, const Color(0xFF283593)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildCard("Projects", Icons.work_outline, const Color(0xFFE65100)),
            const SizedBox(width: 12),
            _buildCard("Go Premium", Icons.workspace_premium, const Color(0xFFF9A825)),
          ],
        ),
      ],
    );
  }

  Widget _buildCard(String title, IconData icon, Color color) {
    return Container(
      width: 130,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(height: 16),
          Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
        ],
      ),
    );
  }
}

class _MockQuizBanner extends StatelessWidget {
  const _MockQuizBanner();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 280,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [cs.primary, cs.primary.withOpacity(0.75)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.quiz, color: Colors.white, size: 32),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Start a Quiz',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
                SizedBox(height: 4),
                Text('Test yourself on past questions',
                    style: TextStyle(color: Colors.white70, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
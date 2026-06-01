// lib/main.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

// ✅ Firebase Core Import 
import 'package:firebase_core/firebase_core.dart'; 
// ✅ ADDED: Firebase Messaging Import for Broadcasts
import 'package:firebase_messaging/firebase_messaging.dart'; 
import 'firebase_options.dart'; 

// ✅ ADDED: Google Mobile Ads Import
import 'package:google_mobile_ads/google_mobile_ads.dart';

// Theme
import 'theme/app_colors.dart';

// Providers
import 'providers/theme_provider.dart';

// Screens
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/home_screen.dart';
import 'screens/admin_dashboard.dart';
import 'screens/setup_department_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/update_password_screen.dart'; 
import 'screens/success_screen.dart';
import 'screens/onboarding_screen.dart'; 

// ✅ Global Navigation Key so we can route the user from anywhere
final GlobalKey<NavigatorState> globalNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ✅ INITIALIZE FIREBASE FOR PUSH NOTIFICATIONS
  await Firebase.initializeApp(
    // options: DefaultFirebaseOptions.currentPlatform, // Uncomment if using firebase_options.dart
  );

  // ✅ ADDED: Tune the phone into the Admin Broadcast channel!
  try {
    await FirebaseMessaging.instance.subscribeToTopic('all_users');
    debugPrint('✅ Subscribed to all_users broadcast topic');
  } catch (e) {
    debugPrint('⚠️ Could not subscribe to broadcast topic (normal on some emulators): $e');
  }

  // ✅ ADDED: Wake up Google AdMob
  await MobileAds.instance.initialize();

  await Hive.initFlutter();
  final box = await Hive.openBox('userBox');

  await Supabase.initialize(
    url: 'https://psapetbdajruzbqcytqm.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBzYXBldGJkYWpydXpicWN5dHFtIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTg5MTEyNjEsImV4cCI6MjA3NDQ4NzI2MX0.wZ_aVSMIekfmhebQMU0-AahFJFrQDuyuUSJKI8pWjms',
  );

  final isDark = box.get('darkMode', defaultValue: false);

  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(isDark),
      child: const MyApp(),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// LIGHT THEME
// ─────────────────────────────────────────────────────────────────────────────

ThemeData _buildLightTheme() {
  const seed = Colors.indigo;
  final cs = ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light);

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: cs,
    extensions: const [AppColors.light],

    scaffoldBackgroundColor: AppColors.light.pageBg,
    cardColor: AppColors.light.cardBg,

    appBarTheme: AppBarTheme(
      backgroundColor: cs.primary,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle: const TextStyle(
        fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white,
      ),
    ),

    dividerColor: AppColors.light.divider,
    dividerTheme: DividerThemeData(color: AppColors.light.divider, space: 1),

    cardTheme: CardThemeData(
      color: AppColors.light.cardBg,
      elevation: 2,
      shadowColor: Colors.black.withOpacity(0.08),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),

    listTileTheme: const ListTileThemeData(
      iconColor: Color(0xFF5A6478),
    ),

    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cs.primary : Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? cs.primary.withOpacity(0.5)
              : Colors.grey.shade300),
    ),

    textTheme: const TextTheme(
      bodyMedium: TextStyle(fontSize: 14, height: 1.4, color: Color(0xFF0D1424)),
      bodySmall: TextStyle(fontSize: 12, color: Color(0xFF5A6478)),
      titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF0D1424)),
      titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF0D1424)),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.light.inputFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.black.withOpacity(0.10)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.black.withOpacity(0.10)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: cs.primary, width: 1.6),
      ),
      hintStyle: const TextStyle(color: Color(0xFF9BA8BB)),
      labelStyle: const TextStyle(color: Color(0xFF5A6478)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: cs.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: cs.primary,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide(color: cs.primary.withOpacity(0.35)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),

    snackBarTheme: SnackBarThemeData(
      backgroundColor: Colors.black.withOpacity(0.9),
      contentTextStyle: const TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),

    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: cs.primary,
      unselectedItemColor: Colors.grey.shade400,
      elevation: 12,
      type: BottomNavigationBarType.fixed,
    ),

    drawerTheme: const DrawerThemeData(
      backgroundColor: Colors.white,
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// DARK THEME
// ─────────────────────────────────────────────────────────────────────────────

ThemeData _buildDarkTheme() {
  const seed = Colors.indigo;
  final cs = ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark);

  const bg = Color(0xFF0B0F14);
  const surface = Color(0xFF121824);

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: cs.copyWith(
      surface: surface,
      onSurface: Colors.white,
      surfaceContainerHighest: const Color(0xFF1E2A3B),
    ),
    extensions: const [AppColors.dark],

    scaffoldBackgroundColor: bg,
    cardColor: surface,

    appBarTheme: AppBarTheme(
      backgroundColor: surface,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
      systemOverlayStyle: SystemUiOverlayStyle.light,
      titleTextStyle: const TextStyle(
        fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white,
      ),
    ),

    dividerColor: const Color(0xFF1E2A3B),
    dividerTheme: const DividerThemeData(color: Color(0xFF1E2A3B), space: 1),

    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFF1E2A3B)),
      ),
    ),

    listTileTheme: ListTileThemeData(
      tileColor: Colors.transparent,
      iconColor: Colors.white.withOpacity(0.6),
      textColor: Colors.white,
    ),

    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? cs.primary : Colors.grey.shade600),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? cs.primary.withOpacity(0.45)
              : Colors.white.withOpacity(0.1)),
    ),

    textTheme: TextTheme(
      bodyMedium: const TextStyle(fontSize: 14, height: 1.4, color: Colors.white),
      bodySmall: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.6)),
      titleMedium: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
      titleLarge: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFF161E2C),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.10)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.white.withOpacity(0.10)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: cs.primary, width: 1.6),
      ),
      hintStyle: TextStyle(color: Colors.white.withOpacity(0.35)),
      labelStyle: TextStyle(color: Colors.white.withOpacity(0.70)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: cs.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: BorderSide(color: Colors.white.withOpacity(0.18)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),

    snackBarTheme: SnackBarThemeData(
      backgroundColor: surface,
      contentTextStyle: const TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),

    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: surface,
      selectedItemColor: cs.primary,
      unselectedItemColor: Colors.white.withOpacity(0.4),
      elevation: 0,
      type: BottomNavigationBarType.fixed,
    ),

    drawerTheme: DrawerThemeData(
      backgroundColor: surface,
    ),

    popupMenuTheme: PopupMenuThemeData(
      color: const Color(0xFF161E2C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.white.withOpacity(0.08)),
      ),
    ),

    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),

    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: cs.primary,
      foregroundColor: Colors.white,
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// APP 
// ─────────────────────────────────────────────────────────────────────────────

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final StreamSubscription<AuthState> _authSubscription;

  @override
  void initState() {
    super.initState();
    _setupGlobalAuthListener();
  }

  void _setupGlobalAuthListener() {
    final supabase = Supabase.instance.client;
    
    _authSubscription = supabase.auth.onAuthStateChange.listen((data) async {
      final AuthChangeEvent event = data.event;
      
      if (event == AuthChangeEvent.passwordRecovery) {
        globalNavigatorKey.currentState?.pushReplacementNamed('/update-password');
      } 
      // ✅ CATCH EMAIL VERIFICATION LOGINS
      else if (event == AuthChangeEvent.signedIn) {
        final box = await Hive.openBox('userBox');
        final locallyLoggedIn = box.get('loggedIn') ?? false;

        // If the app doesn't know we are logged in, it's a fresh verification link!
        if (!locallyLoggedIn) {
          
          // Wait 1.5 seconds. (This prevents a race condition in case the user 
          // was trying to log in manually on the LoginScreen at the exact same time).
          await Future.delayed(const Duration(milliseconds: 1500));
          final stillLoggedOut = !(box.get('loggedIn') ?? false);
          
          if (stillLoggedOut) {
            final user = data.session?.user;
            if (user != null) {
              // Extract the data we passed during signup
              final role = user.userMetadata?['role']?.toString() ?? 'student';
              final name = user.userMetadata?['name']?.toString() ?? 'User';
              final uni = user.userMetadata?['university']?.toString() ?? '';
              final abbr = user.userMetadata?['university_abbr']?.toString() ?? '';
              
              // Sync everything to Hive so RootScreen knows they are valid
              await box.putAll({
                'uid': user.id,
                'email': user.email,
                'name': name,
                'university': uni,
                'university_abbr': abbr,
                'role': role,
                'loggedIn': true,
              });

              // Route directly to the SuccessScreen!
              globalNavigatorKey.currentState?.pushReplacement(
                MaterialPageRoute(
                  builder: (_) => SuccessScreen(role: role, userId: user.id),
                ),
              );
            }
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final supabase = Supabase.instance.client;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AccelLearn',
      navigatorKey: globalNavigatorKey, 
      theme: _buildLightTheme(),
      darkTheme: _buildDarkTheme(),
      themeMode: themeProvider.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: const RootScreen(),
      routes: {
        "/settings": (_) => const SettingsScreen(),
        "/welcome": (_) => const LoginScreen(), 
        "/update-password": (_) => UpdatePasswordScreen(), 
      },
      onGenerateRoute: (settings) {
        switch (settings.name) {
          case "/login":
            return MaterialPageRoute(builder: (_) => const LoginScreen());
          case "/signup":
            return MaterialPageRoute(builder: (_) => const SignUpScreen());
          case "/home":
            final role = settings.arguments as String;
            return MaterialPageRoute(builder: (_) => HomeScreen(role: role));
          case "/admin":
            return MaterialPageRoute(
              builder: (_) => AdminDashboardScreen(supabase: supabase),
            );
        }
        return null;
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ROOT SCREEN 
// ─────────────────────────────────────────────────────────────────────────────

class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  String? _uid;
  String? _role;
  String? _department;

  final LocalAuthentication auth = LocalAuthentication();

  @override
  void initState() {
    super.initState();
    _checkLoginStatus();
  }

  Future<bool> _authenticate() async {
    try {
      if (!await auth.canCheckBiometrics) return false;
      return await auth.authenticate(
        localizedReason: 'Authenticate to continue',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> _checkLoginStatus() async {
    final box = await Hive.openBox('userBox');

    // ✅ Read the onboarding flag
    final hasSeenOnboarding = box.get('hasSeenOnboarding') ?? false;

    final loggedIn = box.get('loggedIn') ?? false;
    final biometricEnabled = box.get('biometricEnabled') ?? false;
    final autoLoginEnabled = box.get('autoLoginEnabled') ?? false;

    if (loggedIn) {
      _uid = box.get('uid');
      _role = box.get('role');
      _department = box.get('department');

      if (autoLoginEnabled && biometricEnabled) {
        final ok = await _authenticate();
        if (!ok) return _goToLogin();
      }
    }

    if (loggedIn && _uid != null) {
      if ((_department ?? "").isEmpty) {
        _goToSetup();
      } else {
        _goToHome();
      }
    } else {
      // ✅ Check if they need to see onboarding or just login
      if (!hasSeenOnboarding) {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const OnboardingScreen()),
          );
        }
      } else {
        _goToLogin();
      }
    }
  }

  void _goToHome() => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => HomeScreen(role: _role ?? "STUDENT")));

  void _goToSetup() => Navigator.pushReplacement(
      context,
      MaterialPageRoute(
          builder: (_) => SetupDepartmentScreen(userId: _uid!, role: _role ?? "STUDENT")));

  void _goToLogin() => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => const LoginScreen()));

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator(color: Colors.indigo)),
    );
  }
}
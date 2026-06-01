// lib/screens/login_screen.dart
//
// Merged WelcomeScreen + LoginScreen.
// WelcomeScreen can be deleted — this file replaces both.
// Route this screen to both "/login" and "/" (root).
//
// Behaviour:
//   - Shows logo + tagline hero at top
//   - Login form is always visible (no extra tap needed)
//   - If a returning user is detected in Hive, shows "Welcome back, Name 👋"
//     and pre-fills their email
//   - Sign Up is a prominent secondary button at the bottom
//   - Full dark mode support via AppColors + colorScheme

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'success_screen.dart';
import 'forgot_password_screen.dart';
import '../theme/app_colors.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final supabase = Supabase.instance.client;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _obscurePassword = true;

  // Returning user personalisation
  String _welcomeName = "";
  bool _isReturningUser = false;

  @override
  void initState() {
    super.initState();
    _loadSavedUser();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedUser() async {
    final box = await Hive.openBox('userBox');
    final name = box.get('name', defaultValue: "") as String;
    final email = box.get('email', defaultValue: "") as String;

    if (name.isNotEmpty) {
      setState(() {
        _welcomeName = name;
        _isReturningUser = true;
        // Pre-fill email for returning users
        if (email.isNotEmpty) _emailController.text = email;
      });
    }
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    setState(() => _isLoading = true);

    try {
      final hasConnection = await _hasInternet();
      if (!hasConnection) {
        _showSnack("No internet connection. Please try again.");
        return;
      }

      final response = await supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      final user = response.user;
      if (user == null) {
        _showSnack("Invalid login credentials.");
        return;
      }

      final profile = await supabase
          .from('users')
          .select('name, role, university, department, avatar_id')
          .eq('id', user.id)
          .maybeSingle();

      final role = profile?['role'] ?? 'student';
      final name = profile?['name'] ?? "User";
      final university = profile?['university'] ?? "";
      final department = profile?['department'] ?? "";
      final avatarId = profile?['avatar_id'] as String?;

      final box = await Hive.openBox('userBox');
      await box.putAll({
        'loggedIn': true,
        'uid': user.id,
        'email': email,
        'name': name,
        'role': role,
        'university': university,
        'department': department,
        'avatar_id': avatarId,
        'biometricEnabled': box.get('biometricEnabled') ?? false,
        'autoLoginEnabled': box.get('autoLoginEnabled') ?? false,
      });

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => SuccessScreen(role: role, userId: user.id),
          ),
        );
      }
    } on AuthException catch (e) {
      if (e.message.contains("Invalid login credentials")) {
        _showSnack("Incorrect email or password.");
      } else if (e.message.contains("Email not confirmed")) {
        _showSnack("Please verify your email first.");
      } else {
        _showSnack(e.message);
      }
    } catch (_) {
      _showSnack("Something went wrong. Please try again.");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<bool> _hasInternet() async {
    try {
      final result = await InternetAddress.lookup('example.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: c.pageBg,
      body: SafeArea(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: size.height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [

                    // ── TOP: Branding ──
                    Column(
                      children: [
                        const SizedBox(height: 48),

                        // Logo
                        Hero(
                          tag: 'app_logo',
                          child: Image.asset(
                            'assets/logo.png',
                            height: 110,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // App name
                        Text(
                          'AccelLearn',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: c.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // Tagline
                        Text(
                          'Your past questions, structured.',
                          style: TextStyle(
                            fontSize: 14,
                            color: c.textSecondary,
                          ),
                        ),

                        const SizedBox(height: 40),

                        // ── Welcome back banner (returning users only) ──
                        if (_isReturningUser)
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 20),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: cs.primary.withOpacity(
                                  isDark ? 0.12 : 0.07),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: cs.primary.withOpacity(0.25)),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.waving_hand_rounded,
                                    color: cs.primary, size: 20),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Welcome back, $_welcomeName!',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: cs.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),

                    // ── MIDDLE: Login form ──
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [

                        Text(
                          _isReturningUser ? 'Sign in to continue' : 'Sign in',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Email field
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: TextStyle(color: c.textPrimary),
                          decoration: _inputDeco(
                            label: 'Email',
                            icon: Icons.email_outlined,
                            c: c, cs: cs, isDark: isDark,
                          ),
                          validator: (v) => v == null || !v.contains('@')
                              ? 'Enter a valid email'
                              : null,
                        ),
                        const SizedBox(height: 14),

                        // Password field
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          style: TextStyle(color: c.textPrimary),
                          decoration: _inputDeco(
                            label: 'Password',
                            icon: Icons.lock_outline,
                            c: c, cs: cs, isDark: isDark,
                          ).copyWith(
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: c.textSecondary,
                                size: 20,
                              ),
                              onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword),
                            ),
                          ),
                          validator: (v) => v == null || v.length < 6
                              ? 'Password must be at least 6 characters'
                              : null,
                          onFieldSubmitted: (_) =>
                              _isLoading ? null : _signIn(),
                        ),
                        const SizedBox(height: 10),

                        // Forgot password link
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const ForgotPasswordScreen()),
                            ),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Text('Forgot password?',
                                style: TextStyle(
                                    color: cs.primary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Login button
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _signIn,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: cs.primary,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                              elevation: 0,
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 22, height: 22,
                                    child: CircularProgressIndicator(
                                        color: Colors.white, strokeWidth: 2),
                                  )
                                : const Text(
                                    'Login',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),

                    // ── BOTTOM: Sign up ──
                    Column(
                      children: [
                        const SizedBox(height: 32),

                        // Divider with "or"
                        Row(children: [
                          Expanded(child: Divider(color: c.divider)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text('or',
                                style: TextStyle(
                                    color: c.textHint, fontSize: 13)),
                          ),
                          Expanded(child: Divider(color: c.divider)),
                        ]),

                        const SizedBox(height: 20),

                        // Sign up button
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: OutlinedButton(
                            onPressed: () =>
                                Navigator.pushNamed(context, "/signup"),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: cs.primary, width: 1.5),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            child: Text(
                              'Create an account',
                              style: TextStyle(
                                color: cs.primary,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Footer
                        Text(
                          'AccelLearn • For students, by students',
                          style: TextStyle(
                              fontSize: 11, color: c.textHint),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco({
    required String label,
    required IconData icon,
    required AppColors c,
    required ColorScheme cs,
    required bool isDark,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: c.textSecondary, fontSize: 14),
      prefixIcon: Icon(icon, color: c.textSecondary, size: 20),
      filled: true,
      fillColor: isDark ? c.cardBg : Colors.grey.shade50,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
      contentPadding:
          const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
    );
  }
}
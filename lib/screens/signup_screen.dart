// lib/screens/signup_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'setup_department_screen.dart';
import 'success_screen.dart';
import '../theme/app_colors.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final SupabaseClient supabase = Supabase.instance.client;

  bool _isLoading = false;
  bool _obscurePassword = true;
  String _selectedRole = "student";
  
  // Controls whether we show the form or the success message
  bool _isVerificationEmailSent = false; 

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _universityController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  List<Map<String, dynamic>> _universities = [];

  @override
  void initState() {
    super.initState();
    _fetchUniversities();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _universityController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _fetchUniversities() async {
    try {
      final response =
          await supabase.from('universities').select('name, abbreviation');
      if (response != null) {
        setState(() {
          _universities = List<Map<String, dynamic>>.from(response);
        });
      }
    } catch (e) {
      debugPrint("Failed to fetch universities: $e");
    }
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final hasConnection = await _hasInternet();
      if (!hasConnection) {
        _showDialog("No Internet",
            "Please connect to the internet and try again.");
        return;
      }

      final email = _emailController.text.trim();
      final password = _passwordController.text;
      final name = _nameController.text.trim();
      final universityName = _universityController.text.trim();

      // Validate university
      Map<String, dynamic> universityRecord = {};
      if (_universities.isNotEmpty) {
        try {
          final found = _universities.firstWhere(
            (u) =>
                u['name'].toString().trim().toLowerCase() ==
                universityName.toLowerCase(),
            orElse: () => <String, dynamic>{},
          );
          if (found.isNotEmpty) universityRecord = Map.from(found);
        } catch (_) {}

        if (universityRecord.isEmpty) {
          _showDialog("Invalid University",
              "Please select a valid university from the suggestions.");
          return;
        }
      } else {
        if (universityName.isEmpty) {
          _showDialog(
              "Missing University", "Please enter your university.");
          return;
        }
      }

      final abbreviation = universityRecord['abbreviation'] ?? '';

      // Supabase sign up
      AuthResponse authResponse;
      try {
        authResponse = await supabase.auth.signUp(
          email: email,
          password: password,
          // Pack all the user details safely into the metadata
          data: {
            'name': name,
            'university': universityName,
            'university_abbr': abbreviation,
            'role': _selectedRole,
          },
          emailRedirectTo: 'accellearn://verify', 
        );
      } on AuthException catch (e) {
        _showDialog("Signup Error", _friendlyAuthMessage(e.message ?? ""));
        return;
      } catch (_) {
        _showDialog("Signup Error", "An unexpected error occurred.");
        return;
      }

      final user = authResponse.user;
      if (user == null) {
        _showDialog("Signup Error", "Failed to create account.");
        return;
      }

      // Check if Email Confirmation is required
      if (authResponse.session == null) {
        if (!mounted) return;
        setState(() => _isVerificationEmailSent = true);
        return; 
      }

      // Hive cache (Only runs if Email Confirmation happens to be disabled)
      final box = await Hive.openBox('userBox');
      await box.putAll({
        'uid': user.id,
        'name': name,
        'university': universityName,
        'university_abbr': abbreviation,
        'email': email,
        'role': _selectedRole,
        'loggedIn': true,
      });

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              SuccessScreen(role: _selectedRole, userId: user.id),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ✅ Smarter error handler that won't give false "Invalid email" messages
  String _friendlyAuthMessage(String raw) {
    debugPrint("SUPABASE ERROR: $raw"); // Always prints the real error to your console
    
    final s = raw.toLowerCase();
    if (s.contains("already") && s.contains("registered")) {
      return "This email is already registered.";
    }
    if (s.contains("duplicate")) return "Account already exists.";
    if (s.contains("password")) return "Password is too weak.";
    
    // Only trigger email format error if it actually says so
    if (s.contains("invalid email") || s.contains("format")) {
      return "Invalid email format."; 
    }
    
    // Catch missing Redirect URLs specifically
    if (s.contains("redirect") || s.contains("url") || s.contains("not allowed")) {
      return "Server config error: Redirect URL not allowed.";
    }
    
    // Fallback: show the exact error so you aren't left guessing
    return raw; 
  }

  Future<bool> _hasInternet() async {
    try {
      final result = await InternetAddress.lookup('example.com');
      return result.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  void _showDialog(String title, String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final size = MediaQuery.of(context).size;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: c.pageBg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          foregroundColor: c.textPrimary,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new, size: 18),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: size.height - MediaQuery.of(context).padding.top - kToolbarHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _isVerificationEmailSent 
                  ? _VerifyEmailView(
                      email: _emailController.text.trim(),
                      onBack: () => Navigator.pop(context),
                    )
                  : Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Hero(
                          tag: 'app_logo',
                          child: Image.asset('assets/logo.png',
                              height: 72, fit: BoxFit.contain),
                        ),
                      ),
                      const SizedBox(height: 20),

                      Text('Create account',
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: c.textPrimary)),
                      const SizedBox(height: 4),
                      Text('Join AccelLearn today',
                          style:
                              TextStyle(fontSize: 14, color: c.textSecondary)),
                      const SizedBox(height: 28),

                      TextFormField(
                        controller: _nameController,
                        style: TextStyle(color: c.textPrimary),
                        textCapitalization: TextCapitalization.words,
                        decoration: _inputDeco(
                          label: 'Full Name',
                          icon: Icons.person_outline,
                          c: c, cs: cs, isDark: isDark,
                        ),
                        validator: (v) =>
                            v == null || v.isEmpty ? 'Enter your name' : null,
                      ),
                      const SizedBox(height: 14),

                      Autocomplete<String>(
                        optionsBuilder: (value) {
                          if (value.text.trim().isEmpty) return const [];
                          final query = value.text.trim().toLowerCase();
                          return _universities
                              .map((e) => e['name'].toString())
                              .where((u) => u.toLowerCase().contains(query));
                        },
                        fieldViewBuilder: (_, textCtrl, focusNode, __) {
                          return TextFormField(
                            controller: textCtrl,
                            focusNode: focusNode,
                            style: TextStyle(color: c.textPrimary),
                            decoration: _inputDeco(
                              label: 'University',
                              icon: Icons.account_balance_outlined,
                              c: c, cs: cs, isDark: isDark,
                            ),
                            validator: (_) =>
                                _universityController.text.trim().isEmpty
                                    ? 'Enter your university'
                                    : null,
                          );
                        },
                        optionsViewBuilder: (ctx, onSelected, options) {
                          return Align(
                            alignment: Alignment.topLeft,
                            child: Material(
                              color: c.cardBg,
                              elevation: 4,
                              borderRadius: BorderRadius.circular(12),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxHeight: 200),
                                child: ListView.builder(
                                  shrinkWrap: true,
                                  padding: EdgeInsets.zero,
                                  itemCount: options.length,
                                  itemBuilder: (_, i) {
                                    final opt = options.elementAt(i);
                                    return ListTile(
                                      dense: true,
                                      title: Text(opt,
                                          style: TextStyle(
                                              color: c.textPrimary,
                                              fontSize: 13)),
                                      onTap: () => onSelected(opt),
                                    );
                                  },
                                ),
                              ),
                            ),
                          );
                        },
                        onSelected: (value) =>
                            _universityController.text = value,
                      ),
                      const SizedBox(height: 14),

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
                              color: c.textSecondary, size: 20,
                            ),
                            onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword),
                          ),
                        ),
                        validator: (v) => v == null || v.length < 6
                            ? 'Minimum 6 characters'
                            : null,
                      ),
                      const SizedBox(height: 24),

                      Text('I am a...',
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary)),
                      const SizedBox(height: 12),

                      Row(children: [
                        _RoleChip(
                          label: 'Student',
                          icon: Icons.school_outlined,
                          selected: _selectedRole == 'student',
                          onTap: () =>
                              setState(() => _selectedRole = 'student'),
                        ),
                        const SizedBox(width: 12),
                        _RoleChip(
                          label: 'Staff',
                          icon: Icons.work_outline,
                          selected: _selectedRole == 'staff',
                          onTap: () =>
                              setState(() => _selectedRole = 'staff'),
                        ),
                      ]),

                      const SizedBox(height: 32),

                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _signUp,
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
                                  'Create Account',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold),
                                ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Already have an account?',
                                style: TextStyle(
                                    fontSize: 14, color: c.textSecondary)),
                            TextButton(
                              onPressed: () =>
                                  Navigator.pushReplacementNamed(
                                      context, "/login"),
                              child: Text('Login',
                                  style: TextStyle(
                                      color: cs.primary,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 40), 
                    ],
                  ),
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

class _RoleChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = AppColors.of(context);

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: selected ? cs.primary : c.cardBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? cs.primary : c.divider,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon,
                  color: selected ? Colors.white : c.textSecondary,
                  size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : c.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VerifyEmailView extends StatelessWidget {
  final String email;
  final VoidCallback onBack;

  const _VerifyEmailView({required this.email, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 40),

        Container(
          width: 80, height: 80,
          decoration: BoxDecoration(
            color: cs.primary.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(Icons.mark_email_unread_outlined,
              color: cs.primary, size: 40),
        ),
        const SizedBox(height: 28),

        Text('Verify your email',
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: c.textPrimary)),
        const SizedBox(height: 12),

        Text(
          'We sent a verification link to',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: c.textSecondary),
        ),
        const SizedBox(height: 4),
        Text(
          email,
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: c.textPrimary),
        ),

        const SizedBox(height: 12),

        Text(
          'Please check your inbox and click the link to activate your AccelLearn account.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: c.textSecondary, height: 1.6),
        ),

        const SizedBox(height: 40),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cs.primary.withOpacity(0.07),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cs.primary.withOpacity(0.2)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, color: cs.primary, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "Once you click the link, your app will automatically log you in. Check your spam folder if you can't find it.",
                  style: TextStyle(
                      fontSize: 13, color: c.textSecondary, height: 1.5),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 40),

        SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton(
            onPressed: onBack,
            style: OutlinedButton.styleFrom(
              foregroundColor: cs.primary,
              side: BorderSide(color: cs.primary.withOpacity(0.5)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: const Text('Back to Login',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 40), 
      ],
    );
  }
}
// lib/screens/forgot_password_screen.dart
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../theme/app_colors.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _supabase = Supabase.instance.client;
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendReset() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await _supabase.auth.resetPasswordForEmail(
        _emailController.text.trim(),
        // Supabase will redirect here after the user clicks the link.
        // Set this up in Supabase dashboard → Authentication → URL Configuration
        // as an allowed redirect URL: accellearn://reset-password
        redirectTo: 'accellearn://reset-password',
      );

      setState(() { _emailSent = true; _isLoading = false; });
    } on AuthException catch (e) {
      setState(() => _isLoading = false);
      _showSnack(e.message);
    } catch (_) {
      setState(() => _isLoading = false);
      _showSnack('Something went wrong. Please try again.');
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

    return GestureDetector(
      // ✅ Dismisses keyboard when tapping outside the text field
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
          // ✅ Added Scrollable Wrapper to prevent Pixel Overflow
          child: SingleChildScrollView(
            child: ConstrainedBox(
              // Ensures the content takes up the screen height minus the AppBar
              constraints: BoxConstraints(
                minHeight: size.height - MediaQuery.of(context).padding.top - kToolbarHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _emailSent ? _SuccessView(
                  email: _emailController.text.trim(),
                  onBack: () => Navigator.pop(context),
                ) : _FormView(
                  formKey: _formKey,
                  emailController: _emailController,
                  isLoading: _isLoading,
                  onSubmit: _sendReset,
                  c: c,
                  cs: cs,
                  isDark: isDark,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
// FORM VIEW — enter email
// ─────────────────────────────────────────────

class _FormView extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final TextEditingController emailController;
  final bool isLoading;
  final VoidCallback onSubmit;
  final AppColors c;
  final ColorScheme cs;
  final bool isDark;

  const _FormView({
    required this.formKey,
    required this.emailController,
    required this.isLoading,
    required this.onSubmit,
    required this.c,
    required this.cs,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),

          // Icon
          Container(
            width: 64, height: 64,
            decoration: BoxDecoration(
              color: cs.primary.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(Icons.lock_reset_outlined,
                color: cs.primary, size: 32),
          ),
          const SizedBox(height: 24),

          Text('Forgot password?',
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: c.textPrimary)),
          const SizedBox(height: 8),
          Text(
            "No worries. Enter your email and we'll send you a reset link.",
            style: TextStyle(fontSize: 14, color: c.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 32),

          // Email field
          TextFormField(
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
            autofocus: true,
            style: TextStyle(color: c.textPrimary),
            decoration: InputDecoration(
              labelText: 'Email address',
              labelStyle: TextStyle(color: c.textSecondary, fontSize: 14),
              prefixIcon: Icon(Icons.email_outlined,
                  color: c.textSecondary, size: 20),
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
              contentPadding: const EdgeInsets.symmetric(
                  vertical: 16, horizontal: 14),
            ),
            validator: (v) =>
                v == null || !v.contains('@')
                    ? 'Enter a valid email address'
                    : null,
            onFieldSubmitted: (_) => isLoading ? null : onSubmit(),
          ),

          const SizedBox(height: 28),

          // Send button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: isLoading ? null : onSubmit,
              style: ElevatedButton.styleFrom(
                backgroundColor: cs.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child: isLoading
                  ? const SizedBox(
                      width: 22, height: 22,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Send Reset Link',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold)),
            ),
          ),

          const SizedBox(height: 20),

          // Back to login
          Center(
            child: TextButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: Icon(Icons.arrow_back, size: 16, color: cs.primary),
              label: Text('Back to Login',
                  style: TextStyle(
                      color: cs.primary, fontWeight: FontWeight.w600)),
            ),
          ),
          
          // Add a little bottom padding to ensure clean scrolling when keyboard is up
          const SizedBox(height: 40), 
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
// SUCCESS VIEW — email sent confirmation
// ─────────────────────────────────────────────

class _SuccessView extends StatelessWidget {
  final String email;
  final VoidCallback onBack;

  const _SuccessView({required this.email, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final cs = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(height: 60),

        // Success icon
        Container(
          width: 80, height: 80,
          decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.mark_email_read_outlined,
              color: Colors.green, size: 40),
        ),
        const SizedBox(height: 28),

        Text('Check your email',
            style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: c.textPrimary)),
        const SizedBox(height: 12),

        Text(
          'We sent a password reset link to',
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
          'Click the link in the email to reset your password.\nThe link expires in 1 hour.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: c.textSecondary, height: 1.6),
        ),

        const SizedBox(height: 40),

        // Tip card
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
                  "Can't find the email? Check your spam or junk folder.",
                  style: TextStyle(
                      fontSize: 13, color: c.textSecondary, height: 1.5),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 40),

        // Back to login button
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: onBack,
            style: ElevatedButton.styleFrom(
              backgroundColor: cs.primary,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              elevation: 0,
            ),
            child: const Text('Back to Login',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 40), 
      ],
    );
  }
}
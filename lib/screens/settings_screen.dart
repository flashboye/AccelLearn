// screens/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';

import '../services/local_auth_service.dart';
import '../providers/theme_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool biometricEnabled = false;
  bool autoLoginEnabled = false;
  bool hasBiometry = false;

  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() => _loading = true);

    final box = await Hive.openBox('userBox');
    biometricEnabled = box.get('biometricEnabled', defaultValue: false);
    autoLoginEnabled = box.get('autoLoginEnabled', defaultValue: false);
    hasBiometry = await LocalAuthService.hasBiometrics();

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _setBiometric(bool value) async {
    if (!hasBiometry) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Biometrics not available on this device")),
      );
      return;
    }

    if (value) {
      final ok = await LocalAuthService.authenticate();
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Authentication failed")),
        );
        return;
      }
    }

    final box = await Hive.openBox("userBox");
    await box.put("biometricEnabled", value);

    // If biometrics is turned OFF, auto-login must also be OFF
    if (!value && autoLoginEnabled) {
      autoLoginEnabled = false;
      await box.put("autoLoginEnabled", false);
    }

    if (mounted) setState(() => biometricEnabled = value);
  }

  Future<void> _setAutoLogin(bool value) async {
    if (value && !biometricEnabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Enable biometrics first")),
      );
      return;
    }

    final box = await Hive.openBox("userBox");
    await box.put("autoLoginEnabled", value);

    if (mounted) setState(() => autoLoginEnabled = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text("Settings")),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SwitchListTile(
                  title: const Text("Enable Biometrics"),
                  value: biometricEnabled,
                  onChanged: _setBiometric,
                ),
                SwitchListTile(
                  title: const Text("Auto Login (Biometric required)"),
                  value: autoLoginEnabled,
                  onChanged: biometricEnabled ? _setAutoLogin : null,
                ),
                SwitchListTile(
                  title: const Text("Dark Mode"),
                  value: theme.isDarkMode,
                  onChanged: (v) => theme.toggle(v), // ✅ FIXED
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: const Text("Logout Everywhere"),
                  onTap: () async {
                    await LocalAuthService.clearSession();
                    await Supabase.instance.client.auth.signOut();
                    final box = await Hive.openBox('userBox');
                    await box.clear();
                    if (mounted) {
                      Navigator.pushReplacementNamed(context, "/login");
                    }
                  },
                ),
              ],
            ),
    );
  }
}

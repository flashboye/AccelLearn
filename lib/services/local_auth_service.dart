// services/local_auth_service.dart
import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LocalAuthService {
  static final _auth = LocalAuthentication();
  static const _secure = FlutterSecureStorage();

  static Future<bool> hasBiometrics() async {
    try {
      return await _auth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: "Authenticate to unlock AccelLearn",
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
    } catch (e) {
      debugPrint("Biometric Auth Error: $e");
      return false;
    }
  }

  // Save Supabase session securely
  static Future<void> saveSession(AuthResponse session) async {
    await _secure.write(key: "refresh_token", value: session.session?.refreshToken);
    await _secure.write(key: "access_token", value: session.session?.accessToken);
  }

  // Restore session on startup
  static Future<bool> restoreSession() async {
    final refresh = await _secure.read(key: "refresh_token");
    if (refresh == null) return false;

    try {
      final res = await Supabase.instance.client.auth.refreshSession();
      return res.session != null;
    } catch (_) {
      return false;
    }
  }

  static Future<void> clearSession() async {
    await _secure.deleteAll();
  }

  // PIN management -----------------------
  static Future<void> savePIN(String pin) async {
    await _secure.write(key: "user_pin", value: pin);
  }

  static Future<bool> verifyPIN(String input) async {
    final saved = await _secure.read(key: "user_pin");
    return saved != null && saved == input;
  }

  static Future<bool> hasPIN() async {
    final saved = await _secure.read(key: "user_pin");
    return saved != null;
  }
}

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

class ThemeProvider extends ChangeNotifier {
  bool _isDark;

  ThemeProvider(this._isDark);

  bool get isDarkMode => _isDark;

  Future<void> toggle(bool value) async {
    _isDark = value;
    final box = await Hive.openBox('userBox');
    await box.put('darkMode', value);
    notifyListeners();
  }
}
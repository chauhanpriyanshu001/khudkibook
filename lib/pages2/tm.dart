import 'package:flutter/material.dart';
import 'package:khudkibook/pages2/tp.dart';

class ThemeModel extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;
  ThemePreferences _preferences = ThemePreferences();

  ThemeModel() {
    _preferences = ThemePreferences();
    getPreferences();
  }

  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;
  bool get isSystem => _themeMode == ThemeMode.system;

  Future<void> getPreferences() async {
    _themeMode = await _preferences.getTheme();
    notifyListeners();
  }

  set themeMode(ThemeMode value) {
    _themeMode = value;
    _preferences.setTheme(value);
    notifyListeners();
  }

  set isDark(bool value) {
    themeMode = value ? ThemeMode.dark : ThemeMode.light;
  }
}

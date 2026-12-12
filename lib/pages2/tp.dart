import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemePreferences {
  // ignore: constant_identifier_names
  static const PREF_KEY = "PREF_KEY";

  Future<void> setTheme(ThemeMode value) async {
    final SharedPreferences sharedPreferences =
        await SharedPreferences.getInstance();
    await sharedPreferences.setString(PREF_KEY, value.name);
  }

  Future<ThemeMode> getTheme() async {
    final SharedPreferences sharedPreferences =
        await SharedPreferences.getInstance();
    final String? saved = sharedPreferences.getString(PREF_KEY);
    if (saved != null) {
      for (final ThemeMode mode in ThemeMode.values) {
        if (mode.name == saved) return mode;
      }
    }
    final bool? legacy = sharedPreferences.getBool(PREF_KEY);
    if (legacy != null) {
      return legacy ? ThemeMode.dark : ThemeMode.light;
    }
    return ThemeMode.system;
  }
}

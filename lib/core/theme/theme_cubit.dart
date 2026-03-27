import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeCubit extends Cubit<ThemeMode> {
  static const _key = 'theme_mode';
  final SharedPreferences _prefs;

  ThemeCubit(this._prefs)
      : super(_prefs.getString(_key) == 'dark' ? ThemeMode.dark : ThemeMode.light);

  void toggleTheme() {
    final next = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    _prefs.setString(_key, next == ThemeMode.dark ? 'dark' : 'light');
    emit(next);
  }
}

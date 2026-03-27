import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kartier_mobile/core/theme/theme_cubit.dart';

@GenerateMocks([SharedPreferences])
import 'theme_cubit_test.mocks.dart';

void main() {
  late MockSharedPreferences mockPrefs;

  setUp(() {
    mockPrefs = MockSharedPreferences();
  });

  test('état initial est ThemeMode.light si aucune préférence sauvegardée', () {
    when(mockPrefs.getString('theme_mode')).thenReturn(null);
    final cubit = ThemeCubit(mockPrefs);
    expect(cubit.state, ThemeMode.light);
  });

  test('état initial est ThemeMode.dark si préférence dark sauvegardée', () {
    when(mockPrefs.getString('theme_mode')).thenReturn('dark');
    final cubit = ThemeCubit(mockPrefs);
    expect(cubit.state, ThemeMode.dark);
  });

  test('toggleTheme passe de light à dark', () async {
    when(mockPrefs.getString('theme_mode')).thenReturn(null);
    when(mockPrefs.setString(any, any)).thenAnswer((_) async => true);
    final cubit = ThemeCubit(mockPrefs);
    cubit.toggleTheme();
    expect(cubit.state, ThemeMode.dark);
    verify(mockPrefs.setString('theme_mode', 'dark')).called(1);
  });

  test('toggleTheme passe de dark à light', () async {
    when(mockPrefs.getString('theme_mode')).thenReturn('dark');
    when(mockPrefs.setString(any, any)).thenAnswer((_) async => true);
    final cubit = ThemeCubit(mockPrefs);
    cubit.toggleTheme();
    expect(cubit.state, ThemeMode.light);
    verify(mockPrefs.setString('theme_mode', 'light')).called(1);
  });
}

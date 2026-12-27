import 'package:flutter/material.dart';

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

void toggleTheme() {
  themeNotifier.value =
      themeNotifier.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
}

// ===== Light Theme =====
final ThemeData lightTheme = ThemeData(
  brightness: Brightness.light,
  scaffoldBackgroundColor: Colors.white,
  colorScheme: const ColorScheme.light(
    primary: Color(0xff111111),
    surface: Colors.white,
  ),
  iconTheme: const IconThemeData(color: Color(0xff111111)),
);

// ===== Dark Theme =====
final ThemeData darkTheme = ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: const Color(0xff121212),
  colorScheme: const ColorScheme.dark(
    primary: Colors.white,
    surface: Color(0xff1e1e1e),
  ),
  iconTheme: const IconThemeData(color: Colors.white),
);
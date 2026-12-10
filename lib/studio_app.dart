import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'views/studio_home.dart';

class AshlokChessApp extends StatelessWidget {
  const AshlokChessApp({super.key, required this.preferences});
  final SharedPreferences preferences;

  static const ink = Color(0xFF101310);
  static const panel = Color(0xFF191E1A);
  static const accent = Color(0xFFE5B45B);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ASHLOK Chess Lab',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: ink,
        colorScheme: const ColorScheme.dark(
          primary: accent,
          secondary: Color(0xFF91B7A0),
          surface: panel,
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: ink,
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: panel,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        ),
      ),
      home: StudioHome(preferences: preferences),
    );
  }
}

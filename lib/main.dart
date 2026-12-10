import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'studio_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  runApp(AshlokChessApp(preferences: preferences));
}

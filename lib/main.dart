import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'navigation/main_nav.dart';

void main() {
  runApp(const AiGovernApp());
}

class AiGovernApp extends StatelessWidget {
  const AiGovernApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AI Govern',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system, // Supports both light/dark based on system
      home: const MainNavigation(),
    );
  }
}

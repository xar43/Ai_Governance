import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'screens/home/login_screen.dart';

// 3. Main function ko 'async' banana
void main() async {
  // 4. Flutter engine ko ready karna
  WidgetsFlutterBinding.ensureInitialized();

  // 5. Firebase cloud ko app ke sath start karna
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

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
      home: const LoginScreen(), // Start with the Login Screen
    );
  }
}

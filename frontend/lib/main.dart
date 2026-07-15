import 'package:flutter/material.dart';
import 'features/auth/login_screen.dart';
import 'core/theme/app_theme.dart';

void main() {
  runApp(const ConectaDemolayApp());
}

class ConectaDemolayApp extends StatelessWidget {
  const ConectaDemolayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Conecta DeMolay',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: const LoginScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

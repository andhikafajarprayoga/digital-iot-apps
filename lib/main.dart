import 'package:flutter/material.dart';
import 'auth/splash_screen.dart';
import 'auth/login_screen.dart';
import 'user/home_screen.dart';
import 'auth/signup_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const SplashScreen(),
      routes: {
        '/login': (context) => const LoginScreen(),
        '/dashboard': (context) => const HomeScreen(initialIndex: 0),
        '/signup': (context) => const SignupScreen(),
        '/explore': (context) => const HomeScreen(initialIndex: 1),
      },
    );
  }
}

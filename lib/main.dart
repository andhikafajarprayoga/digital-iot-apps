import 'package:flutter/material.dart';
import 'auth/splash_screen.dart';
import 'auth/login_screen.dart';
import 'user/dashboard.dart';
import 'auth/signup_screen.dart';
import 'user/explore_page.dart';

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
        '/dashboard': (context) => const Dashboard(),
        '/signup': (context) => const SignupScreen(),
        '/explore': (context) => const ExplorePage(),
      },
    );
  }
}

// ...existing code...
      // changed in this State, which causes it to rerun the build method below
      // so that the display can reflect the updated values. If we changed
      // _counter without calling setState(), then the build method would not be
    
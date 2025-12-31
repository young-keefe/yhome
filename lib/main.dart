import 'package:flutter/material.dart';
import 'screens/server_discovery_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const YoungHomeApp());
}

class YoungHomeApp extends StatelessWidget {
  const YoungHomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Young Home',
      theme: AppTheme.lightTheme,
      home: const SplashScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateToAppropriateScreen();
  }

  _navigateToAppropriateScreen() async {
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      // Always navigate to server discovery screen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const ServerDiscoveryScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          color: Colors.black,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // App Logo
            Image.asset(
              'assets/images/young_full_logo.png',
              width: 250,
              height: 125,
            ),
          ],
        ),
      ),
    );
  }
}

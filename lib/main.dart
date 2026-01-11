import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/server_discovery_screen.dart';
import 'theme/app_theme.dart';
import 'viewmodels/create_profile_viewmodel.dart';
import 'viewmodels/login_viewmodel.dart';
import 'viewmodels/server_discovery_viewmodel.dart';
import 'viewmodels/set_location_viewmodel.dart';

void main() {
  runApp(const YoungHomeApp());
}

class YoungHomeApp extends StatelessWidget {
  const YoungHomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ServerDiscoveryViewModel()),
        ChangeNotifierProvider(create: (_) => CreateProfileViewModel()),
        ChangeNotifierProvider(create: (_) => LoginViewModel()),
        ChangeNotifierProvider(create: (_) => SetLocationViewModel()),
      ],
      child: MaterialApp(
        title: 'Young Home',
        theme: AppTheme.currentTheme,
        home: const SplashScreen(),
        debugShowCheckedModeBanner: false,
        builder: (context, child) {
          // Set status bar style based on current theme
          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: AppTheme.isDarkMode
                  ? Brightness.light
                  : Brightness.dark,
              statusBarBrightness: AppTheme.isDarkMode
                  ? Brightness.dark
                  : Brightness.light,
            ),
          );
          return child!;
        },
      ),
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
    // Initialize theme based on system preference
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.initializeTheme(context);
    });
    _navigateToAppropriateScreen();
  }

  _navigateToAppropriateScreen() async {
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      // Always navigate to server discovery screen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ServerDiscoveryScreen(prefs: prefs),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(color: Colors.black),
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

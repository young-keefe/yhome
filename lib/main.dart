import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/server_discovery_screen.dart';
import 'services/server_manager.dart';
import 'theme/app_theme.dart';
import 'utils/responsive_utils.dart';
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
      _checkLoginAndNavigate();
    });
  }

  /// Check if user is already logged in and has a previous instance
  Future<void> _checkLoginAndNavigate() async {
    if (!mounted) return;
    
    try {
      // Wait a bit to ensure context is fully ready
      await Future.delayed(const Duration(milliseconds: 100));
      
      if (!mounted) return;
      
      // Get LoginViewModel from context
      final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
      
      // First, check if there's a previous instance (last logged in server)
      final prefs = await SharedPreferences.getInstance();
      final lastServerIp = prefs.getString('last_logged_in_server_ip');
      final lastServerPort = prefs.getInt('last_logged_in_server_port');
      final lastServerName = prefs.getString('last_logged_in_server_name');
      final lastServerBaseUrl = prefs.getString('last_logged_in_server_base_url');
      
      if (kDebugMode) {
        print('🔍 Checking for previous instance:');
        print('   IP: $lastServerIp');
        print('   Port: $lastServerPort');
        print('   Name: $lastServerName');
        print('   Base URL: $lastServerBaseUrl');
      }
      
      final hasPreviousInstance = lastServerIp != null && lastServerIp.isNotEmpty;
      
      if (!hasPreviousInstance) {
        if (kDebugMode) {
          print('❌ No previous instance found');
        }
        // No previous instance, don't auto-navigate
        return;
      }
      
      // Restore the last logged in server to ServerManager FIRST
      // This is required because isLoggedIn() needs ServerManager.selectedServer
      // to generate the correct server key for token lookup
      if (kDebugMode) {
        print('🔄 Restoring last logged in server to ServerManager...');
      }
      
      final serverRestored = await loginViewModel.restoreLastLoggedInServer();
      
      if (!serverRestored) {
        if (kDebugMode) {
          print('❌ Failed to restore server');
        }
        // Failed to restore server, don't auto-navigate
        return;
      }
      
      if (kDebugMode) {
        final serverManager = ServerManager();
        print('✅ Server restored:');
        print('   Selected Server: ${serverManager.selectedServer?.ipAddress}');
        print('   Base URL: ${serverManager.serverBaseUrl}');
      }
      
      if (!mounted) return;
      
      // Now check if user is logged in (after server is restored)
      if (kDebugMode) {
        print('🔐 Checking if user is logged in...');
      }
      
      final isLoggedIn = await loginViewModel.isLoggedIn();
      
      if (kDebugMode) {
        print('   Is logged in: $isLoggedIn');
        if (!isLoggedIn) {
          // Check what token data exists
          final tokenData = await loginViewModel.getStoredTokenData();
          print('   Token data: ${tokenData != null ? "exists" : "null"}');
          if (tokenData != null) {
            final tokenTimestamp = tokenData['token_timestamp'] as int;
            final expiresIn = tokenData['expires_in'] as int;
            final expiryTime = tokenTimestamp + (expiresIn * 1000);
            final currentTime = DateTime.now().millisecondsSinceEpoch;
            print('   Token timestamp: $tokenTimestamp');
            print('   Expires in: $expiresIn seconds');
            print('   Expiry time: $expiryTime');
            print('   Current time: $currentTime');
            print('   Token expired: ${currentTime >= expiryTime}');
            print('   Time until expiry: ${(expiryTime - currentTime) / 1000} seconds');
          } else {
            // Check what server key would be used
            final serverManager = ServerManager();
            print('   ServerManager selectedServer: ${serverManager.selectedServer?.ipAddress}');
            print('   ServerManager baseUrl: ${serverManager.serverBaseUrl}');
          }
        }
      }
      
      // If user is logged in and has a previous instance, navigate automatically
      if (isLoggedIn) {
        if (kDebugMode) {
          print('✅ User is logged in with previous instance, navigating...');
        }
        // Navigate to appropriate screen
        if (mounted) {
          _navigateToAppropriateScreen();
        }
      } else {
        if (kDebugMode) {
          print('❌ User is not logged in or token expired');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('💥 Error checking login status: $e');
      }
      // Error checking login status, continue with normal flow
      // User can still press Start button
    }
  }

  _navigateToAppropriateScreen() async {
    await Future.delayed(const Duration(seconds: 0));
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

  void _onStartButtonPressed() {
    _navigateToAppropriateScreen();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Background SVG
          SvgPicture.asset(
            'assets/images/splash_full.svg',
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),

          // Content overlay - positioned 20% from bottom
          Positioned(
            bottom: MediaQuery.of(context).size.height * 0.2,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Slogan Text Section
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // First line: "Simplify your home."
                      Text(
                        'Simplify your home.',
                        style: AppTextStyles.h4(color: AppTheme.textWhite)
                            .copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                AppTextStyles.h4().fontSize ?? 30,
                              ),
                              fontWeight: FontWeight.bold,
                            ),
                        textAlign: TextAlign.center,
                      ),

                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s8,
                        ),
                      ),

                      // Second line: "with smart control."
                      Text(
                        'with smart control.',
                        style: AppTextStyles.body(color: AppTheme.textWhite)
                            .copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                AppTextStyles.body().fontSize ?? 14,
                              ),
                              fontWeight: FontWeight.w400,
                            ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),

                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    ),
                  ),

                  // Start Button
                  Center(
                    child: GestureDetector(
                      onTap: _onStartButtonPressed,
                      child: Container(
                        width:
                            ResponsiveUtils.getResponsiveButtonWidth(context) *
                            1.2,
                        height: ResponsiveUtils.getResponsiveButtonHeight(
                          context,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundWhite,
                          borderRadius: BorderRadius.circular(
                            ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s16,
                            ),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.shadowColor,
                              blurRadius: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s8,
                              ),
                              offset: Offset(
                                0,
                                ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s2,
                                ),
                              ),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.arrow_forward,
                              color: AppTheme.splashButtonFontColor,
                              size: ResponsiveUtils.getResponsiveIconSize(
                                context,
                                AppSpacing.s24,
                              ),
                            ),
                            SizedBox(
                              width: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s8,
                              ),
                            ),
                            Text(
                              'Start',
                              style:
                                  AppTextStyles.button(
                                    color: AppTheme.splashButtonFontColor,
                                  ).copyWith(
                                    fontSize:
                                        ResponsiveUtils.getResponsiveFontSize(
                                          context,
                                          AppTextStyles.button().fontSize ?? 16,
                                        ),
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

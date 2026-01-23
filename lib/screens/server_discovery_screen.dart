import 'dart:convert';
import 'dart:io' show Platform;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/discovered_server.dart';
import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/login_viewmodel.dart';
import '../viewmodels/server_discovery_viewmodel.dart';
import 'create_profile_screen.dart';
import 'new_dashboard_screen.dart';
import 'welcome_screen.dart';

class ServerDiscoveryScreen extends StatefulWidget {
  final SharedPreferences prefs;
  const ServerDiscoveryScreen({super.key, required this.prefs});

  @override
  State<ServerDiscoveryScreen> createState() => _ServerDiscoveryScreenState();
}

class _ServerDiscoveryScreenState extends State<ServerDiscoveryScreen> {
  bool _hasCheckedAutoLogin = false;
  bool _hasNavigatedToDevices = false;
  bool _isLastLoggedInServer = true;
  bool _isCheckingToken = true;
  bool _hasValidToken = false;
  bool _isBottomSheetShowing = false;
  bool _isManualEntryDialogShowing = false;
  bool _isNavigating = false;
  DiscoveredServer? _selectedServer;

  @override
  void initState() {
    super.initState();
    // Set status bar style
    AppTheme.updateStatusBarStyle();

    // Initialize checking state - this ensures loader shows immediately
    setState(() {
      _isCheckingToken = true;
    });

    // Immediately clear any existing servers and stop discovery
    // This prevents servers from showing if viewModel already has them from previous session
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        try {
          final viewModel = context.read<ServerDiscoveryViewModel>();
          viewModel.stopDiscovery();
          viewModel.clearDiscoveredServers();
        } catch (e) {
          // Error clearing servers
        }
      }
    });

    // Check WiFi connectivity before starting discovery
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _isLastLoggedInServer = await _checkLastLoggedInServer();
      final isWifiConnected = await _checkWifiConnectivity();
      // if (!isWifiConnected) {
      //   _showWifiDialog();
      //   return;
      // }
      // WiFi is connected, check token validity first
      // This MUST complete before showing any servers
      await _checkTokenAndProceed();
    });
  }

  /// Check if user has valid token, then proceed accordingly
  Future<void> _checkTokenAndProceed() async {
    // Wait for context to be available
    if (!mounted) {
      await Future.delayed(const Duration(milliseconds: 100));
      if (!mounted) {
        return;
      }
    }

    // Stop any ongoing discovery and clear servers BEFORE checking token
    // This ensures no servers are shown during token check
    final viewModel = context.read<ServerDiscoveryViewModel>();
    viewModel.stopDiscovery();
    viewModel.clearDiscoveredServers();

    try {
      final loginViewModel = context.read<LoginViewModel>();

      // First, check if there's a previous instance (last logged in server)
      final prefs = await SharedPreferences.getInstance();
      final lastServerIp = prefs.getString('last_logged_in_server_ip');
      final hasPreviousInstance =
          lastServerIp != null && lastServerIp.isNotEmpty;

      if (!hasPreviousInstance) {
        // No previous instance, proceed with discovery
        if (mounted) {
          setState(() {
            _isCheckingToken = false;
            _hasValidToken = false;
          });
          await _startDiscoveryProcess();
        }
        return;
      }

      // Restore the last logged in server to ServerManager FIRST
      // This is required because isLoggedIn() needs ServerManager.selectedServer
      // to generate the correct server key for token lookup
      final serverRestored = await loginViewModel.restoreLastLoggedInServer();

      if (!serverRestored) {
        // Failed to restore server, proceed with discovery
        if (mounted) {
          setState(() {
            _isCheckingToken = false;
            _hasValidToken = false;
          });
          await _startDiscoveryProcess();
        }
        return;
      }

      if (!mounted) {
        return;
      }

      // Now check if user is logged in (after server is restored)
      final hasValidToken = await loginViewModel.isLoggedIn();

      if (!mounted) {
        return;
      }

      // Set state to show loader and prevent server list from showing
      setState(() {
        _isCheckingToken = false;
        _hasValidToken = hasValidToken;
      });

      if (hasValidToken) {
        // User has valid token and session is valid, navigate to dashboard
        await Future.delayed(const Duration(seconds: 1));
        if (mounted && !_hasNavigatedToDevices) {
          _hasNavigatedToDevices = true;
          await _navigateToDevicesScreen(viewModel);
        }
      } else {
        // Token is not valid, proceed with discovery
        // Discovery will only start now, after token check is complete
        if (mounted) {
          await _startDiscoveryProcess();
        }
      }
    } catch (e) {
      // Error checking token, proceed with discovery
      if (mounted) {
        setState(() {
          _isCheckingToken = false;
          _hasValidToken = false;
        });
        await _startDiscoveryProcess();
      }
    }
  }

  Future<bool> _checkLastLoggedInServer() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    final ip = prefs.getString('last_logged_in_server_ip');
    if (ip != null && ip.isNotEmpty) {
      return true;
    }
    return false;
  }

  /// Check if WiFi is enabled and connected
  Future<bool> _checkWifiConnectivity() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();

      // Check if connected via WiFi
      if (connectivityResult.contains(ConnectivityResult.wifi)) {
        return true;
      }

      // Check if WiFi is available but not connected
      if (connectivityResult.contains(ConnectivityResult.none)) {
        return false;
      }

      // Connected via mobile data or other (not WiFi)
      return false;
    } catch (e) {
      // If we can't check, assume WiFi is not available to be safe
      return false;
    }
  }

  /// Show dialog asking user to enable WiFi
  void _showWifiDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'WiFi Required',
            style: AppTextStyles.h4(color: AppTheme.textColor),
          ),
          content: Text(
            'WiFi is disabled or not connected. Please enable WiFi to discover servers on your local network.',
            style: AppTextStyles.body(color: AppTheme.textColor),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _openWifiSettings();
              },
              child: Text(
                'OK',
                style: AppTextStyles.button(color: AppTheme.popupButtonColor),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Open system WiFi settings
  Future<void> _openWifiSettings() async {
    try {
      if (Platform.isAndroid) {
        // Android: Use permission_handler to open WiFi settings
        try {
          await openAppSettings();
        } catch (e) {
          // Fallback: Try using URL launcher
          try {
            await launchUrl(
              Uri.parse('android.settings.WIFI_SETTINGS'),
              mode: LaunchMode.externalApplication,
            );
          } catch (e2) {
            // Show manual instruction
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Please go to Settings > WiFi to enable WiFi'),
                  backgroundColor: Colors.orange,
                  duration: Duration(seconds: 5),
                ),
              );
            }
          }
        }
      } else if (Platform.isIOS) {
        // iOS: Open WiFi settings
        final uri = Uri.parse('App-Prefs:root=WIFI');
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else {
          // Fallback: Open general settings
          final generalSettings = Uri.parse('app-settings:');
          if (await canLaunchUrl(generalSettings)) {
            await launchUrl(
              generalSettings,
              mode: LaunchMode.externalApplication,
            );
          } else {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Please go to Settings > WiFi to enable WiFi'),
                  backgroundColor: Colors.orange,
                  duration: Duration(seconds: 5),
                ),
              );
            }
          }
        }
      }
    } catch (e) {
      // Show a message to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Please enable WiFi in your device settings'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 5),
          ),
        );
      }
    }
  }

  /// Start the discovery process (auto-login first, then discovery)
  Future<void> _startDiscoveryProcess() async {
    // Don't start discovery if we have a valid token or are still checking token
    if (_hasValidToken || _isCheckingToken) {
      return;
    }

    // Only proceed if token check is complete and token is not valid
    if (!mounted) {
      return;
    }

    final viewModel = context.read<ServerDiscoveryViewModel>();

    // Keep loader visible while checking auto-login to prevent server list from showing
    // Set a flag to indicate we're checking auto-login
    setState(() {
      _isCheckingToken = true; // Keep loader visible during auto-login check
    });

    // Attempt direct auto-login first
    await viewModel.triggerDirectAutoLogin();

    if (!mounted) {
      return;
    }

    // Check if auto-login succeeded
    if (viewModel.autoLoginServer != null) {
      // Auto-login succeeded, navigate to dashboard
      // Keep loader visible until navigation completes
      if (!_hasNavigatedToDevices) {
        _hasNavigatedToDevices = true;
        await _navigateToDevicesScreen(viewModel);
      }
    } else {
      // Auto-login failed, clear any servers that might have been added and start discovery
      viewModel.clearDiscoveredServers();
      setState(() {
        _isCheckingToken = false; // Now we can show servers
      });

      if (mounted) {
        viewModel.startDiscovery();
      }
    }
  }

  @override
  void dispose() {
    // Stop server discovery whenever user navigates away from this screen
    //
    try {
      context.read<ServerDiscoveryViewModel>().stopDiscovery();
    } catch (e) {
      // '❌ Error stopping server discovery: $e');
    }
    super.dispose();
  }

  @override
  void deactivate() {
    // Also stop discovery when screen is deactivated (e.g., navigated away)
    // Defer the call to avoid calling setState during build
    //
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        try {
          context.read<ServerDiscoveryViewModel>().stopDiscovery();
        } catch (e) {
          // '❌ Error stopping server discovery in deactivate: $e');
        }
      }
    });
    super.deactivate();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Listen for changes and show snackbar when no services found
    final viewModel = context.read<ServerDiscoveryViewModel>();
    if (viewModel.shouldShowNoServicesError) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No services found on the local network'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 4),
          ),
        );
      });
    }
  }

  void _handleAutoLoginLogic(ServerDiscoveryViewModel viewModel) {
    // Don't handle auto-login if we're still checking token or have valid token
    // This prevents duplicate navigation attempts
    if (_isCheckingToken || _hasValidToken) {
      return;
    }

    // Check for auto-login as soon as servers are discovered (before scanning completes)
    if (viewModel.hasServers && !_hasCheckedAutoLogin) {
      _hasCheckedAutoLogin = true;
      // Trigger the auto-login check in the viewmodel
      WidgetsBinding.instance.addPostFrameCallback((_) {
        viewModel.triggerAutoLoginCheck();
      });
    }

    // Check if auto-login was successful
    if (viewModel.autoLoginServer != null && !_hasNavigatedToDevices) {
      _hasNavigatedToDevices = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigateToDevicesScreen(viewModel);
      });
    }
  }

  Future<void> _navigateToDevicesScreen(
    ServerDiscoveryViewModel viewModel,
  ) async {
    try {
      //

      // Get LoginViewModel from context
      final loginViewModel = context.read<LoginViewModel>();

      // Ensure LoginViewModel is properly initialized
      await loginViewModel.getProviders();
      //

      // Navigate directly to NewDashboardScreen
      if (mounted) {
        // '🚀 Server discovery screen: Navigating to NewDashboardScreen');
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => NewDashboardScreen()),
        );
        // '✅ Server discovery screen: Navigation completed');
      } else {}
    } catch (e) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Background SVG
          SvgPicture.asset(
            'assets/images/splash_plane.svg',
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
          ),

          // Content overlay
          SafeArea(
            child: Consumer<ServerDiscoveryViewModel>(
              builder: (context, viewModel, child) {
                // Handle auto-login logic here where we can react to viewmodel changes
                // Only handle auto-login if we don't already have a valid token AND token check is complete
                if (!_hasValidToken && !_isCheckingToken) {
                  _handleAutoLoginLogic(viewModel);
                }

                // If we are checking token or have valid token, ALWAYS show loading state
                final shouldShowLoader = _isCheckingToken || _hasValidToken;

                return Column(
                  children: [
                    // Header with blue background
                    _buildHeaderWithBackground(context, viewModel),

                    // Main content area
                    Expanded(
                      child: shouldShowLoader
                          ? _buildLoadingState(context)
                          : _buildContent(context, viewModel),
                    ),

                    // Add Manually button at bottom of main screen
                    if (!shouldShowLoader)
                      Padding(
                        padding: EdgeInsets.all(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s16,
                          ),
                        ),
                        child: _buildAddManuallyButton(context),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderWithBackground(
    BuildContext context,
    ServerDiscoveryViewModel viewModel,
  ) {
    String title = 'Searching on network';
    bool showLoadingIcon = false;

    // If checking token or has valid token, ALWAYS show checking status
    // Don't show server count even if viewModel has servers
    if (_isCheckingToken || _hasValidToken) {
      title = 'Checking login status';
      showLoadingIcon = true;
    } else if (viewModel.hasError) {
      title = 'Couldn\'t find servers';
    } else if (viewModel.hasServers && !viewModel.isDiscovering) {
      title = 'Discovered Servers';
    } else if (viewModel.hasServers && viewModel.isDiscovering) {
      title = 'Searching on network';
      showLoadingIcon = true;
    } else if (viewModel.isDiscovering) {
      showLoadingIcon = true;
    }

    return GestureDetector(
      onDoubleTap: () {
        AppTheme.toggleDarkMode();
        // Trigger a rebuild to update the UI
        setState(() {});
      },
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          vertical: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s24,
          ),
          horizontal: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s16,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    title,
                    style: AppTextStyles.h3(color: AppTheme.textWhite).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        ResponsiveUtils.isMobile(context) ? 24 : 30,
                      ),
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
                ),
                if (showLoadingIcon) ...[
                  SizedBox(
                    width: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s8,
                    ),
                  ),
                  SizedBox(
                    width: ResponsiveUtils.getResponsiveIconSize(context, 20),
                    height: ResponsiveUtils.getResponsiveIconSize(context, 20),
                    child: CircularProgressIndicator(
                      strokeWidth: ResponsiveUtils.isMobile(context) ? 2 : 3,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppTheme.textWhite,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s8,
              ),
            ),
            // Divider line
            Container(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s64,
              ),
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s1,
              ),
              color: AppTheme.textWhite.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    ServerDiscoveryViewModel viewModel,
  ) {
    String title = 'Searching on network';
    bool showLoadingIcon = false;

    // If checking token or has valid token, ALWAYS show checking status
    // Don't show server count even if viewModel has servers
    if (_isCheckingToken || _hasValidToken) {
      title = 'Checking login status';
      showLoadingIcon = true;
    } else if (viewModel.hasError) {
      title = 'Couldn\'t find servers';
    } else if (viewModel.hasServers && !viewModel.isDiscovering) {
      title = 'Found ${viewModel.discoveredServers.length} server(s)';
    } else if (viewModel.hasServers && viewModel.isDiscovering) {
      title = 'Found ${viewModel.discoveredServers.length} server(s)';
      showLoadingIcon = true;
    } else if (viewModel.isDiscovering) {
      showLoadingIcon = true;
    }

    return GestureDetector(
      onDoubleTap: () {
        AppTheme.toggleDarkMode();
        // Trigger a rebuild to update the UI
        setState(() {});
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              title,
              style: AppTextStyles.h3(color: AppTheme.textColor).copyWith(
                fontSize: ResponsiveUtils.getResponsiveFontSize(
                  context,
                  ResponsiveUtils.isMobile(context) ? 24 : 30,
                ),
              ),
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
          if (showLoadingIcon) ...[
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s8,
              ),
            ),
            SizedBox(
              width: ResponsiveUtils.getResponsiveIconSize(context, 20),
              height: ResponsiveUtils.getResponsiveIconSize(context, 20),
              child: CircularProgressIndicator(
                strokeWidth: ResponsiveUtils.isMobile(context) ? 2 : 3,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AppTheme.primaryGray,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    ServerDiscoveryViewModel viewModel,
  ) {
    // If checking token validity or have valid token, ALWAYS show loader
    // Don't show server list even if viewModel has servers - wait for token check to complete
    if (_isCheckingToken || _hasValidToken) {
      return _buildLoadingState(context);
    }

    // Only show server-related content if token check is complete AND token is not valid
    // This ensures servers are never shown while token check is in progress
    if (viewModel.hasError) {
      return _buildErrorState(context, viewModel);
    } else if (viewModel.hasServers) {
      // Show server list as bottom sheet
      // Only show if bottom sheet is not already showing, manual entry dialog is not showing, and not navigating
      if (!_isBottomSheetShowing &&
          !_isManualEntryDialogShowing &&
          !_isNavigating) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              viewModel.hasServers &&
              !_isManualEntryDialogShowing &&
              !_isNavigating) {
            _showServerListBottomSheet(context, viewModel.discoveredServers);
          }
        });
      }
      return SizedBox.shrink();
    } else if (viewModel.isDiscovering) {
      return _buildSearchingState(context);
    } else {
      if (_isLastLoggedInServer) {
        return SizedBox.shrink();
      } else {
        return _buildNoServersState(context);
      }
    }
  }

  void _showServerListBottomSheet(
    BuildContext context,
    List<DiscoveredServer> servers,
  ) {
    // Only show bottom sheet if it's not already showing
    if (!mounted || _isBottomSheetShowing) return;

    setState(() {
      _isBottomSheetShowing = true;
      _selectedServer = null; // Reset selected server when showing list
    });

    final screenHeight = MediaQuery.of(context).size.height;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          // If a server is selected, show detail view
          if (_selectedServer != null) {
            return _buildServerDetailBottomSheet(
              context,
              _selectedServer!,
              setModalState,
            );
          }

          // Otherwise show server list
          return _buildServerListBottomSheetContent(
            context,
            servers,
            setModalState,
          );
        },
      ),
    ).whenComplete(() {
      if (mounted) {
        setState(() {
          _isBottomSheetShowing = false;
          _selectedServer = null;
        });
      }
    });
  }

  Widget _buildServerListBottomSheetContent(
    BuildContext context,
    List<DiscoveredServer> servers,
    StateSetter setModalState,
  ) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
          topRight: Radius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            margin: EdgeInsets.only(
              top: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
            ),
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s48,
            ),
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s4,
            ),
            decoration: BoxDecoration(
              color: AppTheme.textSecondary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s2),
              ),
            ),
          ),

          // Server list
          Flexible(
            child: RefreshIndicator(
              onRefresh: () async {
                // Reset timer and restart discovery
                final viewModel = context.read<ServerDiscoveryViewModel>();
                viewModel.resetTimer();
                viewModel.startDiscovery();
                await Future.delayed(const Duration(seconds: 1));
              },
              color: AppTheme.splashButtonBackgroundColor,
              backgroundColor: AppTheme.backgroundWhite,
              child: ListView.builder(
                padding: EdgeInsets.only(
                  top: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                  left: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                  right: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                  bottom:
                      ResponsiveUtils.getResponsiveButtonHeight(context) +
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s12,
                      ) +
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s32,
                      ) + // Version text height
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s32,
                      ) + // Padding
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s16,
                      ), // Extra spacing
                ),
                itemCount: servers.length,
                itemBuilder: (context, index) {
                  final server = servers[index];
                  return _buildServerCard(server, setModalState);
                },
              ),
            ),
          ),

          // Version text
          _buildVersionInfo(),
          // Add Manually button and version text
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s8,
              ),
              horizontal: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Add Manually button
                LayoutBuilder(
                  builder: (context, constraints) {
                    final bool isMobile = ResponsiveUtils.isMobile(context);
                    final double buttonWidth = isMobile
                        ? MediaQuery.of(context).size.width * 0.6
                        : MediaQuery.of(context).size.width * 0.42;
                    final double borderRadius =
                        ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s12,
                        );

                    return Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: buttonWidth),
                        child: Container(
                          width: double.infinity,
                          height: ResponsiveUtils.getResponsiveButtonHeight(
                            context,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.splashButtonBackgroundColor,
                            borderRadius: BorderRadius.circular(borderRadius),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.shadowColor,
                                blurRadius:
                                    ResponsiveUtils.getResponsiveSpacing(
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
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(borderRadius),
                            child: InkWell(
                              onTap: () {
                                // Set flag first to prevent bottom sheet from showing again
                                setState(() {
                                  _isManualEntryDialogShowing = true;
                                  _isBottomSheetShowing = false;
                                });
                                if (_isBottomSheetShowing) {
                                  Navigator.pop(context); // Close bottom sheet
                                }
                                // Small delay to ensure bottom sheet is closed before showing dialog
                                Future.delayed(
                                  const Duration(milliseconds: 50),
                                  () {
                                    if (mounted) {
                                      _showManualEntryDialog(context);
                                    }
                                  },
                                );
                              },
                              borderRadius: BorderRadius.circular(borderRadius),
                              child: Center(
                                child: Text(
                                  'Add Manually',
                                  style:
                                      AppTextStyles.button(
                                        color: AppTheme.textWhite,
                                      ).copyWith(
                                        fontSize:
                                            ResponsiveUtils.getResponsiveFontSize(
                                              context,
                                              AppTextStyles.button().fontSize ??
                                                  16,
                                            ),
                                        fontWeight: FontWeight.bold,
                                      ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),

                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s56,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServerDetailBottomSheet(
    BuildContext context,
    DiscoveredServer server,
    StateSetter setModalState,
  ) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.7,
      ),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
          topRight: Radius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            margin: EdgeInsets.only(
              top: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
            ),
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s48,
            ),
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s4,
            ),
            decoration: BoxDecoration(
              color: AppTheme.textSecondary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s2),
              ),
            ),
          ),

          // Server detail card
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Server card
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s24,
                      ),
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.serverCardBackgroundColor,
                      borderRadius: BorderRadius.circular(
                        ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),
                    ),
                    child: Column(
                      children: [
                        // Server icon
                        Container(
                          width: ResponsiveUtils.getResponsiveIconSize(
                            context,
                            64,
                          ),
                          height: ResponsiveUtils.getResponsiveIconSize(
                            context,
                            64,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.serverIconBackgroundColor,
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: SvgPicture.asset(
                              'assets/images/server_icon.svg',
                              width: ResponsiveUtils.getResponsiveIconSize(
                                context,
                                32,
                              ),
                              height: ResponsiveUtils.getResponsiveIconSize(
                                context,
                                32,
                              ),
                              colorFilter: ColorFilter.mode(
                                AppTheme.textWhite,
                                BlendMode.srcIn,
                              ),
                            ),
                          ),
                        ),

                        SizedBox(
                          height: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s16,
                          ),
                        ),

                        // Server name
                        Text(
                          server.name,
                          style:
                              AppTextStyles.body(
                                color: AppTheme.serverNameTextColor,
                              ).copyWith(
                                fontSize: ResponsiveUtils.getResponsiveFontSize(
                                  context,
                                  AppTextStyles.body().fontSize ?? 16,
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

                        // IP address
                        Text(
                          server.port != null
                              ? '${server.ipAddress}:${server.port}'
                              : server.ipAddress,
                          style:
                              AppTextStyles.bodySmall(
                                color: AppTheme.serverIpTextColor,
                              ).copyWith(
                                fontSize: ResponsiveUtils.getResponsiveFontSize(
                                  context,
                                  AppTextStyles.bodySmall().fontSize ?? 12,
                                ),
                              ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),

                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    ),
                  ),

                  // Connect button
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final bool isMobile = ResponsiveUtils.isMobile(context);
                      final double buttonWidth = isMobile
                          ? MediaQuery.of(context).size.width * 0.6
                          : MediaQuery.of(context).size.width * 0.42;
                      final double borderRadius =
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s12,
                          );

                      return Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: buttonWidth),
                          child: Container(
                            width: double.infinity,
                            height: ResponsiveUtils.getResponsiveButtonHeight(
                              context,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.splashButtonBackgroundColor,
                              borderRadius: BorderRadius.circular(borderRadius),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.shadowColor,
                                  blurRadius:
                                      ResponsiveUtils.getResponsiveSpacing(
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
                            child: Material(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(borderRadius),
                              child: InkWell(
                                onTap: () async {
                                  // Close bottom sheet and reset state
                                  Navigator.pop(context);
                                  setState(() {
                                    _isBottomSheetShowing = false;
                                    _selectedServer = null;
                                  });
                                  // Wait for bottom sheet to close
                                  await Future.delayed(
                                    const Duration(milliseconds: 100),
                                  );
                                  if (mounted) {
                                    _onServerSelected(server);
                                  }
                                },
                                borderRadius: BorderRadius.circular(
                                  borderRadius,
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.arrow_forward,
                                      color: AppTheme.textWhite,
                                      size:
                                          ResponsiveUtils.getResponsiveIconSize(
                                            context,
                                            AppSpacing.s20,
                                          ),
                                    ),
                                    SizedBox(
                                      width:
                                          ResponsiveUtils.getResponsiveSpacing(
                                            context,
                                            AppSpacing.s8,
                                          ),
                                    ),
                                    Text(
                                      'Connect',
                                      style:
                                          AppTextStyles.button(
                                            color: AppTheme.textWhite,
                                          ).copyWith(
                                            fontSize:
                                                ResponsiveUtils.getResponsiveFontSize(
                                                  context,
                                                  AppTextStyles.button()
                                                          .fontSize ??
                                                      16,
                                                ),
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showServerDetailInBottomSheet(
    DiscoveredServer server,
    StateSetter setModalState,
  ) {
    setModalState(() {
      _selectedServer = server;
    });
  }

  Widget _buildLoadingState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primaryGray),
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          Text(
            'Checking login status...',
            style: AppTextStyles.body(color: AppTheme.textWhite).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(
    BuildContext context,
    ServerDiscoveryViewModel viewModel,
  ) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: ResponsiveUtils.getResponsiveIconSize(context, 64),
            color: Colors.white,
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          Text(
            viewModel.errorMessage,
            style: AppTextStyles.body(color: Colors.white).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s24,
            ),
          ),
          ElevatedButton(
            onPressed: () {
              viewModel.clearDiscoveredServers();
              viewModel.startDiscovery();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEC2020),
              foregroundColor: Colors.white,
            ),
            child: Text(
              'Try Again',
              style: AppTextStyles.button(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchingState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          Text(
            'Searching for Young Home servers...',
            style: AppTextStyles.body(color: Colors.white).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoServersState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: ResponsiveUtils.getResponsiveIconSize(context, 64),
            color: AppTheme.textSecondary,
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          Text(
            'No servers found',
            style: AppTextStyles.body(color: AppTheme.textPrimary).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
          ),
          Text(
            'Make sure your Young Home server is running and connected to the same network',
            style: AppTextStyles.bodySmall(color: AppTheme.textSecondary)
                .copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 12),
                ),
            textAlign: TextAlign.center,
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s24,
            ),
          ),
          Column(
            children: [
              // Use Wrap for small screens to prevent overflow
              ResponsiveUtils.isMobile(context)
                  ? Wrap(
                      alignment: WrapAlignment.center,
                      spacing: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s8,
                      ),
                      runSpacing: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s8,
                      ),
                      children: [
                        ElevatedButton(
                          onPressed: () {
                            context
                                .read<ServerDiscoveryViewModel>()
                                .startDiscovery();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryGray,
                            foregroundColor: Colors.white,
                          ),
                          child: Text(
                            'Search Again',
                            style: AppTextStyles.button(color: Colors.white)
                                .copyWith(
                                  fontSize:
                                      ResponsiveUtils.getResponsiveFontSize(
                                        context,
                                        14,
                                      ),
                                ),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            context
                                .read<ServerDiscoveryViewModel>()
                                .scanCommonIPs();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryGray,
                            foregroundColor: Colors.white,
                          ),
                          child: Text(
                            'Manual Scan',
                            style: AppTextStyles.button(color: Colors.white)
                                .copyWith(
                                  fontSize:
                                      ResponsiveUtils.getResponsiveFontSize(
                                        context,
                                        14,
                                      ),
                                ),
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ElevatedButton(
                          onPressed: () {
                            context
                                .read<ServerDiscoveryViewModel>()
                                .startDiscovery();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryGray,
                            foregroundColor: Colors.white,
                          ),
                          child: Text(
                            'Search Again',
                            style: AppTextStyles.button(color: Colors.white),
                          ),
                        ),
                        SizedBox(
                          width: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s16,
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            context
                                .read<ServerDiscoveryViewModel>()
                                .scanCommonIPs();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryGray,
                            foregroundColor: Colors.white,
                          ),
                          child: Text(
                            'Manual Scan',
                            style: AppTextStyles.button(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  context.read<ServerDiscoveryViewModel>().checkSpecificIP(
                    '192.168.1.4',
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryGray,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  'Check 192.168.1.4',
                  style: AppTextStyles.button(color: Colors.white).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      ResponsiveUtils.isMobile(context) ? 14 : 16,
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  _showManualEntryDialog(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryGray,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  'Manual Entry',
                  style: AppTextStyles.button(color: Colors.white).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      ResponsiveUtils.isMobile(context) ? 14 : 16,
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  context
                      .read<ServerDiscoveryViewModel>()
                      .runNetworkDiagnostics();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryGray,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  'Network Diagnostics',
                  style: AppTextStyles.button(color: Colors.white).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      ResponsiveUtils.isMobile(context) ? 14 : 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildServerList(
    BuildContext context,
    List<DiscoveredServer> servers,
  ) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s20,
        ),
      ),
      decoration: BoxDecoration(
        color: AppTheme.listBackgroundColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.transparent,
            blurRadius: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
            offset: Offset(
              0,
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s2),
            ),
          ),
        ],
      ),
      child: RefreshIndicator(
        onRefresh: () async {
          // Reset timer and restart discovery
          final viewModel = context.read<ServerDiscoveryViewModel>();
          viewModel.resetTimer();
          viewModel.startDiscovery();

          // Wait for discovery to complete or timeout
          await Future.delayed(const Duration(seconds: 1));
        },
        color: AppTheme.primaryGray,
        backgroundColor: AppTheme.listBackgroundColor,
        child: ListView.builder(
          padding: EdgeInsets.all(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
          itemCount: servers.length,
          itemBuilder: (context, index) {
            final server = servers[index];
            return _buildServerCard(server);
          },
        ),
      ),
    );
  }

  Widget _buildServerCard(
    DiscoveredServer server, [
    StateSetter? setModalState,
  ]) {
    return Container(
      margin: EdgeInsets.only(
        bottom: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
      ),
      decoration: BoxDecoration(
        color: AppTheme.serverCardBackgroundColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (setModalState != null) {
              _showServerDetailInBottomSheet(server, setModalState);
            } else {
              _onServerSelected(server);
            }
          },
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
          ),
          child: Padding(
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
            ),
            child: Row(
              children: [
                Container(
                  width: ResponsiveUtils.getResponsiveIconSize(context, 40),
                  height: ResponsiveUtils.getResponsiveIconSize(context, 40),
                  decoration: BoxDecoration(
                    color: AppTheme.serverIconBackgroundColor,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: SvgPicture.asset(
                      'assets/images/server_icon.svg',
                      width: ResponsiveUtils.getResponsiveIconSize(context, 20),
                      height: ResponsiveUtils.getResponsiveIconSize(
                        context,
                        20,
                      ),
                      colorFilter: ColorFilter.mode(
                        AppTheme.textWhite,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        server.name,
                        style:
                            AppTextStyles.body(
                              color: AppTheme.serverNameTextColor,
                            ).copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                AppTextStyles.body().fontSize ?? 16,
                              ),
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s4,
                        ),
                      ),
                      Text(
                        server.port != null
                            ? '${server.ipAddress}:${server.port}'
                            : server.ipAddress,
                        style:
                            AppTextStyles.bodySmall(
                              color: AppTheme.serverIpTextColor,
                            ).copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                AppTextStyles.bodySmall().fontSize ?? 12,
                              ),
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _onServerSelected(DiscoveredServer server) async {
    // Set navigating flag to prevent bottom sheet from showing
    setState(() {
      _isNavigating = true;
    });

    // Close bottom sheet first
    if (_isBottomSheetShowing) {
      Navigator.of(context).pop();
      // Wait for bottom sheet to close
      await Future.delayed(const Duration(milliseconds: 100));
    }

    if (!mounted) return;

    // Stop server discovery when user confirms selection
    final serverDiscoveryViewModel = Provider.of<ServerDiscoveryViewModel>(
      context,
      listen: false,
    );
    serverDiscoveryViewModel.stopDiscovery();

    // Store the selected server
    ServerManager().setSelectedServer(server);

    // Check if this is the last logged in server
    final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);

    final lastLoggedInServer = await loginViewModel.getLastLoggedInServer();
    final isLastLoggedInServer =
        lastLoggedInServer != null &&
        server.ipAddress == lastLoggedInServer.ipAddress &&
        server.port == lastLoggedInServer.port;

    if (!mounted) return;

    if (isLastLoggedInServer) {
      // Check API health for last logged in server
      final apiHealthCheck = await _checkApiHealth(server, loginViewModel);

      if (!mounted) return;

      if (apiHealthCheck) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => NewDashboardScreen()),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const WelcomeScreen()),
        );
      }
    } else {
      // For non-last-logged-in servers, use existing logic
      final isLoggedIn = await loginViewModel.checkLoginStatusAndRefresh();

      if (!mounted) return;

      if (isLoggedIn) {
        // User is already logged in with valid token, go to DashboardScreen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => NewDashboardScreen()),
        );
      } else {
        // No valid token, go to CreateProfileScreen
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const CreateProfileScreen()),
        );
      }
    }
  }

  Widget _buildAddManuallyButton(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isMobile = ResponsiveUtils.isMobile(context);
        final double buttonWidth = isMobile
            ? MediaQuery.of(context).size.width * 0.6
            : MediaQuery.of(context).size.width * 0.42;
        final double borderRadius = ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s12,
        );

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: buttonWidth),
            child: Container(
              width: double.infinity,
              height: ResponsiveUtils.getResponsiveButtonHeight(context),
              decoration: BoxDecoration(
                color: AppTheme.splashButtonBackgroundColor,
                borderRadius: BorderRadius.circular(borderRadius),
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
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(borderRadius),
                child: InkWell(
                  onTap: () {
                    // Set flag first to prevent bottom sheet from showing again
                    setState(() {
                      _isManualEntryDialogShowing = true;
                    });
                    // Small delay to ensure UI is ready
                    Future.delayed(const Duration(milliseconds: 50), () {
                      if (mounted) {
                        _showManualEntryDialog(context);
                      }
                    });
                  },
                  borderRadius: BorderRadius.circular(borderRadius),
                  child: Center(
                    child: Text(
                      'Add Manually',
                      style: AppTextStyles.button(color: AppTheme.textWhite)
                          .copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              AppTextStyles.button().fontSize ?? 16,
                            ),
                            fontWeight: FontWeight.bold,
                          ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _showManualEntryDialog(BuildContext context) {
    final ipController = TextEditingController(text: '192.168.1.4');
    final portController = TextEditingController(text: '8123');
    final isDarkMode = AppTheme.isDarkMode;

    // Flag is already set in the onTap handler, so we don't need to set it again
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(
            horizontal: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
            vertical: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s24,
            ),
          ),
          child: Container(
            width: ResponsiveUtils.isMobile(context)
                ? MediaQuery.of(context).size.width * 0.9
                : MediaQuery.of(context).size.width * 0.5,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
            ),
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
            ),
            decoration: BoxDecoration(
              color: AppTheme.backgroundWhite,
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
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
                      AppSpacing.s4,
                    ),
                  ),
                ),
              ],
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    'Manual Server Entry',
                    style: AppTextStyles.h4(color: AppTheme.serverNameTextColor)
                        .copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            ResponsiveUtils.isMobile(context) ? 20 : 24,
                          ),
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s24,
                    ),
                  ),
                  // IP Address Field
                  TextField(
                    controller: ipController,
                    style:
                        AppTextStyles.body(
                          color: AppTheme.serverNameTextColor,
                        ).copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            16,
                          ),
                        ),
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'IP Address',
                      labelStyle:
                          AppTextStyles.body(
                            color: AppTheme.serverNameTextColor.withOpacity(
                              0.7,
                            ),
                          ).copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              16,
                            ),
                          ),
                      hintText: '192.168.1.4',
                      hintStyle:
                          AppTextStyles.body(
                            color: AppTheme.serverNameTextColor.withOpacity(
                              0.5,
                            ),
                          ).copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              16,
                            ),
                          ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s8,
                          ),
                        ),
                        borderSide: BorderSide(
                          color: AppTheme.textFieldBorderColor,
                          width: 1,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s8,
                          ),
                        ),
                        borderSide: BorderSide(
                          color: AppTheme.textFieldBorderColor,
                          width: 1,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s8,
                          ),
                        ),
                        borderSide: BorderSide(
                          color: AppTheme.textFieldBorderColor,
                          width: 2,
                        ),
                      ),
                      filled: true,
                      fillColor: AppTheme.serverCardBackgroundColor,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                        vertical: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s12,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s16,
                    ),
                  ),
                  // Port Field
                  TextField(
                    controller: portController,
                    style:
                        AppTextStyles.body(
                          color: AppTheme.serverNameTextColor,
                        ).copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            16,
                          ),
                        ),
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Port',
                      labelStyle:
                          AppTextStyles.body(
                            color: AppTheme.serverNameTextColor.withOpacity(
                              0.7,
                            ),
                          ).copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              16,
                            ),
                          ),
                      hintText: '8123',
                      hintStyle:
                          AppTextStyles.body(
                            color: AppTheme.serverNameTextColor.withOpacity(
                              0.5,
                            ),
                          ).copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              16,
                            ),
                          ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s8,
                          ),
                        ),
                        borderSide: BorderSide(
                          color: AppTheme.textFieldBorderColor,
                          width: 1,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s8,
                          ),
                        ),
                        borderSide: BorderSide(
                          color: AppTheme.textFieldBorderColor,
                          width: 1,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s8,
                          ),
                        ),
                        borderSide: BorderSide(
                          color: AppTheme.textFieldBorderColor,
                          width: 2,
                        ),
                      ),
                      filled: true,
                      fillColor: AppTheme.serverCardBackgroundColor,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                        vertical: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s12,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s24,
                    ),
                  ),
                  // Action buttons
                  Row(
                    children: [
                      // Cancel button
                      Expanded(
                        child: Container(
                          height: ResponsiveUtils.getResponsiveButtonHeight(
                            context,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(
                              ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                Navigator.of(context).pop();
                              },
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s12,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Cancel',
                                  style:
                                      AppTextStyles.button(
                                        color: AppTheme.serverIpTextColor,
                                      ).copyWith(
                                        fontSize:
                                            ResponsiveUtils.getResponsiveFontSize(
                                              context,
                                              ResponsiveUtils.isMobile(context)
                                                  ? 14
                                                  : 16,
                                            ),
                                      ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),
                      // Connect button
                      Expanded(
                        child: Container(
                          height: ResponsiveUtils.getResponsiveButtonHeight(
                            context,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.splashButtonBackgroundColor,
                            borderRadius: BorderRadius.circular(
                              ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.shadowColor,
                                blurRadius:
                                    ResponsiveUtils.getResponsiveSpacing(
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
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(
                              ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                            child: InkWell(
                              onTap: () async {
                                final ip = ipController.text.trim();
                                final port =
                                    int.tryParse(portController.text.trim()) ??
                                    8123;

                                // Create server object
                                final server = DiscoveredServer(
                                  name: 'Young Home',
                                  ipAddress: ip,
                                  baseUrl: 'http://$ip:$port',
                                  version: 'Unknown',
                                  locationName: 'Manual Entry',
                                  port: port,
                                );

                                // Set navigating flag to prevent bottom sheet from showing
                                setState(() {
                                  _isNavigating = true;
                                });

                                // Stop server discovery when user confirms selection
                                final serverDiscoveryViewModel = context
                                    .read<ServerDiscoveryViewModel>();
                                serverDiscoveryViewModel.stopDiscovery();

                                // Store the selected server
                                ServerManager().setSelectedServer(server);

                                // Check if this is the last logged in server
                                final loginViewModel = context
                                    .read<LoginViewModel>();

                                final lastLoggedInServer = await loginViewModel
                                    .getLastLoggedInServer();
                                final isLastLoggedInServer =
                                    lastLoggedInServer != null &&
                                    server.ipAddress ==
                                        lastLoggedInServer.ipAddress &&
                                    server.port == lastLoggedInServer.port;

                                // Close dialog first
                                if (mounted) {
                                  setState(() {
                                    _isManualEntryDialogShowing = false;
                                  });
                                }
                                Navigator.of(context).pop();

                                // Wait for dialog to close before navigating
                                await Future.delayed(
                                  const Duration(milliseconds: 100),
                                );

                                if (!mounted) return;

                                if (isLastLoggedInServer) {
                                  // Check API health for last logged in server
                                  final apiHealthCheck = await _checkApiHealth(
                                    server,
                                    loginViewModel,
                                  );

                                  if (!mounted) return;

                                  if (apiHealthCheck) {
                                    Navigator.pushReplacement(
                                      this.context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            NewDashboardScreen(),
                                      ),
                                    );
                                  } else {
                                    Navigator.pushReplacement(
                                      this.context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const WelcomeScreen(),
                                      ),
                                    );
                                  }
                                } else {
                                  // For non-last-logged-in servers, use existing logic
                                  final isLoggedIn = await loginViewModel
                                      .checkLoginStatusAndRefresh();

                                  if (!mounted) return;

                                  if (isLoggedIn) {
                                    // User is already logged in with valid token, go to DashboardScreen
                                    Navigator.pushReplacement(
                                      this.context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            NewDashboardScreen(),
                                      ),
                                    );
                                  } else {
                                    // No valid token, go to CreateProfileScreen
                                    Navigator.pushReplacement(
                                      this.context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const CreateProfileScreen(),
                                      ),
                                    );
                                  }
                                }
                              },
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s12,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.arrow_forward,
                                    color: AppTheme.textWhite,
                                    size: ResponsiveUtils.getResponsiveIconSize(
                                      context,
                                      AppSpacing.s20,
                                    ),
                                  ),
                                  SizedBox(
                                    width: ResponsiveUtils.getResponsiveSpacing(
                                      context,
                                      AppSpacing.s8,
                                    ),
                                  ),
                                  Text(
                                    'Connect',
                                    style:
                                        AppTextStyles.button(
                                          color: AppTheme.textWhite,
                                        ).copyWith(
                                          fontSize:
                                              ResponsiveUtils.getResponsiveFontSize(
                                                context,
                                                AppTextStyles.button()
                                                        .fontSize ??
                                                    16,
                                              ),
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ).then((_) {
      // Dialog closed - reset flag and show bottom sheet if needed
      if (mounted) {
        setState(() {
          _isManualEntryDialogShowing = false;
        });
        // Show bottom sheet again immediately if it was closed without connecting
        // Use a small delay to ensure dialog is fully closed and UI is ready
        Future.delayed(const Duration(milliseconds: 50), () {
          if (mounted) {
            final viewModel = context.read<ServerDiscoveryViewModel>();
            if (viewModel.hasServers &&
                !_isBottomSheetShowing &&
                !_isManualEntryDialogShowing &&
                !_isNavigating) {
              _showServerListBottomSheet(context, viewModel.discoveredServers);
            }
          }
        });
      }
    });
  }

  Widget _buildVersionInfo() {
    return FutureBuilder<PackageInfo>(
      future: PackageInfo.fromPlatform(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return Text(
            'v${snapshot.data!.version}',
            style:
                AppTextStyles.bodySmall(
                  color: AppTheme.splashButtonBackgroundColor,
                ).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 12),
                ),
          );
        } else {
          return const SizedBox.shrink(); // Show nothing while loading
        }
      },
    );
  }

  /// Check API health by calling the /api/ endpoint
  Future<bool> _checkApiHealth(
    DiscoveredServer server,
    LoginViewModel loginViewModel,
  ) async {
    try {
      final tokenData = await loginViewModel.getStoredTokenData();

      if (tokenData == null) {
        return false;
      }

      final accessToken = tokenData['access_token'] as String;
      final baseUrl =
          server.baseUrl ?? 'http://${server.ipAddress}:${server.port ?? 8123}';
      final apiUrl = '$baseUrl/api/';

      final response = await http
          .get(
            Uri.parse(apiUrl),
            headers: {
              'accept': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        try {
          final responseData = jsonDecode(response.body);
          if (responseData['message'] == 'API running.') {
            return true;
          } else {
            return false;
          }
        } catch (e) {
          return false;
        }
      } else if (response.statusCode == 401) {
        // Try to refresh the token
        final refreshSuccess = await _attemptTokenRefresh(loginViewModel);
        if (refreshSuccess) {
          // Retry the API health check with refreshed token
          return await _retryApiHealthCheck(server, loginViewModel);
        } else {
          await _logoutUserInBackground(loginViewModel);
          return false;
        }
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  /// Retry API health check after token refresh
  Future<bool> _retryApiHealthCheck(
    DiscoveredServer server,
    LoginViewModel loginViewModel,
  ) async {
    try {
      final tokenData = await loginViewModel.getStoredTokenData();
      if (tokenData == null) {
        return false;
      }

      final accessToken = tokenData['access_token'] as String;
      final baseUrl =
          server.baseUrl ?? 'http://${server.ipAddress}:${server.port ?? 8123}';
      final apiUrl = '$baseUrl/api/';

      final response = await http
          .get(
            Uri.parse(apiUrl),
            headers: {
              'accept': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        try {
          final responseData = jsonDecode(response.body);
          if (responseData['message'] == 'API running.') {
            return true;
          } else {
            return false;
          }
        } catch (e) {
          return false;
        }
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  /// Attempt to refresh the access token
  Future<bool> _attemptTokenRefresh(LoginViewModel loginViewModel) async {
    try {
      // Use the existing token refresh logic from LoginViewModel
      final refreshSuccess = await loginViewModel.checkLoginStatusAndRefresh();
      return refreshSuccess;
    } catch (e) {
      return false;
    }
  }

  /// Logout user in background without showing UI
  Future<void> _logoutUserInBackground(LoginViewModel loginViewModel) async {
    try {
      // Clear stored token data
      await loginViewModel.clearStoredTokenData();
    } catch (e) {
      // Error during background logout
    }
  }
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:young_home/screens/create_profile_screen.dart';
import 'package:young_home/screens/welcome_screen.dart';

import '../models/discovered_server.dart';
import '../screens/dashboard_screen.dart';
import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/login_viewmodel.dart';
import '../viewmodels/server_discovery_viewmodel.dart';

class ServerConnectionConfirmationDialog extends StatefulWidget {
  final DiscoveredServer server;

  const ServerConnectionConfirmationDialog({super.key, required this.server});

  @override
  State<ServerConnectionConfirmationDialog> createState() =>
      _ServerConnectionConfirmationDialogState();
}

class _ServerConnectionConfirmationDialogState
    extends State<ServerConnectionConfirmationDialog> {
  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s16,
        ),
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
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
          color: AppTheme.discoveryPopupBackground,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s8,
              ),
              offset: Offset(
                0,
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s4),
              ),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header spacing - reduced for mobile
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  ResponsiveUtils.isMobile(context)
                      ? AppSpacing.s8
                      : AppSpacing.s16,
                ),
              ),

              // Title
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                child: Text(
                  'Connect to Hub?',
                  style: AppTextStyles.h4(color: AppTheme.textColor).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      ResponsiveUtils.isMobile(context) ? 20 : 24,
                    ),
                  ),
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  ResponsiveUtils.isMobile(context)
                      ? AppSpacing.s8
                      : AppSpacing.s16,
                ),
              ),

              // Question text
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                child: Text(
                  'Do you want to connect to this hub?',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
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
                  ResponsiveUtils.isMobile(context)
                      ? AppSpacing.s16
                      : AppSpacing.s32,
                ),
              ),

              // Server information card
              Container(
                margin: EdgeInsets.symmetric(
                  horizontal: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                padding: EdgeInsets.all(
                  ResponsiveUtils.getResponsiveSpacing(
                    context,
                    ResponsiveUtils.isMobile(context)
                        ? AppSpacing.s16
                        : AppSpacing.s24,
                  ),
                ),
                decoration: BoxDecoration(
                  color: AppTheme.serverCardBackground,
                  borderRadius: BorderRadius.circular(
                    ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s12,
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s4,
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
                child: Column(
                  children: [
                    // Server icon
                    Container(
                      width: ResponsiveUtils.getResponsiveIconSize(
                        context,
                        ResponsiveUtils.isMobile(context) ? 32 : 36,
                      ),
                      height: ResponsiveUtils.getResponsiveIconSize(
                        context,
                        ResponsiveUtils.isMobile(context) ? 32 : 36,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.serverIconBackground,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: SvgPicture.asset(
                          'assets/icons/server_list_icon.svg',
                          width: ResponsiveUtils.getResponsiveIconSize(
                            context,
                            ResponsiveUtils.isMobile(context) ? 20 : 24,
                          ),
                          height: ResponsiveUtils.getResponsiveIconSize(
                            context,
                            ResponsiveUtils.isMobile(context) ? 20 : 24,
                          ),
                          colorFilter: ColorFilter.mode(
                            AppTheme.serverIconColor,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),

                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        ResponsiveUtils.isMobile(context)
                            ? AppSpacing.s8
                            : AppSpacing.s16,
                      ),
                    ),

                    // Server name
                    Text(
                      widget.server.name,
                      style: AppTextStyles.body(color: AppTheme.textColor)
                          .copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              ResponsiveUtils.isMobile(context) ? 16 : 18,
                            ),
                            fontWeight: FontWeight.bold,
                          ),
                    ),

                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        ResponsiveUtils.isMobile(context)
                            ? AppSpacing.s4
                            : AppSpacing.s8,
                      ),
                    ),

                    // IP address with port
                    Text(
                      widget.server.port != null
                          ? '${widget.server.ipAddress}:${widget.server.port}'
                          : widget.server.ipAddress,
                      style: AppTextStyles.bodySmall(color: AppTheme.textColor)
                          .copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              ResponsiveUtils.isMobile(context) ? 14 : 16,
                            ),
                          ),
                    ),
                  ],
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  ResponsiveUtils.isMobile(context)
                      ? AppSpacing.s24
                      : AppSpacing.s48,
                ),
              ),

              // Action buttons
              Padding(
                padding: EdgeInsets.only(
                  left: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                  right: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                  bottom: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                child: Row(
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
                            onTap: () => Navigator.of(context).pop(),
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
                                      color: AppTheme.popupButtonColor,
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

                    // Confirm button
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
                            onTap: () async {
                              // Stop server discovery when user confirms selection
                              final serverDiscoveryViewModel =
                                  Provider.of<ServerDiscoveryViewModel>(
                                    context,
                                    listen: false,
                                  );
                              serverDiscoveryViewModel.stopDiscovery();

                              // Store the selected server
                              ServerManager().setSelectedServer(widget.server);

                              // Check if this is the last logged in server
                              final loginViewModel =
                                  Provider.of<LoginViewModel>(
                                    context,
                                    listen: false,
                                  );

                              final lastLoggedInServer = await loginViewModel
                                  .getLastLoggedInServer();
                              final isLastLoggedInServer =
                                  lastLoggedInServer != null &&
                                  widget.server.ipAddress ==
                                      lastLoggedInServer.ipAddress &&
                                  widget.server.port == lastLoggedInServer.port;

                              if (isLastLoggedInServer) {
                                // Check API health for last logged in server
                                final apiHealthCheck = await _checkApiHealth(
                                  widget.server,
                                  loginViewModel,
                                );

                                if (apiHealthCheck) {
                                  Navigator.of(context).pop();
                                  if (mounted) {
                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const DashboardScreen(),
                                      ),
                                    );
                                  }
                                } else {
                                  if (mounted) {
                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const WelcomeScreen(),
                                      ),
                                    );
                                  }
                                }
                              } else {
                                Navigator.of(context).pop();
                                // For non-last-logged-in servers, use existing logic
                                final isLoggedIn = await loginViewModel
                                    .checkLoginStatusAndRefresh();

                                if (isLoggedIn) {
                                  // User is already logged in with valid token, go to DashboardScreen
                                  if (mounted) {
                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const DashboardScreen(),
                                      ),
                                    );
                                  }
                                } else {
                                  // No valid token, go to CreateProfileScreen
                                  if (mounted) {
                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const CreateProfileScreen(),
                                      ),
                                    );
                                  }
                                }
                              }
                            },
                            borderRadius: BorderRadius.circular(
                              ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                'Confirm',
                                style:
                                    AppTextStyles.button(
                                      color: AppTheme.popupButtonColor,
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
        // ❌ No token data available for API health check');
        return false;
      }

      final accessToken = tokenData['access_token'] as String;
      final baseUrl =
          widget.server.baseUrl ??
          'http://${widget.server.ipAddress}:${widget.server.port ?? 8123}';
      final apiUrl = '$baseUrl/api/';

      // 🔍 Making API health check request to: $apiUrl');

      final response = await http
          .get(
            Uri.parse(apiUrl),
            headers: {
              'accept': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 10));

      // 🔍 API health check response status: ${response.statusCode}');
      // 🔍 API health check response body: ${response.body}');

      if (response.statusCode == 200) {
        try {
          final responseData = jsonDecode(response.body);
          if (responseData['message'] == 'API running.') {
            // ✅ API health check successful - API is running');
            return true;
          } else {
            return false;
          }
        } catch (e) {
          // ❌ API health check failed - invalid JSON response: $e');
          return false;
        }
      } else if (response.statusCode == 401) {
        // Try to refresh the token
        final refreshSuccess = await _attemptTokenRefresh(loginViewModel);
        if (refreshSuccess) {
          // ✅ Token refresh successful, retrying API health check');
          // Retry the API health check with refreshed token
          return await _retryApiHealthCheck(server, loginViewModel);
        } else {
          // ❌ Token refresh failed, logging out user in background');
          await _logoutUserInBackground(loginViewModel);
          return false;
        }
      } else {
        return false;
      }
    } catch (e) {
      // 💥 Error during API health check: $e');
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
        // ❌ No token data available after refresh');
        return false;
      }

      final accessToken = tokenData['access_token'] as String;
      final baseUrl =
          widget.server.baseUrl ??
          'http://${widget.server.ipAddress}:${widget.server.port ?? 8123}';
      final apiUrl = '$baseUrl/api/';

      // 🔍 Retrying API health check request to: $apiUrl');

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
            // ✅ Retry API health check successful - API is running');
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
      // 💥 Error during retry API health check: $e');
      return false;
    }
  }

  /// Attempt to refresh the access token
  Future<bool> _attemptTokenRefresh(LoginViewModel loginViewModel) async {
    try {
      // 🔄 Attempting token refresh in dialog...');

      // Use the existing token refresh logic from LoginViewModel
      final refreshSuccess = await loginViewModel.checkLoginStatusAndRefresh();

      if (refreshSuccess) {
        // ✅ Token refresh successful in dialog');
        return true;
      } else {
        // ❌ Token refresh failed in dialog');
        return false;
      }
    } catch (e) {
      // 💥 Error during token refresh in dialog: $e');
      return false;
    }
  }

  /// Logout user in background without showing UI
  Future<void> _logoutUserInBackground(LoginViewModel loginViewModel) async {
    try {
      // 🚪 Logging out user in background from dialog...');

      // Clear stored token data
      await loginViewModel.clearStoredTokenData();

      // ✅ User logged out successfully in background from dialog');
    } catch (e) {
      // 💥 Error during background logout from dialog: $e');
    }
  }
}

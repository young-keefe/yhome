import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/login_viewmodel.dart';
import '../widgets/add_device_method_dialog.dart';
import '../widgets/device_discovery_confirmation_dialog.dart';
import '../widgets/zha_device_onboarding_dialog.dart';
import 'new_dashboard_screen.dart';

// Device model for API response
class Device {
  final String entityId;
  final String state;
  final String friendlyName;
  final String deviceType; // switch, sensor, climate
  final String? flowId;
  final String? handler;
  final String? stepId;
  final String? host; // IP address or hostname

  Device({
    required this.entityId,
    required this.state,
    required this.friendlyName,
    required this.deviceType,
    this.flowId,
    this.handler,
    this.stepId,
    this.host,
  });

  factory Device.fromJson(Map<String, dynamic> json) {
    final entityId = json['entity_id'] as String;
    final deviceType = entityId
        .split('.')
        .first; // Extract prefix (switch, sensor, climate)
    final friendlyName =
        json['attributes']?['friendly_name'] as String? ?? entityId;

    return Device(
      entityId: entityId,
      state: json['state'] as String,
      friendlyName: friendlyName,
      deviceType: deviceType,
    );
  }
}

class DetectedDevicesScreen extends StatefulWidget {
  const DetectedDevicesScreen({super.key});

  @override
  State<DetectedDevicesScreen> createState() => _DetectedDevicesScreenState();
}

class _DetectedDevicesScreenState extends State<DetectedDevicesScreen> {
  List<Device> _detectedDevices = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    // Set status bar style
    AppTheme.updateStatusBarStyle();

    // Fetch discovered integrations and devices when screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchDiscoveredIntegrations();
    });
  }

  /// Fetch discovered integrations and devices using WebSocket
  Future<void> _fetchDiscoveredIntegrations() async {
    try {
      // === FETCHING DISCOVERED INTEGRATIONS ===');

      final loginViewModel = Provider.of<LoginViewModel>(
        context,
        listen: false,
      );
      final tokenData = await loginViewModel.getStoredTokenData();

      if (tokenData == null) {
        // ❌ No token data available for WebSocket');
        setState(() {
          _errorMessage = 'No authentication token available';
          _isLoading = false;
        });
        return;
      }

      final accessToken = tokenData['access_token'] as String;

      // Initialize WebSocket connection
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) {
        // ❌ WebSocket connection failed');
        setState(() {
          _errorMessage = 'Failed to connect to WebSocket';
          _isLoading = false;
        });
        return;
      }

      // ✅ WebSocket connected successfully');

      // Send config_entries/flow/progress command
      final response = await websocket.sendCommand(
        'config_entries/flow/progress',
        {'id': 5, 'type': 'config_entries/flow/progress'},
      );

      // 🔍 WebSocket response received: ${response != null}');

      // Subscribe to config_entries/subscribe
      // 🔔 Subscribing to config_entries/subscribe');
      final subscribeResponse = await websocket.sendCommand(
        'config_entries/subscribe',
        {'id': 6, 'type': 'config_entries/subscribe'},
      );

      // 🔔 Subscribe response: $subscribeResponse');

      if (response != null && response['success'] == true) {
        try {
          final result = response['result'] as List<dynamic>?;
          // 🔍 Received ${result?.length ?? 0} flows from WebSocket');
          // 🔍 Full response: $response');

          // Parse flows and extract device information
          final List<Device> devices = [];

          if (result != null) {
            for (final flow in result) {
              try {
                final flowId = flow['flow_id'] as String? ?? '';
                final handler = flow['handler'] as String? ?? 'unknown';
                final context = flow['context'] as Map<String, dynamic>?;
                final titlePlaceholders =
                    context?['title_placeholders'] as Map<String, dynamic>?;

                // Extract device name and host from title_placeholders
                final name =
                    titlePlaceholders?['name']?.toString() ??
                    titlePlaceholders?['host']?.toString() ??
                    handler;
                final host = titlePlaceholders?['host']?.toString();

                // Determine device type from handler
                String deviceType = 'sensor';
                if (handler.toLowerCase().contains('switch') ||
                    handler.toLowerCase().contains('light')) {
                  deviceType = 'switch';
                } else if (handler.toLowerCase().contains('climate') ||
                    handler.toLowerCase().contains('thermostat')) {
                  deviceType = 'climate';
                }

                final stepId = flow['step_id'] as String? ?? '';

                // Create device from flow data
                final device = Device(
                  entityId: 'discovered.${handler.toLowerCase()}.${flowId}',
                  state: 'available',
                  friendlyName: name,
                  deviceType: deviceType,
                  flowId: flowId,
                  handler: handler,
                  stepId: stepId,
                  host: host,
                );

                devices.add(device);
              } catch (e) {
                // ❌ Error parsing flow: $e');
              }
            }
          }

          // 🔍 Total discovered devices: ${devices.length}');

          setState(() {
            _detectedDevices = devices;
            _isLoading = false;
            _errorMessage = null;
          });

          // Disconnect WebSocket after fetching
          websocket.disconnect();
        } catch (e) {
          // ❌ Error parsing WebSocket response: $e');
          setState(() {
            _errorMessage = 'Failed to parse discovered data';
            _isLoading = false;
          });
          websocket.disconnect();
        }
      } else {
        // ❌ WebSocket command failed: ${response?['error']}');
        setState(() {
          _errorMessage = 'Failed to fetch discovered devices';
          _isLoading = false;
        });
        websocket.disconnect();
      }
    } catch (e) {
      // 💥 Error during WebSocket fetch: $e');
      setState(() {
        _errorMessage = 'Network error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: ResponsiveUtils.getResponsiveContainerWidth(
                    context,
                  ),
                ),
                child: SingleChildScrollView(
                  padding: ResponsiveUtils.getResponsiveHorizontalPadding(
                    context,
                  ),
                  child: Column(
                    children: [
                      SizedBox(height: AppSpacing.s64),

                      // Page indicator
                      _buildPageIndicator(),

                      SizedBox(height: AppSpacing.s48),

                      // Title
                      Text(
                        'Detected Devices',
                        style: AppTextStyles.h2(
                          color: AppTheme.createProfileTitleColor,
                        ).copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            AppTextStyles.h2().fontSize ?? 36,
                          ),
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),

                      SizedBox(height: AppSpacing.s48),

                      // Devices Grid
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.5,
                        child: Container(
                          padding: EdgeInsets.all(
                            ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s16,
                            ),
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.backgroundWhite,
                            borderRadius: BorderRadius.circular(
                              ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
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
                          child: _buildDevicesContent(),
                        ),
                      ),

                      SizedBox(height: AppSpacing.s48),

                      // Finish Onboarding Button
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final bool isMobile =
                              ResponsiveUtils.isMobile(context);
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
                                  borderRadius:
                                      BorderRadius.circular(borderRadius),
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppTheme.shadowColor,
                                      blurRadius: ResponsiveUtils
                                          .getResponsiveSpacing(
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
                                  borderRadius:
                                      BorderRadius.circular(borderRadius),
                                  child: InkWell(
                                    onTap: () {
                                      // Navigate to dashboard screen
                                      Navigator.pushAndRemoveUntil(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              const NewDashboardScreen(),
                                        ),
                                        (route) => false,
                                      );
                                    },
                                    borderRadius:
                                        BorderRadius.circular(borderRadius),
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.arrow_forward,
                                            color: AppTheme.textWhite,
                                            size: ResponsiveUtils
                                                .getResponsiveIconSize(
                                              context,
                                              AppSpacing.s20,
                                            ),
                                          ),
                                          SizedBox(
                                            width: ResponsiveUtils
                                                .getResponsiveSpacing(
                                              context,
                                              AppSpacing.s8,
                                            ),
                                          ),
                                          Text(
                                            'Finish Onboarding',
                                            style: AppTextStyles.button(
                                              color: AppTheme.textWhite,
                                            ).copyWith(
                                              fontSize: ResponsiveUtils
                                                  .getResponsiveFontSize(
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
                            ),
                          );
                        },
                      ),

                      SizedBox(height: AppSpacing.s48),
                    ],
                  ),
                ),
              ),
            ),

            // Floating Add Device Button
            // Positioned(
            //   bottom: screenHeight * 0.05, // Above bottom navigation
            //   right: screenWidth * 0.05,
            //   child: _buildAddDeviceButton(context, screenHeight, screenWidth),
            // ),
          ],
        ),
      ),
    );
  }

  /// Build devices content based on loading state
  Widget _buildDevicesContent() {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(
            AppTheme.progressIndicatorHighlighted,
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: ResponsiveUtils.getResponsiveIconSize(
                context,
                AppSpacing.s48,
              ),
              color: AppTheme.createProfileIconColor,
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            Text(
              _errorMessage!,
              style: AppTextStyles.body(
                color: AppTheme.createProfileHintColor,
              ).copyWith(
                fontSize: ResponsiveUtils.getResponsiveFontSize(
                  context,
                  AppTextStyles.body().fontSize ?? 14,
                ),
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            ElevatedButton(
              onPressed: _fetchDiscoveredIntegrations,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.splashButtonBackgroundColor,
                foregroundColor: AppTheme.textWhite,
              ),
              child: Text(
                'Retry',
                style: AppTextStyles.button(
                  color: AppTheme.textWhite,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_detectedDevices.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.device_hub_outlined,
              size: ResponsiveUtils.getResponsiveIconSize(
                context,
                AppSpacing.s48,
              ),
              color: AppTheme.createProfileIconColor,
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            Text(
              'No devices found',
              style: AppTextStyles.body(
                color: AppTheme.createProfileTitleColor,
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
            Text(
              'No switch, sensor, or climate devices detected\n(excluding backup sensors)',
              style: AppTextStyles.bodySmall(
                color: AppTheme.createProfileHintColor,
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
      );
    }

    return GridView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s12,
        ),
        mainAxisSpacing: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s12,
        ),
        childAspectRatio: 1,
      ),
      itemCount: _detectedDevices.length,
      itemBuilder: (context, index) {
        final device = _detectedDevices[index];
        return _buildDeviceCard(device);
      },
    );
  }

  /// Build individual device card
  Widget _buildDeviceCard(Device device) {
    IconData deviceIcon;
    Color deviceColor;

    // Choose icon and color based on device type
    switch (device.deviceType) {
      case 'switch':
        deviceIcon = Icons.toggle_on;
        deviceColor = device.state == 'on' ? Colors.green : AppTheme.textColor;
        break;
      case 'sensor':
        deviceIcon = Icons.sensors;
        deviceColor = AppTheme.textColor;
        break;
      case 'climate':
        deviceIcon = Icons.thermostat;
        deviceColor = AppTheme.textColor;
        break;
      default:
        deviceIcon = Icons.device_hub;
        deviceColor = AppTheme.textColor;
    }

    return GestureDetector(
      onTap: () {
        // Show confirmation dialog only if step_id is discovery_confirm
        if (device.stepId == 'discovery_confirm' ||
            device.stepId == 'confirm' ||
            device.stepId == 'choose_setup_strategy') {
          _showDeviceDiscoveryDialog(context, device);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.createProfileInputBgColor,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s12,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.shadowColor,
              blurRadius: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s4,
              ),
              offset: Offset(
                0,
                ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s1,
                ),
              ),
            ),
          ],
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                deviceIcon,
                size: ResponsiveUtils.getResponsiveIconSize(
                  context,
                  AppSpacing.s24,
                ),
                color: deviceColor,
              ),
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s4,
                ),
              ),
              Flexible(
                child: Text(
                  device.friendlyName,
                  style: AppTextStyles.body(
                    color: AppTheme.createProfileTitleColor,
                  ).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      AppTextStyles.body().fontSize ?? 12,
                    ),
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ),
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s2,
                ),
              ),
              Text(
                device.state,
                style: AppTextStyles.bodySmall(
                  color: AppTheme.createProfileHintColor,
                ).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(
                    context,
                    10,
                  ),
                ),
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Show device discovery confirmation dialog
  Future<void> _showDeviceDiscoveryDialog(
    BuildContext context,
    Device device,
  ) async {
    // Get access token for API calls
    final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
    final tokenData = await loginViewModel.getStoredTokenData();

    if (tokenData == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No authentication token available'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final accessToken = tokenData['access_token'] as String;

    // Extract host from device information or use a default
    final host = _extractHostFromDevice(device);

    final result = await showDialog<dynamic>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return DeviceDiscoveryConfirmationDialog(
          deviceName: device.friendlyName,
          deviceHost: host,
          flowId: device.flowId ?? '',
          handler: device.handler ?? '',
          accessToken: accessToken,
        );
      },
    );

    if (result == true || result == 'success') {
      // User confirmed - device setup completed via dialog
      // ✅ User confirmed device setup: ${device.friendlyName}');

      // Refresh devices with WebSocket API after successful onboarding
      if (mounted) {
        // 🔄 Refreshing devices after successful onboarding');
        _fetchDiscoveredIntegrations();
      }
    } else if (result == false) {
      // User ignored the device
      // ❌ User ignored device: ${device.friendlyName}');
    } else if (result == 'invalid_flow') {
      // Invalid flow - device not found
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Discovered Device ${device.friendlyName} is not found',
            ),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 3),
          ),
        );

        // Refresh devices with WebSocket API
        // 🔄 Refreshing devices due to invalid flow');
        _fetchDiscoveredIntegrations();
      }
    }
  }

  /// Extract host information from device data
  String _extractHostFromDevice(Device device) {
    // Return stored host if available
    if (device.host != null && device.host!.isNotEmpty) {
      return device.host!;
    }
    // Fallback to handler or unknown
    return device.handler ?? 'Unknown';
  }

  Widget _buildPageIndicator() {
    final dotSize = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s6,
    );
    final dotSpacing = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s8,
    );
    final dotWidth = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s24,
    );
    final activeDotWidth = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: dotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorUnhighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: dotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorUnhighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: dotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorUnhighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: activeDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorHighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
      ],
    );
  }

  Widget _buildAddDeviceButton(
    BuildContext context,
    double screenHeight,
    double screenWidth,
  ) {
    // Determine if device is tablet based on screen width
    final isTablet = screenWidth > 600;

    // Responsive sizing: 40% for phone, 25% for tablet
    final buttonWidth = isTablet ? screenWidth * 0.25 : screenWidth * 0.4;
    final buttonHeight = screenHeight * 0.06;

    return GestureDetector(
      onTap: () async {
        // Show device method selection dialog
        final result = await showDialog<Map<String, dynamic>>(
          context: context,
          barrierDismissible: true,
          builder: (BuildContext dialogContext) {
            return const AddDeviceMethodDialog();
          },
        );

        if (result == null) return;

        if (result['method'] == 'auto') {
          // Start ZHA device onboarding
          await _startZhaDeviceOnboarding(context);
        } else if (result['method'] == 'manual') {
          // Start manual WiZ device onboarding
          await _startManualDeviceOnboarding(context, result['ip'] as String);
        }
      },
      child: Container(
        width: buttonWidth,
        height: buttonHeight,
        decoration: BoxDecoration(
          color: AppTheme.addDeviceBgColor,
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add,
              color: AppTheme.addDeviceTextColor,
              size: screenWidth * 0.05,
            ),
            SizedBox(width: screenWidth * 0.02),
            Text(
              'Add Device',
              style: AppTextStyles.body(
                color: AppTheme.addDeviceTextColor,
              ).copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  /// Start ZHA device onboarding process
  Future<void> _startZhaDeviceOnboarding(BuildContext context) async {
    try {
      // 🚀 Starting ZHA device onboarding process...');
      
      final loginViewModel = Provider.of<LoginViewModel>(
        context,
        listen: false,
      );
      final tokenData = await loginViewModel.getStoredTokenData();
      
      if (tokenData == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No authentication token available'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      
      final accessToken = tokenData['access_token'] as String;
      
      // Show onboarding dialog
      final result = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return ZhaDeviceOnboardingDialog(
            accessToken: accessToken,
          );
        },
      );
      
      if (result == true) {
        // Device onboarded successfully
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Device onboarded successfully!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
        
        // Refresh device list
        _fetchDiscoveredIntegrations();
      }
    } catch (e) {
      // 💥 Error during ZHA onboarding: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Start manual WiZ device onboarding process
  Future<void> _startManualDeviceOnboarding(
    BuildContext context,
    String ipAddress,
  ) async {

    final loginViewModel = Provider.of<LoginViewModel>(
      context,
      listen: false,
    );
    final tokenData = await loginViewModel.getStoredTokenData();

    if (tokenData == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No authentication token available'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final accessToken = tokenData['access_token'] as String;
    final serverManager = ServerManager();
    final baseUrl = serverManager.getApiBaseUrl();

    // Show progress dialog
    if (!context.mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext progressContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.85,
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
            ),
            decoration: BoxDecoration(
              color: AppTheme.discoveryPopupBackground,
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppTheme.popupButtonColor,
                  ),
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                Text(
                  'Onboarding WiZ device...',
                  style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      },
    );

    try {
      // Step 1: Call /api/config/config_entries/flow with payload
      // 📡 Step 1: Creating flow for WiZ device...');
      final client = HttpClient();
        
        try {
          final uri1 = Uri.parse('$baseUrl/api/config/config_entries/flow');
          final request1 = await client.postUrl(uri1);
          request1.headers.add('Authorization', 'Bearer $accessToken');
          request1.headers.add('Content-Type', 'application/json');
          request1.write(jsonEncode({
            'handler': 'wiz',
            'show_advanced_options': false,
          }));
          
          final response1 = await request1.close();
          final responseBody1 = await response1.transform(utf8.decoder).join();
          // 📡 Step 1 response: $responseBody1');

          final data1 = jsonDecode(responseBody1);
          final flowId = data1['flow_id'] as String?;

          if (flowId == null) {
            throw Exception('No flow_id received');
          }

          // Step 2: Call /api/config/config_entries/flow/{flowId} with IP address
          // 📡 Step 2: Submitting IP address to flow...');
          final uri2 = Uri.parse('$baseUrl/api/config/config_entries/flow/$flowId');
          final request2 = await client.postUrl(uri2);
          request2.headers.add('Authorization', 'Bearer $accessToken');
          request2.headers.add('Content-Type', 'application/json');
          request2.write(jsonEncode({
            'host': ipAddress,
          }));
          
          final response2 = await request2.close();
          final responseBody2 = await response2.transform(utf8.decoder).join();
          // 📡 Step 2 response: $responseBody2');

          // Close progress dialog
          if (context.mounted) {
            Navigator.of(context, rootNavigator: true).pop();
          }

          final data2 = jsonDecode(responseBody2);
          
          if (data2['type'] == 'create_entry') {
            final deviceName = data2['title'] as String? ?? ipAddress;
            
            if (context.mounted) {
              // Show success dialog
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (BuildContext dialogContext) {
                  return Dialog(
                    backgroundColor: Colors.transparent,
                    child: Container(
                      width: MediaQuery.of(context).size.width * 0.85,
                      padding: EdgeInsets.all(
                        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.discoveryPopupBackground,
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle,
                            color: Colors.green,
                            size: ResponsiveUtils.getResponsiveIconSize(context, 64),
                          ),
                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s16,
                            ),
                          ),
                          Text(
                            'Device onboarded successfully!',
                            style: AppTextStyles.h4(color: AppTheme.textColor).copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 20),
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s8,
                            ),
                          ),
                          Text(
                            deviceName,
                            style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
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
                              Navigator.of(dialogContext).pop();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.popupButtonColor,
                              foregroundColor: AppTheme.textColor,
                              padding: EdgeInsets.symmetric(
                                horizontal: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s24,
                                ),
                                vertical: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s12,
                                ),
                              ),
                            ),
                            child: Text(
                              'OK',
                              style: AppTextStyles.body(color: AppTheme.textColor),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            }

            // Refresh device list
            _fetchDiscoveredIntegrations();
          }
        } finally {
          client.close();
        }
      } catch (e) {
        // 💥 Error during manual device onboarding: $e');
        
        // Close progress dialog if still open
        if (context.mounted) {
          Navigator.of(context, rootNavigator: true).pop();
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/login_viewmodel.dart';
import '../widgets/homekit_device_onboarding_dialog.dart';
import '../widgets/app_bottom_sheet.dart';

// HomeKit Device model
class HomeKitDevice {
  final String flowId;
  final String name;
  final String? category;
  final String? uniqueId;
  final String stepId;
  final Map<String, dynamic>? context;

  HomeKitDevice({
    required this.flowId,
    required this.name,
    this.category,
    this.uniqueId,
    required this.stepId,
    this.context,
  });

  factory HomeKitDevice.fromFlow(Map<String, dynamic> flow) {
    final flowId = flow['flow_id'] as String? ?? '';
    final context = flow['context'] as Map<String, dynamic>?;
    final titlePlaceholders = context?['title_placeholders'] as Map<String, dynamic>?;
    
    final name = titlePlaceholders?['name']?.toString() ?? 
                 titlePlaceholders?['category']?.toString() ?? 
                 'HomeKit Device';
    final category = titlePlaceholders?['category']?.toString();
    final uniqueId = context?['unique_id']?.toString();
    final stepId = flow['step_id'] as String? ?? 'pair';

    return HomeKitDevice(
      flowId: flowId,
      name: name,
      category: category,
      uniqueId: uniqueId,
      stepId: stepId,
      context: context,
    );
  }
}

class AvailableHomeKitDevicesScreen extends StatefulWidget {
  const AvailableHomeKitDevicesScreen({super.key});

  @override
  State<AvailableHomeKitDevicesScreen> createState() => _AvailableHomeKitDevicesScreenState();
}

class _AvailableHomeKitDevicesScreenState extends State<AvailableHomeKitDevicesScreen> {
  List<HomeKitDevice> _devices = [];
  bool _isLoading = true;
  String? _errorMessage;
  HomeAssistantWebSocket? _websocket;
  StreamSubscription? _subscription;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _fetchHomeKitDevices();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _refreshTimer?.cancel();
    _websocket?.disconnect();
    super.dispose();
  }

  Future<void> _fetchHomeKitDevices() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Clean up previous connection
      _subscription?.cancel();
      _subscription = null;
      _refreshTimer?.cancel();
      _refreshTimer = null;
      _websocket?.disconnect();
      _websocket = null;

      final loginViewModel = Provider.of<LoginViewModel>(
        context,
        listen: false,
      );
      final tokenData = await loginViewModel.getStoredTokenData();

      if (tokenData == null) {
        setState(() {
          _errorMessage = 'No authentication token available';
          _isLoading = false;
        });
        return;
      }

      final accessToken = tokenData['access_token'] as String;

      // Initialize WebSocket connection (same as detected_devices_screen.dart)
      _websocket = HomeAssistantWebSocket();
      final connected = await _websocket!.connect(accessToken);

      if (!connected) {
        setState(() {
          _errorMessage = 'Failed to connect to WebSocket';
          _isLoading = false;
        });
        return;
      }

      // Send config_entries/flow/progress command (same as detected_devices_screen.dart)
      final response = await _websocket!.sendCommand(
        'config_entries/flow/progress',
        {'id': 5, 'type': 'config_entries/flow/progress'},
      );

      // Subscribe to config_entries/subscribe (same as detected_devices_screen.dart)
      await _websocket!.sendCommand(
        'config_entries/subscribe',
        {'id': 6, 'type': 'config_entries/subscribe'},
      );

      if (response != null && response['success'] == true) {
        try {
        final result = response['result'] as List<dynamic>?;
        final List<HomeKitDevice> devices = [];

        if (result != null) {
            // Use same parsing logic as detected_devices_screen.dart but filter for HomeKit only
          for (final flow in result) {
            try {
                final flowId = flow['flow_id'] as String? ?? '';
                final handler = flow['handler'] as String? ?? 'unknown';
                
              // Only include homekit_controller flows
                if (handler.toLowerCase() == 'homekit_controller') {
                  final context = flow['context'] as Map<String, dynamic>?;
                  final titlePlaceholders =
                      context?['title_placeholders'] as Map<String, dynamic>?;

                  // Extract device name from title_placeholders (same logic as detected_devices_screen)
                  final name =
                      titlePlaceholders?['name']?.toString() ??
                      titlePlaceholders?['host']?.toString() ??
                      titlePlaceholders?['category']?.toString() ??
                      handler;

                  // Create HomeKit device from flow data
                  final device = HomeKitDevice(
                    flowId: flowId,
                    name: name,
                    category: titlePlaceholders?['category']?.toString(),
                    uniqueId: context?['unique_id']?.toString(),
                    stepId: flow['step_id'] as String? ?? '',
                    context: context,
                  );

                devices.add(device);
              }
            } catch (e) {
              // Skip invalid flows
            }
          }
        }

        setState(() {
          _devices = devices;
          _isLoading = false;
            _errorMessage = null;
        });

          // Set up periodic refresh (same approach as detected_devices_screen)
          if (_refreshTimer == null) {
        _setupFlowEventListener();
          }

          // Disconnect WebSocket after fetching (same as detected_devices_screen)
          _websocket?.disconnect();
        } catch (e) {
          setState(() {
            _errorMessage = 'Failed to parse discovered data';
            _isLoading = false;
          });
          _websocket?.disconnect();
        }
      } else {
        setState(() {
          _errorMessage = 'Failed to fetch HomeKit devices';
          _isLoading = false;
        });
        _websocket?.disconnect();
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Network error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  void _setupFlowEventListener() {
    // Cancel any existing timer first
    _refreshTimer?.cancel();
    _refreshTimer = null;

    // Use periodic refresh to discover new HomeKit devices (same approach as detected_devices_screen)
    // This avoids the "Stream has already been listened to" error
    _refreshTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      // Refresh device list periodically to discover new HomeKit devices
      _refreshDeviceList();
    });
  }

  Future<void> _refreshDeviceList() async {
      try {
      final loginViewModel = Provider.of<LoginViewModel>(
        context,
        listen: false,
      );
      final tokenData = await loginViewModel.getStoredTokenData();

      if (tokenData == null) return;

      final accessToken = tokenData['access_token'] as String;

      // Create new WebSocket connection for refresh (same as detected_devices_screen)
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) return;

      // Get existing flows (same as detected_devices_screen)
      final response = await websocket.sendCommand(
        'config_entries/flow/progress',
        {'id': 5, 'type': 'config_entries/flow/progress'},
      );

      if (response != null && response['success'] == true) {
        final result = response['result'] as List<dynamic>?;
        final List<HomeKitDevice> devices = [];

        if (result != null) {
          // Use same parsing logic as detected_devices_screen.dart but filter for HomeKit only
          for (final flow in result) {
            try {
              final flowId = flow['flow_id'] as String? ?? '';
              final handler = flow['handler'] as String? ?? 'unknown';
              
              // Only include homekit_controller flows
              if (handler.toLowerCase() == 'homekit_controller') {
                final context = flow['context'] as Map<String, dynamic>?;
                final titlePlaceholders =
                    context?['title_placeholders'] as Map<String, dynamic>?;

                // Extract device name from title_placeholders (same logic as detected_devices_screen)
                final name =
                    titlePlaceholders?['name']?.toString() ??
                    titlePlaceholders?['host']?.toString() ??
                    titlePlaceholders?['category']?.toString() ??
                    handler;

                // Create HomeKit device from flow data
                final device = HomeKitDevice(
                  flowId: flowId,
                  name: name,
                  category: titlePlaceholders?['category']?.toString(),
                  uniqueId: context?['unique_id']?.toString(),
                  stepId: flow['step_id'] as String? ?? '',
                  context: context,
                );

                devices.add(device);
                }
            } catch (e) {
              // Skip invalid flows
            }
          }
        }

        if (mounted) {
          setState(() {
            _devices = devices;
          });
        }
      }

      // Disconnect WebSocket after fetching (same as detected_devices_screen)
      websocket.disconnect();
    } catch (e) {
      // Ignore errors during refresh
      }
  }

  Future<void> _startManualFlow() async {
    try {
      final loginViewModel = Provider.of<LoginViewModel>(
        context,
        listen: false,
      );
      final tokenData = await loginViewModel.getStoredTokenData();

      if (tokenData == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No authentication token available'),
              backgroundColor: AppTheme.createProfileErrorTextColor,
            ),
          );
        }
        return;
      }

      final accessToken = tokenData['access_token'] as String;
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();

      // Initialize manual flow
      final response = await http.post(
        Uri.parse('$baseUrl/api/config/config_entries/flow'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
          'accept': 'application/json',
        },
        body: jsonEncode({
          'handler': 'homekit_controller',
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final flowId = data['flow_id'] as String?;

        if (flowId != null) {
          // Create a device from the flow
          final device = HomeKitDevice(
            flowId: flowId,
            name: 'HomeKit Device',
            stepId: data['step_id'] as String? ?? 'user',
          );

          // Open onboarding dialog
          await _openOnboardingDialog(device, accessToken);
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to start manual flow: ${response.statusCode}'),
              backgroundColor: AppTheme.createProfileErrorTextColor,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: AppTheme.createProfileErrorTextColor,
          ),
        );
      }
    }
  }

  Future<void> _openOnboardingDialog(
    HomeKitDevice device,
    String accessToken,
  ) async {
    final result = await showAppBottomSheet<bool>(
      context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) {
        return HomeKitDeviceOnboardingDialog(
          device: device,
          accessToken: accessToken,
          asBottomSheet: true,
        );
      },
    );

    if (result == true) {
      // Refresh device list
      _fetchHomeKitDevices();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s20,
            ),
            vertical: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s24,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Close button
              GestureDetector(
                onTap: () {
                  _websocket?.disconnect();
                  Navigator.of(context).pop();
                },
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Icon(
                    Icons.close,
                    color: AppTheme.createProfileIconColor,
                    size: ResponsiveUtils.getResponsiveIconSize(
                      context,
                      AppSpacing.s24,
                    ),
                  ),
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s32,
                ),
              ),

              // Title
              Center(
                child: Text(
                  'Available HomeKit Devices',
                  style: AppTextStyles.h2(color: AppTheme.createProfileTitleColor),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.visible,
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
              ),

              // Instructional text
              Center(
                child: Text(
                  'Discovered HomeKit devices will appear here.\nYou can also add a device manually.',
                  style: AppTextStyles.body(
                    color: AppTheme.createProfileHintColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s32,
                ),
              ),

              // Add device manually button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _startManualFlow,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.splashButtonBackgroundColor,
                    padding: EdgeInsets.symmetric(
                      vertical: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s16,
                      ),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s12,
                        ),
                      ),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'Add Device Manually',
                    style: AppTextStyles.button(color: AppTheme.textWhite),
                  ),
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s24,
                ),
              ),

              // Devices list
              Expanded(
                child: _buildDevicesList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDevicesList() {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(
            AppTheme.splashButtonBackgroundColor,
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
              size: ResponsiveUtils.getResponsiveIconSize(context, 64),
              color: AppTheme.createProfileErrorTextColor,
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
            ),
            Text(
              _errorMessage!,
              style: AppTextStyles.body(color: AppTheme.createProfileErrorTextColor),
              textAlign: TextAlign.center,
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
            ),
            ElevatedButton(
              onPressed: _fetchHomeKitDevices,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.splashButtonBackgroundColor,
                elevation: 0,
              ),
              child: Text(
                'Retry',
                style: AppTextStyles.button(color: AppTheme.textWhite),
              ),
            ),
          ],
        ),
      );
    }

    if (_devices.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.devices_other,
              size: ResponsiveUtils.getResponsiveIconSize(context, 64),
              color: AppTheme.createProfileHintColor,
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
            ),
            Text(
              'No HomeKit devices found',
              style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
              textAlign: TextAlign.center,
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
            ),
            Text(
              'Make sure your HomeKit device is powered on and in pairing mode',
              style: AppTextStyles.bodySmall(
                color: AppTheme.createProfileHintColor,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchHomeKitDevices,
      color: AppTheme.splashButtonBackgroundColor,
      child: ListView.builder(
        itemCount: _devices.length,
        itemBuilder: (context, index) {
          final device = _devices[index];
          return _buildDeviceCard(device);
        },
      ),
    );
  }

  Widget _buildDeviceCard(HomeKitDevice device) {
    return Container(
      margin: EdgeInsets.only(
        bottom: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
      ),
      decoration: BoxDecoration(
        color: AppTheme.serverCardBackgroundColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        border: Border.all(
          color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
          width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s1),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            final loginViewModel = Provider.of<LoginViewModel>(
              context,
              listen: false,
            );
            final tokenData = await loginViewModel.getStoredTokenData();
            if (tokenData != null) {
              final accessToken = tokenData['access_token'] as String;
              await _openOnboardingDialog(device, accessToken);
            }
          },
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
          ),
          child: Padding(
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
            ),
            child: Row(
              children: [
                // Device icon
                Container(
                  width: ResponsiveUtils.getResponsiveIconSize(context, 48),
                  height: ResponsiveUtils.getResponsiveIconSize(context, 48),
                  decoration: BoxDecoration(
                    color: AppTheme.createProfileInputBgColor,
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                    ),
                  ),
                  child: Icon(
                    Icons.home,
                    color: AppTheme.createProfileIconColor,
                    size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                  ),
                ),
                SizedBox(
                  width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
                ),
                // Device info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.name,
                        style: AppTextStyles.body(
                          color: AppTheme.createProfileTitleColor,
                        )
                            .copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (device.category != null) ...[
                        SizedBox(
                          height: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s4,
                          ),
                        ),
                        Text(
                          device.category!,
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.createProfileHintColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Arrow icon
                Icon(
                  Icons.arrow_forward_ios,
                  color: AppTheme.createProfileIconColor,
                  size: ResponsiveUtils.getResponsiveIconSize(context, 16),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


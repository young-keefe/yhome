import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/home_assistant_websocket.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/login_viewmodel.dart';
import '../widgets/device_discovery_confirmation_dialog.dart';
import '../widgets/app_bottom_sheet.dart';

// Device model for discovered devices
class DiscoveredDevice {
  final String entityId;
  final String state;
  final String friendlyName;
  final String deviceType;
  final String? flowId;
  final String? handler;
  final String? stepId;
  final String? host;

  DiscoveredDevice({
    required this.entityId,
    required this.state,
    required this.friendlyName,
    required this.deviceType,
    this.flowId,
    this.handler,
    this.stepId,
    this.host,
  });
}

class DiscoveredDevicesListScreen extends StatefulWidget {
  const DiscoveredDevicesListScreen({super.key});

  @override
  State<DiscoveredDevicesListScreen> createState() =>
      _DiscoveredDevicesListScreenState();
}

class _DiscoveredDevicesListScreenState
    extends State<DiscoveredDevicesListScreen> {
  List<DiscoveredDevice> _discoveredDevices = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchDiscoveredDevices();
  }

  /// Fetch discovered integrations and devices using WebSocket
  Future<void> _fetchDiscoveredDevices() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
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

      // Initialize WebSocket connection
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) {
        setState(() {
          _errorMessage = 'Failed to connect to WebSocket';
          _isLoading = false;
        });
        return;
      }

      // Send config_entries/flow/progress command
      final response = await websocket.sendCommand(
        'config_entries/flow/progress',
        {'id': 5, 'type': 'config_entries/flow/progress'},
      );

      // Subscribe to config_entries/subscribe
      await websocket.sendCommand(
        'config_entries/subscribe',
        {'id': 6, 'type': 'config_entries/subscribe'},
      );

      if (response != null && response['success'] == true) {
        try {
          final result = response['result'] as List<dynamic>?;

          // Parse flows and extract device information
          final List<DiscoveredDevice> devices = [];

          if (result != null) {
            for (final flow in result) {
              try {
                final flowId = flow['flow_id'] as String? ?? '';
                final handler = flow['handler'] as String? ?? 'unknown';
                final context = flow['context'] as Map<String, dynamic>?;
                final titlePlaceholders =
                    context?['title_placeholders'] as Map<String, dynamic>?;

                // Extract device name and host from title_placeholders
                final name = titlePlaceholders?['name']?.toString() ??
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
                final device = DiscoveredDevice(
                  entityId: 'discovered.${handler.toLowerCase()}.$flowId',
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
                // Skip invalid flows
              }
            }
          }

          setState(() {
            _discoveredDevices = devices;
            _isLoading = false;
            _errorMessage = null;
          });

          // Disconnect WebSocket after fetching
          websocket.disconnect();
        } catch (e) {
          setState(() {
            _errorMessage = 'Failed to parse discovered data';
            _isLoading = false;
          });
          websocket.disconnect();
        }
      } else {
        setState(() {
          _errorMessage = 'Failed to fetch discovered devices';
          _isLoading = false;
        });
        websocket.disconnect();
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Network error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  /// Extract host information from device data
  String _extractHostFromDevice(DiscoveredDevice device) {
    if (device.host != null && device.host!.isNotEmpty) {
      return device.host!;
    }
    return device.handler ?? 'Unknown';
  }

  /// Show device discovery confirmation dialog and start onboarding
  Future<void> _startDeviceOnboarding(
    BuildContext context,
    DiscoveredDevice device,
  ) async {
    final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
    final tokenData = await loginViewModel.getStoredTokenData();

    if (tokenData == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('No authentication token available'),
          backgroundColor: AppTheme.createProfileErrorTextColor,
        ),
      );
      return;
    }

    final accessToken = tokenData['access_token'] as String;
    final host = _extractHostFromDevice(device);

    if (!mounted) return;
    final result = await showAppBottomSheet<dynamic>(
      context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) {
        return DeviceDiscoveryConfirmationDialog(
          deviceName: device.friendlyName,
          deviceHost: host,
          flowId: device.flowId ?? '',
          handler: device.handler ?? '',
          accessToken: accessToken,
          asBottomSheet: true,
        );
      },
    );

    if (result == true || result == 'success') {
      // Refresh devices after successful onboarding
      if (mounted) {
        _fetchDiscoveredDevices();
      }
    } else if (result == 'invalid_flow') {
      // Invalid flow - device not found
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Discovered Device ${device.friendlyName} is not found',
          ),
          backgroundColor: AppTheme.createProfileErrorTextColor,
          duration: const Duration(seconds: 3),
        ),
      );
      _fetchDiscoveredDevices();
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
                onTap: () => Navigator.of(context).pop(),
                child: Icon(
                  Icons.close,
                  color: AppTheme.createProfileIconColor,
                  size: ResponsiveUtils.getResponsiveIconSize(
                    context,
                    AppSpacing.s24,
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
                  'Discovered Devices',
                  style: AppTextStyles.h2(color: AppTheme.createProfileTitleColor),
                  textAlign: TextAlign.center,
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
              ),

              // Subtitle
              Center(
                child: Text(
                  'Tap on a device to start onboarding',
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
              onPressed: _fetchDiscoveredDevices,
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

    if (_discoveredDevices.isEmpty) {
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
              'No discovered devices',
              style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
              textAlign: TextAlign.center,
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
            ),
            Text(
              'Make sure your devices are powered on and discoverable',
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
      onRefresh: _fetchDiscoveredDevices,
      color: AppTheme.splashButtonBackgroundColor,
      child: ListView.builder(
        itemCount: _discoveredDevices.length,
        itemBuilder: (context, index) {
          final device = _discoveredDevices[index];
          return _buildDeviceListItem(device);
        },
      ),
    );
  }

  Widget _buildDeviceListItem(DiscoveredDevice device) {
    // Get icon based on handler/device type
    IconData deviceIcon = Icons.device_hub;
    Color iconColor = AppTheme.createProfileIconColor;

    if (device.handler?.toLowerCase().contains('android') ?? false) {
      deviceIcon = Icons.android;
      iconColor = const Color(0xFF3DDC84); // Android green
    } else if (device.handler?.toLowerCase().contains('cast') ?? false) {
      deviceIcon = Icons.cast;
      iconColor = Colors.blue;
    } else if (device.handler?.toLowerCase().contains('upnp') ?? false) {
      deviceIcon = Icons.router;
      iconColor = Colors.green;
    } else if (device.deviceType == 'switch') {
      deviceIcon = Icons.toggle_on;
      iconColor = AppTheme.createProfileIconColor;
    } else if (device.deviceType == 'sensor') {
      deviceIcon = Icons.sensors;
      iconColor = AppTheme.createProfileIconColor;
    } else if (device.deviceType == 'climate') {
      deviceIcon = Icons.thermostat;
      iconColor = AppTheme.createProfileIconColor;
    }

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
          onTap: () => _startDeviceOnboarding(context, device),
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
                    color: iconColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                    ),
                  ),
                  child: Icon(
                    deviceIcon,
                    color: iconColor,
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
                        device.friendlyName,
                        style: AppTextStyles.body(
                          color: AppTheme.createProfileTitleColor,
                        )
                            .copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (device.handler != null) ...[
                        SizedBox(
                          height: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s4,
                          ),
                        ),
                        Text(
                          device.handler!,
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


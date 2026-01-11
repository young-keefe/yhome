import 'dart:async';

import 'package:flutter/material.dart';

import '../services/home_assistant_websocket.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';

class ZhaDeviceOnboardingDialog extends StatefulWidget {
  final String accessToken;

  const ZhaDeviceOnboardingDialog({super.key, required this.accessToken});

  @override
  State<ZhaDeviceOnboardingDialog> createState() =>
      _ZhaDeviceOnboardingDialogState();
}

class _ZhaDeviceOnboardingDialogState extends State<ZhaDeviceOnboardingDialog> {
  String _statusMessage = 'Keep your device in pairing mode...';
  double _progress = 0.0;
  bool _isLoading = true;
  HomeAssistantWebSocket? _websocket;
  Timer? _monitorTimer;
  String? _deviceName;
  String? _deviceModel;
  String? _deviceManufacturer;
  bool _showingSuccessPopup = false;

  @override
  void initState() {
    super.initState();
    _startOnboarding();
  }

  @override
  void dispose() {
    _monitorTimer?.cancel();
    // Clear the ZHA event callback
    _websocket?.clearZhaEventCallback();
    super.dispose();
  }

  Future<void> _startOnboarding() async {
    try {
      // Initialize WebSocket connection
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(widget.accessToken);

      if (!connected) {
        if (mounted) {
          setState(() {
            _statusMessage = 'Failed to connect to WebSocket';
            _progress = 0.0;
            _isLoading = false;
          });
        }
        return;
      }

      _websocket = websocket;

      // Step 1: Subscribe to ZHA events
      final subscribeResponse = await websocket.sendCommand(
        'subscribe_events',
        {'id': 7, 'type': 'subscribe_events', 'event_type': 'zha_event'},
      );

      if (mounted) {
        setState(() {
          _statusMessage = 'Waiting for device to join network...';
          _progress = 0.3;
        });
      }

      // Step 2: Subscribe to WebSocket events to listen for device events
      _setupWebSocketEventListener(websocket);

      // Step 3: Permit devices for 180 seconds
      final permitResponse = await websocket.sendCommand('zha/devices/permit', {
        'id': 8,
        'type': 'zha/devices/permit',
        'duration': 180,
      });

      if (permitResponse != null && permitResponse['success'] == true) {
        if (mounted) {
          setState(() {
            _statusMessage =
                'Keep device in pairing mode.\nWaiting for device...';
            _progress = 0.5;
          });
        }

        // Start monitoring for device events
        _monitorDeviceEvents(websocket);
      } else {
        if (mounted) {
          setState(() {
            _statusMessage = 'Failed to enable device pairing';
            _progress = 0.0;
            _isLoading = false;
          });
        }
        await Future.delayed(const Duration(seconds: 2));
        if (mounted) {
          Navigator.of(context).pop(false);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Error: ${e.toString()}';
          _progress = 0.0;
          _isLoading = false;
        });
      }
    }
  }

  void _setupWebSocketEventListener(HomeAssistantWebSocket websocket) {

    // Register callback for ZHA events
    websocket.setZhaEventCallback((event) {
      _handleZhaEvent(event);
    });
  }

  void _handleZhaEvent(Map<String, dynamic> event) {
    final eventType = event['type']?.toString();

    if (eventType == 'raw_device_initialized') {
      final deviceInfo = event['device_info'];
      if (deviceInfo != null) {
        final manufacturer = deviceInfo['manufacturer']?.toString() ?? '';
        final model = deviceInfo['model']?.toString() ?? '';
        final deviceName = deviceInfo['name']?.toString();

        if (mounted && _deviceName == null) {
          setState(() {
            _deviceModel = model;
            _deviceManufacturer = manufacturer;
            _deviceName = deviceName ?? '$manufacturer $model';
            _statusMessage = 'Onboarding $manufacturer $model...';
            _progress = 0.7;
          });
        }
      }
    } else if (eventType == 'device_fully_initialized') {
      final deviceInfo = event['device_info'];
      if (deviceInfo != null) {
        final name = deviceInfo['name']?.toString();
        final manufacturer = deviceInfo['manufacturer']?.toString() ?? '';
        final model = deviceInfo['model']?.toString() ?? '';
        final deviceName = name ?? '$manufacturer $model';

        if (mounted && !_showingSuccessPopup) {
          _showingSuccessPopup = true;
          _monitorTimer?.cancel();

          setState(() {
            _statusMessage = 'Device "$deviceName" onboarded successfully!';
            _progress = 1.0;
            _isLoading = false;
            _deviceName = deviceName;
          });

          // Hide progress bar and show success popup
          Future.delayed(const Duration(seconds: 1), () {
            if (mounted) {
              _showSuccessDialog(deviceName);
            }
          });
        }
      }
    }
  }

  void _showSuccessDialog(String deviceName) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        final screenWidth = MediaQuery.of(context).size.width;
        final isDarkMode = AppTheme.isDarkMode;

        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            width: screenWidth * 0.85,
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
                  'Device onboarded Successfully',
                  style: AppTextStyles.h4(color: AppTheme.textColor).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      20,
                    ),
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
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      16,
                    ),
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
                    Navigator.of(context).pop(true);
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

  void _monitorDeviceEvents(HomeAssistantWebSocket websocket) {
    // Poll for device list every 3 seconds
    int pollCount = 0;
    const maxPolls = 60; // 60 * 3 seconds = 180 seconds

    _monitorTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      pollCount++;

      if (pollCount >= maxPolls) {
        timer.cancel();
        if (mounted) {
          setState(() {
            _statusMessage = 'Timeout: No device joined';
            _progress = 0.0;
            _isLoading = false;
          });
        }
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            Navigator.of(context).pop(false);
          }
        });
        return;
      }

      try {
        // Get list of ZHA devices to check for new devices
        final response = await websocket.sendCommand('zha/devices', {
          'id': 9,
          'type': 'zha/devices',
        });


        if (response != null && response['success'] == true) {
          final devices = response['result'] as List<dynamic>?;

          if (devices != null && devices.isNotEmpty) {
            // Check for any eWeLink devices
            for (final device in devices) {
              final manufacturer = device['manufacturer']?.toString();

              if (manufacturer != null &&
                  manufacturer.toLowerCase().contains('ewelink')) {
                final model = device['model']?.toString();
                final name = device['name']?.toString();

                if (mounted && _deviceName == null) {
                  setState(() {
                    _deviceModel = model;
                    _deviceManufacturer = manufacturer;
                    _deviceName = '$manufacturer $model';
                    _statusMessage = 'Onboarding $name...';
                    _progress = 0.7;
                  });
                }

                // Check if device is fully initialized
                final state = device['state']?.toString();
                if (state == 'loaded' || state == 'initialized') {
                  timer.cancel();

                  if (mounted) {
                    setState(() {
                      _statusMessage = 'Device "$name" onboarded successfully!';
                      _progress = 1.0;
                      _isLoading = false;
                      _deviceName = name ?? '$manufacturer $model';
                    });
                  }

                  // Show success and close dialog
                  Future.delayed(const Duration(seconds: 1), () {
                    if (mounted) {
                      Navigator.of(context).pop(true);
                    }
                  });
                  return;
                }
              }
            }
          }
        }
      } catch (e) {
        // Error polling devices
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDarkMode = AppTheme.isDarkMode;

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
            ? MediaQuery.of(context).size.width * 0.85
            : MediaQuery.of(context).size.width * 0.5,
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
            // Title
            Text(
              'Adding Device',
              style: AppTextStyles.h4(color: AppTheme.textColor).copyWith(
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 20),
              ),
            ),

            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s24,
              ),
            ),

            // Progress bar
            LinearProgressIndicator(
              value: _progress,
              backgroundColor: AppTheme.discoveryPopupBackground,
              valueColor: AlwaysStoppedAnimation<Color>(
                AppTheme.popupButtonColor,
              ),
              minHeight: 8,
            ),

            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),

            // Status message
            Text(
              _statusMessage,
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

            // Loading indicator or success message
            if (_isLoading)
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  AppTheme.popupButtonColor,
                ),
              )
            else if (_progress >= 1.0)
              Icon(
                Icons.check_circle,
                color: Colors.green,
                size: ResponsiveUtils.getResponsiveIconSize(context, 48),
              ),
          ],
        ),
      ),
    );
  }
}

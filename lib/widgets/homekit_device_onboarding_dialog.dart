import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../screens/available_homekit_devices_screen.dart';
import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import 'add_device_details_input_dialog.dart';
import 'app_bottom_sheet.dart';

class HomeKitDeviceOnboardingDialog extends StatefulWidget {
  final HomeKitDevice device;
  final String accessToken;
  final bool asBottomSheet;

  const HomeKitDeviceOnboardingDialog({
    super.key,
    required this.device,
    required this.accessToken,
    this.asBottomSheet = false,
  });

  @override
  State<HomeKitDeviceOnboardingDialog> createState() =>
      _HomeKitDeviceOnboardingDialogState();
}

class _HomeKitDeviceOnboardingDialogState
    extends State<HomeKitDeviceOnboardingDialog> {
  bool _isLoading = false;
  String? _error;
  Map<String, dynamic>? _currentFlowData;
  String? _currentStepId;
  String? _currentType;
  TextEditingController? _pairingCodeController;

  @override
  void initState() {
    super.initState();
    _currentFlowData = null;
    _currentStepId = widget.device.stepId;
    _fetchFlowStatus();
  }

  @override
  void dispose() {
    _pairingCodeController?.dispose();
    super.dispose();
  }

  Future<void> _fetchFlowStatus() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url =
          '$baseUrl/api/config/config_entries/flow/${widget.device.flowId}';

      final response = await http
          .get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
          'accept': 'application/json',
        },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // Check for error message
        if (data['message']?.toString() == 'Invalid flow specified') {
          if (mounted) {
            Navigator.of(context).pop('invalid_flow');
          }
          return;
        }

        setState(() {
          _currentFlowData = data;
          _currentStepId = data['step_id']?.toString();
          _currentType = data['type']?.toString();
          _isLoading = false;
        });

        // Handle different step types
        if (_currentStepId == 'pair' && _currentType == 'form') {
          // Pairing form step - initialize controller if not already done
          _pairingCodeController ??= TextEditingController();
          // Form is ready to display, no need to start pairing
        } else if (_currentStepId == 'pair' && _currentType != 'form') {
          // Need to start pairing process
          _pairingCodeController = TextEditingController();
              await _startPairing();
        } else if (_currentStepId == 'user') {
          // Manual flow - device selection step
          // This will be handled in the UI
        } else if (_currentType == 'create_entry') {
          await _handleCreateEntry(data);
        }
      } else {
        setState(() {
          _error = 'Failed to fetch flow status: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _startPairing() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url =
          '$baseUrl/api/config/config_entries/flow/${widget.device.flowId}';

      // POST with empty body to start pairing
      final response = await http
          .post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
          'Content-Type': 'application/json',
          'accept': 'application/json',
        },
        body: jsonEncode({}),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _currentFlowData = data;
          _currentStepId = data['step_id']?.toString();
          _currentType = data['type']?.toString();
          _isLoading = false;
        });

        if (_currentStepId == 'pair') {
          _pairingCodeController = TextEditingController();
        }
      } else {
        setState(() {
          _error = 'Failed to start pairing: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error starting pairing: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _handleSubmitPairingCode(String pairingCode) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Remove dashes/spaces and validate 8 alphanumeric characters
      String cleanCode = pairingCode.replaceAll(RegExp(r'[-\s]'), '');
      if (cleanCode.length != 8) {
        setState(() {
          _error = 'Pairing code must be 8 characters';
          _isLoading = false;
        });
        return;
      }

      // Validate alphanumeric
      if (!RegExp(r'^[a-zA-Z0-9]{8}$').hasMatch(cleanCode)) {
        setState(() {
          _error = 'Pairing code must be 8 alphanumeric characters';
          _isLoading = false;
        });
        return;
      }

      // Send pairing code as-is (8 alphanumeric characters, no formatting)
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url =
          '$baseUrl/api/config/config_entries/flow/${widget.device.flowId}';

      final response = await http
          .post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
          'Content-Type': 'application/json',
          'accept': 'application/json',
        },
            body: jsonEncode({'pairing_code': cleanCode}),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final type = data['type']?.toString();
        final errors = data['errors'] as Map<String, dynamic>?;

        if (errors != null && errors.isNotEmpty) {
          // Handle validation errors
          final errorCode = errors['pairing_code']?.toString() ?? '';
          setState(() {
            _error = _getErrorMessage(errorCode);
            _isLoading = false;
          });
        } else if (type == 'create_entry') {
          await _handleCreateEntry(data);
        } else if (type == 'abort') {
          final reason = data['reason']?.toString();
          setState(() {
            _error = _getAbortMessage(reason);
            _isLoading = false;
          });
        } else {
          // Refresh flow status
          await _fetchFlowStatus();
        }
      } else {
        setState(() {
          _error = 'Failed to submit pairing code: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _handleSelectDevice(String deviceName) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url =
          '$baseUrl/api/config/config_entries/flow/${widget.device.flowId}';

      final response = await http
          .post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
          'Content-Type': 'application/json',
          'accept': 'application/json',
        },
        body: jsonEncode({'device': deviceName}),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final type = data['type']?.toString();

        if (type == 'create_entry') {
          await _handleCreateEntry(data);
        } else {
          await _fetchFlowStatus();
        }
      } else {
        setState(() {
          _error = 'Failed to select device: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<String?> _getDeviceIdFromEntryId(String entryId) async {
    try {
      // Connect to WebSocket
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(widget.accessToken);

      if (!connected) {
        return null;
      }

      try {
        // Get all devices
        final devicesResponse = await websocket.sendCommand(
          'config/device_registry/list',
          {'id': 1, 'type': 'config/device_registry/list'},
        );

        if (devicesResponse != null && devicesResponse['success'] == true) {
          final devicesList = devicesResponse['result'] as List<dynamic>?;

          if (devicesList != null) {
            // Filter devices where entry_id is in config_entries array
            for (final device in devicesList) {
              final deviceData = device as Map<String, dynamic>;
              final configEntries =
                  deviceData['config_entries'] as List<dynamic>?;

              if (configEntries != null && configEntries.contains(entryId)) {
                // Found device associated with this entry_id
                final deviceId = deviceData['id']?.toString();
                return deviceId;
              }
            }
          }
        }
      } finally {
        websocket.disconnect();
      }
    } catch (e) {
      // Error getting device - return null to continue without device ID
    }

    return null;
  }

  Future<void> _handleCreateEntry(Map<String, dynamic> data) async {
    final result = data['result'] as Map<String, dynamic>?;
    if (result == null) {
      setState(() {
        _error = 'Invalid create_entry response';
        _isLoading = false;
      });
      return;
    }

    final entryId = result['entry_id']?.toString();
    if (entryId == null) {
      setState(() {
        _error = 'No entry_id in response';
        _isLoading = false;
      });
      return;
    }

    // Get device name from response (title field)
    final deviceName = data['title']?.toString() ?? 
                      result['title']?.toString() ?? 
                      widget.device.name;

    // Get deviceId from entry_id
    setState(() {
      _isLoading = true;
    });

    final deviceId = await _getDeviceIdFromEntryId(entryId);

    setState(() {
      _isLoading = false;
    });

    // Close the pairing dialog and show add device details dialog
    if (mounted) {
      Navigator.of(context).pop(false);

      // Show add device details dialog to set name and area (same as Zigbee)
      final addResult = await showAppBottomSheet<bool>(
        context,
        isDismissible: false,
        enableDrag: false,
        builder: (sheetContext) {
          return AddDeviceDetailsInputDialog(
            deviceName: deviceName,
            deviceId: deviceId,
            flowId: widget.device.flowId,
            stepId: deviceId != null ? 'update_entry' : 'create_entry',
            asBottomSheet: true,
          );
        },
      );

      // If device was successfully added, close and return success
      if (addResult == true && mounted) {
        Navigator.of(context).pop(true);
      }
    }
  }

  String _getErrorMessage(String errorCode) {
    switch (errorCode) {
      case 'authentication_error':
        return 'Invalid pairing code. Please check the code and try again.';
      case 'max_peers_error':
        return 'Device has reached maximum number of pairings. Unpair from another controller first.';
      case 'accessory_not_found_error':
        return 'Device not found. Ensure it is powered on and on the same network.';
      case 'pairing_failed':
        return 'Pairing failed. Please try again.';
      case 'insecure_setup_code':
        return 'The pairing code is too simple. Please use a more secure code.';
      case 'busy_error':
        return 'Device is busy. Please wait and try again.';
      case 'max_tries_error':
        return 'Too many failed attempts. Please wait before trying again.';
      case 'protocol_error':
        return 'Communication error. Ensure device is in pairing mode.';
      default:
        return 'Error: $errorCode';
    }
  }

  String _getAbortMessage(String? reason) {
    switch (reason) {
      case 'already_configured':
        return 'Device is already configured';
      case 'accessory_not_found_error':
        return 'Device not found. Ensure it is powered on and on the same network.';
      default:
        return 'Setup aborted: ${reason ?? "unknown reason"}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final scrollChild = SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  _currentStepId == 'pair'
                      ? 'Pair With Homekit Device'
                      : 'HomeKit Device Setup',
                  style: AppTextStyles.h2(
                    color: AppTheme.createProfileTitleColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.close,
                  color: AppTheme.createProfileIconColor,
                  size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                ),
                onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
          ),
          if (_isLoading)
            Padding(
              padding: EdgeInsets.all(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
              ),
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  AppTheme.splashButtonBackgroundColor,
                ),
              ),
            )
          else if (_error != null)
            Padding(
              padding: EdgeInsets.all(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
              ),
              child: Text(
                _error!,
                style: AppTextStyles.body(
                  color: AppTheme.createProfileErrorTextColor,
                ),
                textAlign: TextAlign.center,
              ),
            )
          else if (_currentStepId == 'pair')
            _buildPairingStep()
          else if (_currentStepId == 'user')
            _buildUserStep()
          else
            _buildDefaultView(),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.splashButtonBackgroundColor,
                padding: EdgeInsets.symmetric(
                  vertical: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                elevation: 0,
              ),
              child: Text(
                'Close',
                style: AppTextStyles.button(color: AppTheme.textWhite),
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.asBottomSheet) return scrollChild;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
      ),
      child: Container(
        width: ResponsiveUtils.isMobile(context)
            ? MediaQuery.of(context).size.width * 0.9
            : MediaQuery.of(context).size.width * 0.5,
        padding: EdgeInsets.all(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        decoration: BoxDecoration(
          color: AppTheme.backgroundWhite,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
          border: Border.all(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: scrollChild,
      ),
    );
  }

  Widget _buildPairingStep() {
    final descriptionPlaceholders =
        _currentFlowData?['description_placeholders'] as Map<String, dynamic>?;
    final deviceName =
        descriptionPlaceholders?['name']?.toString() ?? widget.device.name;
    final category = descriptionPlaceholders?['category']?.toString() ?? '';

    // Build the description text based on API response structure
    // If description exists in API, use it; otherwise construct it
    String descriptionText = _currentFlowData?['description']?.toString() ?? '';

    if (descriptionText.isEmpty) {
      // Construct description from available data
      descriptionText =
          'HomeKit Device communicates with $deviceName${category.isNotEmpty ? ' ($category)' : ''} over the local area network using a secure encrypted connection without a separate HomeKit Controller or iCloud. Enter your eight-character HomeKit pairing code (8 alphanumeric characters) to use this accessory. This code is usually found on the device itself or in the packaging, often close to a HomeKit bar code, next to the image of a small house.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          descriptionText,
          style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
          textAlign: TextAlign.left,
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
        ),
        TextField(
          controller: _pairingCodeController,
          decoration: InputDecoration(
            labelText: 'Pairing code*',
            hintText: '8 alphanumeric characters',
            filled: true,
            fillColor: AppTheme.createProfileInputBgColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
              ),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
              ),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
              ),
              borderSide: BorderSide.none,
            ),
            helperText: 'Enter your eight-character HomeKit pairing code',
          ),
          keyboardType: TextInputType.text,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
            LengthLimitingTextInputFormatter(8), // 8 alphanumeric characters
          ],
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
        ),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () {
              final code = _pairingCodeController?.text ?? '';
              if (code.isNotEmpty) {
                _handleSubmitPairingCode(code);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.splashButtonBackgroundColor,
              padding: EdgeInsets.symmetric(
                vertical: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
              elevation: 0,
            ),
            child: Text(
              'Submit',
              style: AppTextStyles.button(color: AppTheme.textWhite),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUserStep() {
    final dataSchema = _currentFlowData?['data_schema'] as List<dynamic>?;
    final options = <String, String>{};

    if (dataSchema != null) {
      for (final item in dataSchema) {
        if (item is Map<String, dynamic>) {
          final name = item['name']?.toString();
          if (name == 'device') {
            final itemOptions = item['options'];

            // Handle both Map and List formats for options
            if (itemOptions is Map<String, dynamic>) {
              // Format: {'device1': 'Device 1', 'device2': 'Device 2'}
              itemOptions.forEach((key, value) {
                options[key] = value.toString();
              });
            } else if (itemOptions is List) {
              // Format: [{'value': 'device1', 'label': 'Device 1'}, ...]
              for (final option in itemOptions) {
                if (option is Map<String, dynamic>) {
                  final value = option['value']?.toString();
                  final label = option['label']?.toString() ?? value ?? '';
                  if (value != null) {
                    options[value] = label;
                  }
                }
              }
            }
          }
        }
      }
    }

    if (options.isEmpty) {
      return Text(
        'No devices found',
        style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Select Device',
          style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        ...options.entries.map((entry) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s8,
              ),
            ),
            child: ElevatedButton(
              onPressed: () => _handleSelectDevice(entry.key),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.splashButtonBackgroundColor,
                padding: EdgeInsets.symmetric(
                  vertical: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s12,
                  ),
                ),
                elevation: 0,
              ),
              child: Text(
                entry.value,
                style: AppTextStyles.button(color: AppTheme.textWhite),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildDefaultView() {
    return Column(
      children: [
        Text(
          widget.device.name,
          style: AppTextStyles.body(
            color: AppTheme.createProfileTitleColor,
          ).copyWith(fontWeight: FontWeight.bold),
        ),
        if (widget.device.category != null) ...[
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
          ),
          Text(
            widget.device.category!,
            style: AppTextStyles.bodySmall(
              color: AppTheme.createProfileHintColor,
            ),
          ),
        ],
      ],
    );
  }
}

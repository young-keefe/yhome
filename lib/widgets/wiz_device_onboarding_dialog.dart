import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/wiz_devices_viewmodel.dart';
import 'add_device_details_input_dialog.dart';
import 'app_bottom_sheet.dart';

class WizDeviceOnboardingDialog extends StatefulWidget {
  final WizDevice device;
  final String accessToken;
  final bool asBottomSheet;

  const WizDeviceOnboardingDialog({
    super.key,
    required this.device,
    required this.accessToken,
    this.asBottomSheet = false,
  });

  @override
  State<WizDeviceOnboardingDialog> createState() =>
      _WizDeviceOnboardingDialogState();
}

class _WizDeviceOnboardingDialogState
    extends State<WizDeviceOnboardingDialog> {
  bool _isLoading = false;
  String? _error;
  Map<String, dynamic>? _currentFlowData;
  String? _currentStepId;
  String? _currentType;
  TextEditingController? _ipController;
  String? _selectedDeviceMac;

  @override
  void initState() {
    super.initState();
    _currentFlowData = null;
    _currentStepId = widget.device.stepId;
    _fetchFlowStatus();
  }

  @override
  void dispose() {
    _ipController?.dispose();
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
      final url = '$baseUrl/api/config/config_entries/flow/${widget.device.flowId}';

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
          'accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 15));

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
        if (_currentStepId == 'user') {
          _ipController = TextEditingController();
        } else if (_currentStepId == 'discovery_confirm') {
          // Auto-confirm discovery
          await _handleConfirmDiscovery();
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

  Future<void> _handleConfirmDiscovery() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url = '$baseUrl/api/config/config_entries/flow/${widget.device.flowId}';

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
          'Content-Type': 'application/json',
          'accept': 'application/json',
        },
        body: jsonEncode({}),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final type = data['type']?.toString();

        if (type == 'create_entry') {
          await _handleCreateEntry(data);
        } else {
          // Refresh flow status
          await _fetchFlowStatus();
        }
      } else {
        setState(() {
          _error = 'Failed to confirm discovery: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error confirming discovery: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _handleSubmitUserStep(String? ipAddress) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url = '$baseUrl/api/config/config_entries/flow/${widget.device.flowId}';

      final payload = <String, dynamic>{};
      if (ipAddress != null && ipAddress.isNotEmpty) {
        payload['host'] = ipAddress;
      } else {
        payload['host'] = '';
      }

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
          'Content-Type': 'application/json',
          'accept': 'application/json',
        },
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final type = data['type']?.toString();
        final stepId = data['step_id']?.toString();
        final errors = data['errors'] as Map<String, dynamic>?;

        if (errors != null && errors.isNotEmpty) {
          // Handle validation errors
          final errorMessage = errors['base']?.toString() ?? 
                              errors.values.first?.toString() ?? 
                              'Validation error';
          setState(() {
            _error = _getErrorMessage(errorMessage);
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
        } else if (stepId == 'pick_device') {
          // Show device selection
          setState(() {
            _currentFlowData = data;
            _currentStepId = stepId;
            _currentType = type;
            _isLoading = false;
          });
        } else {
          // Refresh flow status
          await _fetchFlowStatus();
        }
      } else {
        setState(() {
          _error = 'Failed to submit: ${response.statusCode}';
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

  Future<void> _handlePickDevice(String deviceMac) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url = '$baseUrl/api/config/config_entries/flow/${widget.device.flowId}';

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer ${widget.accessToken}',
          'Content-Type': 'application/json',
          'accept': 'application/json',
        },
        body: jsonEncode({'device': deviceMac}),
      ).timeout(const Duration(seconds: 30));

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

    // Get device details from entry_id
    final deviceId = await _getDeviceIdFromEntryId(entryId);
    
    if (mounted) {
      Navigator.of(context).pop();
      
      // Show add device details dialog
      final addResult = await showAppBottomSheet<bool>(
        context,
        isDismissible: false,
        enableDrag: false,
        builder: (sheetContext) {
          return AddDeviceDetailsInputDialog(
            deviceId: deviceId,
            flowId: widget.device.flowId,
            stepId: 'update_entry',
            asBottomSheet: true,
          );
        },
      );

      if (addResult == true && mounted) {
        Navigator.of(context).pop('success');
      }
    }
  }

  Future<String?> _getDeviceIdFromEntryId(String entryId) async {
    try {
      // Connect to WebSocket to get device registry
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(widget.accessToken);
      
      if (!connected) {
        return null;
      }

      // Get device registry list
      final response = await websocket.sendCommand(
        'config/device_registry/list',
        {
          'id': 200,
          'type': 'config/device_registry/list',
        },
      );

      if (response != null && response['success'] == true) {
        final devices = response['result'] as List<dynamic>?;
        if (devices != null) {
          for (final device in devices) {
            if (device is Map<String, dynamic>) {
              final configEntries = device['config_entries'] as List<dynamic>?;
              if (configEntries != null && configEntries.contains(entryId)) {
                return device['id']?.toString();
              }
            }
          }
        }
      }

      websocket.disconnect();
    } catch (e) {
      // Handle error
    }
    
    return null;
  }

  String _getErrorMessage(String errorCode) {
    switch (errorCode) {
      case 'no_ip':
        return 'Please enter a valid IP address';
      case 'bulb_time_out':
        return 'Cannot connect to device. Ensure it is powered on and on the network.';
      case 'cannot_connect':
        return 'Connection refused. Check IP address and network connectivity.';
      case 'no_wiz_light':
        return 'Device is not a WiZ light';
      default:
        return 'Error: $errorCode';
    }
  }

  String _getAbortMessage(String? reason) {
    switch (reason) {
      case 'already_configured':
        return 'Device is already configured';
      case 'no_devices_found':
        return 'No WiZ devices found. Ensure devices are powered on and on the same network.';
      default:
        return 'Setup aborted: ${reason ?? "unknown reason"}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = _buildContent(context);
    if (widget.asBottomSheet) return content;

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
        child: content,
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'WiZ Device Setup',
            style: AppTextStyles.h2(color: AppTheme.createProfileTitleColor),
            textAlign: TextAlign.center,
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s24,
            ),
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
          else if (_currentStepId == 'user')
            _buildUserStep()
          else if (_currentStepId == 'pick_device')
            _buildPickDeviceStep()
          else
            _buildDefaultView(),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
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
  }

  Widget _buildUserStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Enter IP Address',
          style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
        ),
        Text(
          'If you leave the IP Address empty, discovery will be used to find devices.',
          style: AppTextStyles.bodySmall(
            color: AppTheme.createProfileHintColor,
          ),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        TextField(
          controller: _ipController,
          decoration: InputDecoration(
            labelText: 'IP Address',
            hintText: '192.168.1.100',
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
          ),
          keyboardType: TextInputType.number,
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => _handleSubmitUserStep(_ipController?.text),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.splashButtonBackgroundColor,
              padding: EdgeInsets.symmetric(
                vertical: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
            ),
            child: Text(
              'Continue',
              style: AppTextStyles.button(color: AppTheme.textWhite),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPickDeviceStep() {
    final dataSchema = _currentFlowData?['data_schema'] as List<dynamic>?;
    final options = <String, String>{};

    if (dataSchema != null) {
      for (final item in dataSchema) {
        if (item is Map<String, dynamic>) {
          final name = item['name']?.toString();
          if (name == 'device') {
            final itemOptions = item['options'] as Map<String, dynamic>?;
            if (itemOptions != null) {
              itemOptions.forEach((key, value) {
                options[key] = value.toString();
              });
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
              bottom: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
            ),
            child: ElevatedButton(
              onPressed: () => _handlePickDevice(entry.key),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.splashButtonBackgroundColor,
                padding: EdgeInsets.symmetric(
                  vertical: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s12,
                  ),
                ),
              ),
              child: Text(
                entry.value,
                style: AppTextStyles.button(color: AppTheme.textWhite),
              ),
            ),
          );
        }).toList(),
      ],
    );
  }

  Widget _buildDefaultView() {
    final deviceName = widget.device.deviceName ?? 'WiZ Device';
    final deviceHost = widget.device.deviceHost ?? 'Unknown IP';

    return Column(
      children: [
        Text(
          deviceName,
          style: AppTextStyles.body(color: AppTheme.createProfileTitleColor)
              .copyWith(fontWeight: FontWeight.bold),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
        ),
        Text(
          deviceHost,
          style: AppTextStyles.bodySmall(
            color: AppTheme.createProfileHintColor,
          ),
        ),
      ],
    );
  }
}


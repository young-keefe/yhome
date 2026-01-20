import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import 'add_device_details_input_dialog.dart';

class DeviceDiscoveryConfirmationDialog extends StatefulWidget {
  final String deviceName;
  final String deviceHost;
  final String flowId;
  final String handler;
  final String? accessToken;
  final bool asBottomSheet;

  const DeviceDiscoveryConfirmationDialog({
    super.key,
    required this.deviceName,
    required this.deviceHost,
    required this.flowId,
    required this.handler,
    this.accessToken,
    this.asBottomSheet = false,
  });

  @override
  State<DeviceDiscoveryConfirmationDialog> createState() =>
      _DeviceDiscoveryConfirmationDialogState();
}

class _DeviceDiscoveryConfirmationDialogState
    extends State<DeviceDiscoveryConfirmationDialog> {
  bool _isLoading = false;
  String? _uploadedFileId;
  String? _uploadedFileName;
  bool _isUploading = false;
  bool _isDeleting = false;
  String? _currentStepId;
  bool _isUploadMode = false;
  Map<String, dynamic>? _currentFlowData;
  TextEditingController? _pinController;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _pinController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Builder(
        builder: (innerContext) {
          final inner = Container(
          width: widget.asBottomSheet
              ? double.infinity
              : (ResponsiveUtils.isMobile(innerContext)
                  ? MediaQuery.of(innerContext).size.width * 0.9
                  : MediaQuery.of(innerContext).size.width * 0.5),
          constraints: widget.asBottomSheet
              ? null
              : BoxConstraints(
                  maxHeight: MediaQuery.of(innerContext).size.height * 0.7,
                ),
          padding: EdgeInsets.all(
            ResponsiveUtils.getResponsiveSpacing(innerContext, AppSpacing.s16),
          ),
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            borderRadius: BorderRadius.circular(
              ResponsiveUtils.getResponsiveSpacing(innerContext, AppSpacing.s16),
            ),
            border: Border.all(
              color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: ResponsiveUtils.getResponsiveSpacing(
                  innerContext,
                  AppSpacing.s8,
                ),
                offset: Offset(
                  0,
                  ResponsiveUtils.getResponsiveSpacing(innerContext, AppSpacing.s4),
                ),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header spacing
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    ResponsiveUtils.isMobile(context)
                        ? AppSpacing.s8
                        : AppSpacing.s16,
                  ),
                ),

                // Title
                if (_currentStepId != 'zeroconf_confirm' &&
                    _currentStepId != 'pair')
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s16,
                    ),
                  ),
                  child: Text(
                    'Setup Device?',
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
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    ResponsiveUtils.isMobile(context)
                        ? AppSpacing.s16
                        : AppSpacing.s32,
                  ),
                ),

                // Show different content based on current step
                if (_currentStepId == 'zeroconf_confirm')
                  _buildZeroconfConfirmSection()
                else if (_currentStepId == 'pair')
                  _buildPairStepSection()
                else if (_isUploadMode)
                  _buildUploadFileSection()
                else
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
                        // Device icon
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
                            child: Icon(
                              Icons.devices,
                              size: ResponsiveUtils.getResponsiveIconSize(
                                context,
                                ResponsiveUtils.isMobile(context) ? 20 : 24,
                              ),
                              color: AppTheme.serverIconColor,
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

                        // Device name
                        Text(
                          widget.deviceName,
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

                        // Device host
                        Text(
                          widget.deviceHost,
                          style:
                              AppTextStyles.bodySmall(
                                color: AppTheme.textColor,
                              ).copyWith(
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
                  child: _currentStepId == 'pair'
                      ? SizedBox(
                          width: double.infinity,
                          child: Container(
                            height: ResponsiveUtils.getResponsiveButtonHeight(
                              context,
                            ),
                            decoration: BoxDecoration(
                              color: _isLoading
                                  ? AppTheme.popupButtonColor.withValues(alpha: 0.5)
                                  : AppTheme.popupButtonColor,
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
                                onTap: _isLoading ? null : _handlePinSubmit,
                                borderRadius: BorderRadius.circular(
                                  ResponsiveUtils.getResponsiveSpacing(
                                    context,
                                    AppSpacing.s12,
                                  ),
                                ),
                                child: Center(
                                  child: _isLoading
                                      ? SizedBox(
                                          width:
                                              ResponsiveUtils.getResponsiveIconSize(
                                                context,
                                                20,
                                              ),
                                          height:
                                              ResponsiveUtils.getResponsiveIconSize(
                                                context,
                                                20,
                                              ),
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  Colors.white,
                                                ),
                                          ),
                                        )
                                      : Text(
                                          'Submit',
                                          style: AppTextStyles.button(
                                            color: Colors.white,
                                          ).copyWith(
                                            fontSize:
                                                ResponsiveUtils.getResponsiveFontSize(
                                                  context,
                                                  ResponsiveUtils.isMobile(
                                                        context,
                                                      )
                                                      ? 14
                                                      : 16,
                                                ),
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                        )
                      : Row(
                    children: [
                      // Ignore button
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
                                // Return 'refresh' to signal the parent screen to refresh devices
                                if (context.mounted) {
                                  Navigator.of(context).pop('refresh');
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
                                  'Ignore',
                                        style: AppTextStyles.button(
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
                            // Confirm/Submit button
                      Expanded(
                        child: Container(
                          height: ResponsiveUtils.getResponsiveButtonHeight(
                            context,
                          ),
                          decoration: BoxDecoration(
                                  color: (_isLoading ||
                                    (_isUploadMode && _uploadedFileId == null))
                                      ? AppTheme.popupButtonColor.withValues(alpha: 0.5)
                                : AppTheme.popupButtonColor,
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
                                    onTap: (_isLoading ||
                                      (_isUploadMode &&
                                          _uploadedFileId == null))
                                  ? null
                                        : _currentStepId == 'zeroconf_confirm'
                                            ? _handleZeroconfConfirm
                                  : () => _isUploadMode
                                        ? _handleUploadConfirm(context)
                                        : _handleConfirm(context),
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s12,
                                ),
                              ),
                              child: Center(
                                child: _isLoading
                                    ? SizedBox(
                                        width:
                                            ResponsiveUtils.getResponsiveIconSize(
                                              context,
                                              20,
                                            ),
                                        height:
                                            ResponsiveUtils.getResponsiveIconSize(
                                              context,
                                              20,
                                            ),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                                Colors.white,
                                              ),
                                        ),
                                      )
                                    : Text(
                                              _currentStepId == 'zeroconf_confirm'
                                                  ? 'Submit'
                                                  : 'Confirm',
                                              style: AppTextStyles.button(
                                              color: Colors.white,
                                            ).copyWith(
                                              fontSize:
                                                  ResponsiveUtils.getResponsiveFontSize(
                                                    context,
                                                    ResponsiveUtils.isMobile(
                                                          context,
                                                        )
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
          ));

          if (widget.asBottomSheet) {
            return inner;
          }

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: EdgeInsets.symmetric(
              horizontal: ResponsiveUtils.getResponsiveSpacing(
                innerContext,
                AppSpacing.s16,
              ),
              vertical: ResponsiveUtils.getResponsiveSpacing(
                innerContext,
                AppSpacing.s24,
              ),
            ),
            child: inner,
          );
        },
      ),
    );
  }

  /// Handle confirm button tap - call REST API to confirm device setup
  Future<void> _handleConfirm(BuildContext context) async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No access token available'),
          backgroundColor: Colors.red,
        ),
      );
      Navigator.of(context).pop(false);
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final confirmUrl =
          '$baseUrl/api/config/config_entries/flow/${widget.flowId}';

      // 🔍 Confirming device flow: $confirmUrl');

      final response = await http
          .get(
            Uri.parse(confirmUrl),
            headers: {
              'accept': 'application/json',
              'Authorization': 'Bearer ${widget.accessToken}',
            },
          )
          .timeout(const Duration(seconds: 15));

      // 🔍 Confirm response status: ${response.statusCode}');
      // 🔍 Confirm response body: ${response.body}');

      if (response.statusCode == 200) {
        try {
          final responseData = jsonDecode(response.body);

          // Check for "Invalid flow specified" error message
          if (responseData['message']?.toString() == 'Invalid flow specified') {
            // ❌ Invalid flow specified - device not found');
            // Hide dialog and show snackbar on parent screen
            if (context.mounted) {
              Navigator.of(context).pop('invalid_flow');
            }
            return;
          }

          final stepId = responseData['step_id']?.toString();

          // 🔍 Response step_id: $stepId');

          final type = responseData['type']?.toString();

          if (stepId == 'zeroconf_confirm') {
            // Show zeroconf confirmation dialog
            setState(() {
              _isLoading = false;
              _currentFlowData = responseData;
              _currentStepId = stepId;
            });
            // Dialog will be shown in build method
          } else if (stepId == 'discovery_confirm' || stepId == 'confirm') {
            // Device is ready to be confirmed - submit with empty body
            // 🔍 Step is confirm - submitting with empty body');
            await _submitConfirmStep(context);
          } else if (type == 'menu' && stepId == 'choose_setup_strategy') {
            // Show menu options dialog
            setState(() {
              _isLoading = false;
            });

            final menuOptions = responseData['menu_options'] as List<dynamic>?;

            if (menuOptions != null && menuOptions.isNotEmpty) {
              // Show menu selection dialog
              _showMenuOptionsDialog(context, menuOptions, responseData);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('No menu options available'),
                  backgroundColor: Colors.orange,
                ),
              );
            }
          } else {
            // ❌ Unexpected step_id: $stepId, type: $type');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Device setup is not ready. Step: $stepId'),
                backgroundColor: Colors.orange,
              ),
            );
            setState(() {
              _isLoading = false;
            });
          }
        } catch (e) {
          // ❌ Error parsing confirm response: $e');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to parse device confirmation response'),
              backgroundColor: Colors.red,
            ),
          );
          setState(() {
            _isLoading = false;
          });
        }
      } else {
        // ❌ Confirm API failed with status: ${response.statusCode}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to confirm device (${response.statusCode})'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      // 💥 Error during device confirmation: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Network error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Show menu options dialog for user to select setup strategy
  Future<void> _showMenuOptionsDialog(
    BuildContext context,
    List<dynamic> menuOptions,
    Map<String, dynamic> responseData,
  ) async {
    // Format menu options: replace underscores with spaces and capitalize
    final formattedOptions = menuOptions.map((option) {
      final optionStr = option.toString();
      final formatted = optionStr.replaceAll('_', ' ');
      return formatted
          .split(' ')
          .map((word) {
            if (word.isEmpty) return word;
            return word[0].toUpperCase() + word.substring(1).toLowerCase();
          })
          .join(' ');
    }).toList();

    String? selectedValue;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        String? selectedOption;

        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: AppTheme.discoveryPopupBackground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
                ),
              ),
              title: Text(
                'Choose Setup Strategy',
                style: TextStyle(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 18),
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textColor,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: formattedOptions.asMap().entries.map((entry) {
                  final index = entry.key;
                  final formattedOption = entry.value;
                  final originalOption = menuOptions[index].toString();

                  return ListTile(
                    title: Text(
                      formattedOption,
                      style: TextStyle(
                        fontSize: ResponsiveUtils.getResponsiveFontSize(
                          context,
                          16,
                        ),
                        color: AppTheme.textColor,
                      ),
                    ),
                    leading: Radio<String>(
                      value: originalOption,
                      groupValue: selectedOption,
                      onChanged: (String? value) {
                        setState(() {
                          selectedOption = value;
                        });
                      },
                      activeColor: AppTheme.popupButtonColor,
                    ),
                  );
                }).toList(),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: AppTheme.popupButtonColor,
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: selectedOption == null
                      ? null
                      : () {
                          selectedValue = selectedOption;
                          Navigator.of(dialogContext).pop();
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.popupButtonColor,
                    disabledBackgroundColor: AppTheme.popupButtonColor
                        .withOpacity(0.5),
                  ),
                  child: Text(
                    'Submit',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    if (selectedValue != null) {
      // Submit the selected option
      await _submitMenuSelection(context, selectedValue!);
    }
  }

  /// Get device ID from entry ID
  Future<String?> getDeviceIdFromEntryId(
    String entryId,
    String accessToken,
  ) async {
    try {
      // Connect to WebSocket
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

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

  /// Submit selected menu option
  Future<void> _submitMenuSelection(
    BuildContext context,
    String selectedOption,
  ) async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No access token available'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final submitUrl =
          '$baseUrl/api/config/config_entries/flow/${widget.flowId}';

      // 🔍 Submitting menu selection: $submitUrl');
      // 🔍 Selected option: $selectedOption');

      final payload = {'next_step_id': selectedOption};

      final response = await http
          .post(
            Uri.parse(submitUrl),
            headers: {
              'accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${widget.accessToken}',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(minutes: 2));

      // 🔍 Submit response status: ${response.statusCode}');
      // 🔍 Submit response body: ${response.body}');

      if (response.statusCode == 200) {
        try {
          final responseData = jsonDecode(response.body);
          final stepId = responseData['step_id']?.toString();
          final type = responseData['type']?.toString();
          final menuOptions = responseData['menu_options'] as List<dynamic>?;

          // 🔍 Response step_id: $stepId, type: $type');

          if (stepId == 'form_new_network') {
            // Start polling for progress completion
            await _pollFormNewNetworkProgress();
          }
          // Check if type is create_entry - device onboarding success
          else if (type == 'create_entry') {
            final result = responseData['result'] as Map<String, dynamic>?;
            final entryId = result?['entry_id']?.toString();

            String? deviceId;
            if (entryId != null) {
              // Get device details from entry_id
              deviceId = await getDeviceIdFromEntryId(
                entryId,
                widget.accessToken!,
              );
            }

            // Show add device dialog to set name and area
            setState(() {
              _isLoading = false;
            });

            if (context.mounted) {
              final result = await showDialog<bool>(
                context: context,
                barrierDismissible: false,
                builder: (BuildContext dialogContext) {
                  return AddDeviceDetailsInputDialog(
                    deviceName: widget.deviceName,
                    flowId: widget.flowId,
                    deviceId: deviceId,
                    stepId: deviceId != null ? 'update_entry' : 'create_entry',
                  );
                },
              );

              // If device was successfully added, close this dialog
              if (result == true && context.mounted) {
                Navigator.of(context).pop('success');
              }
            }
          } else if (type == 'menu' &&
              (stepId == 'choose_setup_strategy' ||
                  stepId == 'choose_formation_strategy')) {
            // Show menu options dialog for next step
            setState(() {
              _isLoading = false;
            });

            if (menuOptions != null && menuOptions.isNotEmpty) {
              await _showMenuOptionsDialog(context, menuOptions, responseData);
            } else {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('No menu options available'),
                    backgroundColor: Colors.orange,
                  ),
                );
              }
            }
          } else if (stepId == 'discovery_confirm' || stepId == 'confirm') {
            // Setup completed
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Device ${widget.deviceName} setup completed successfully',
                  ),
                  backgroundColor: Colors.green,
                  duration: const Duration(seconds: 3),
                ),
              );
            }
            if (context.mounted) {
              Navigator.of(context).pop('success');
            }
          } else if (type == 'form' && stepId == 'upload_manual_backup') {
            // Handle form or upload_manual_backup
            setState(() {
              _isUploadMode = true;
              _isLoading = false;
            });
          } else if (type == 'form' && stepId == 'choose_automatic_backup') {
            // Handle automatic backup selection
            setState(() {
              _isLoading = false;
            });
            await _handleAutomaticBackupSelection(context, responseData);
          } else {
            // More steps might be needed
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Setup in progress... (Step: $stepId)'),
                  backgroundColor: Colors.blue,
                  duration: const Duration(seconds: 2),
                ),
              );
            }
            setState(() {
              _isLoading = false;
            });
          }
        } catch (e) {
          // ❌ Error parsing submit response: $e');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to parse setup response'),
              backgroundColor: Colors.red,
            ),
          );
          setState(() {
            _isLoading = false;
          });
        }
      } else {
        // ❌ Submit API failed with status: ${response.statusCode}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit (${response.statusCode})'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          _isLoading = false;
        });
      }
    } on TimeoutException {
      // ⏱️ Timeout during menu selection submit (2 minutes)');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Device ${widget.deviceName} setup timed out. Please try again.',
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      // 💥 Error during menu selection submit: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Network error: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 4),
          ),
        );
      }
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Submit confirm step with empty body
  Future<void> _submitConfirmStep(BuildContext context) async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No access token available'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final submitUrl =
          '$baseUrl/api/config/config_entries/flow/${widget.flowId}';

      // 🔍 Submitting confirm step: $submitUrl with empty body');

      final response = await http
          .post(
            Uri.parse(submitUrl),
            headers: {
              'accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${widget.accessToken}',
            },
            body: jsonEncode({}),
          )
          .timeout(const Duration(seconds: 15));

      // 🔍 Confirm step response status: ${response.statusCode}');
      // 🔍 Confirm step response body: ${response.body}');

      if (response.statusCode == 200) {
        try {
          final responseData = jsonDecode(response.body);
          final stepId = responseData['step_id']?.toString();
          final type = responseData['type']?.toString();
          final menuOptions = responseData['menu_options'] as List<dynamic>?;

          // 🔍 Response step_id: $stepId, type: $type');

          if (type == 'menu' &&
              (stepId == 'choose_setup_strategy' ||
                  stepId == 'choose_formation_strategy')) {
            // Show menu options dialog
            setState(() {
              _isLoading = false;
            });

            if (menuOptions != null && menuOptions.isNotEmpty) {
              await _showMenuOptionsDialog(context, menuOptions, responseData);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('No menu options available'),
                  backgroundColor: Colors.orange,
                ),
              );
            }
          } else if (stepId == 'discovery_confirm' || stepId == 'confirm') {
            // Setup completed
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Device ${widget.deviceName} setup completed successfully',
                ),
                backgroundColor: Colors.green,
              ),
            );
            Navigator.of(context).pop(true);
          } else if (type == 'create_entry') {
            // Device onboarding success - get device details and show name/area dialog
            final result = responseData['result'] as Map<String, dynamic>?;
            final entryId = result?['entry_id']?.toString();

            String? deviceId;
            if (entryId != null && widget.accessToken != null) {
              // Get device details from entry_id
              deviceId = await getDeviceIdFromEntryId(
                entryId,
                widget.accessToken!,
              );
            }

            // Show add device dialog to set name and area if deviceId is available
            if (deviceId != null) {
              setState(() {
                _isLoading = false;
              });

              if (context.mounted) {
                final dialogResult = await showDialog<bool>(
                  context: context,
                  barrierDismissible: false,
                  builder: (BuildContext dialogContext) {
                    return AddDeviceDetailsInputDialog(
                      deviceName: widget.deviceName,
                      flowId: widget.flowId,
                      deviceId: deviceId,
                      stepId: 'update_entry',
                    );
                  },
                );

                // If device was successfully added, close this dialog
                if (dialogResult == true && context.mounted) {
                  Navigator.of(context).pop('success');
                } else if (context.mounted) {
                  // If dialog was cancelled, keep this dialog open
                  setState(() {
                    _isLoading = false;
                  });
                }
              }
          } else {
              // Device ID not found - show success popup
              setState(() {
                _isLoading = false;
              });

              if (context.mounted) {
                final title = responseData['title']?.toString() ?? widget.deviceName;
                await showDialog<void>(
                  context: context,
                  barrierDismissible: false,
                  builder: (BuildContext dialogContext) {
                    return AlertDialog(
                      backgroundColor: AppTheme.discoveryPopupBackground,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s16,
                          ),
                        ),
                      ),
                      title: Text(
                        title,
                        style: AppTextStyles.h4(color: AppTheme.textColor),
                      ),
                      content: Text(
                        'Created configuration for device $title',
                        style: AppTextStyles.body(color: AppTheme.textColor),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () {
                            Navigator.of(dialogContext).pop();
                            if (context.mounted) {
                              Navigator.of(context).pop('success');
                            }
                          },
                          child: Text(
                            'OK',
                            style: AppTextStyles.button(
                              color: AppTheme.popupButtonColor,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              }
            }
          } else {
            // More steps might be needed
            // 🔍 Setup progress - Step: $stepId');
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Setup in progress... (Step: $stepId)'),
                backgroundColor: Colors.blue,
              ),
            );
            setState(() {
              _isLoading = false;
            });
          }
        } catch (e) {
          // ❌ Error parsing confirm step response: $e');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to parse confirm response'),
              backgroundColor: Colors.red,
            ),
          );
          setState(() {
            _isLoading = false;
          });
        }
      } else {
        // ❌ Confirm step API failed with status: ${response.statusCode}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to confirm step (${response.statusCode})'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      // 💥 Error during confirm step submit: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Network error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Poll for form_new_network progress completion
  Future<void> _pollFormNewNetworkProgress() async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No access token available'),
            backgroundColor: Colors.red,
          ),
        );
      }
      setState(() {
        _isLoading = false;
      });
      return;
    }

    final serverManager = ServerManager();
    final baseUrl = serverManager.getApiBaseUrl();
    final flowUrl = '$baseUrl/api/config/config_entries/flow/${widget.flowId}';

    const maxWaitTime = Duration(seconds: 180); // Maximum 90 seconds
    const pollInterval = Duration(seconds: 2); // Poll every 2 seconds
    final startTime = DateTime.now();

    try {
      while (DateTime.now().difference(startTime) < maxWaitTime) {
        if (!mounted) break;

        // Poll flow status using GET request
        final response = await http
            .get(
              Uri.parse(flowUrl),
              headers: {
                'accept': 'application/json',
                'Authorization': 'Bearer ${widget.accessToken}',
              },
            )
            .timeout(const Duration(seconds: 30));

        if (response.statusCode == 200) {
          final responseData = jsonDecode(response.body);
          final type = responseData['type']?.toString();
          final stepId = responseData['step_id']?.toString();

          // Check if progress is complete
          if (type == 'show_progress_done') {
            final nextStepId = responseData['next_step_id']?.toString();

            // Advance to next step (create_entry) with empty POST
            if (nextStepId == 'create_entry') {
              await _advanceToCreateEntry();
            }
            break;
          }

          // Check if we've reached create_entry directly
          if (type == 'create_entry') {
            // Extract entry_id from result
            final result = responseData['result'] as Map<String, dynamic>?;
            final entryId = result?['entry_id']?.toString();

            if (entryId != null) {
              // Get device details from entry_id
              final deviceId = await _getDeviceIdFromEntryId(entryId);

              // Show add device dialog
              setState(() {
                _isLoading = false;
              });

              if (context.mounted) {
                final dialogResult = await showDialog<bool>(
                  context: context,
                  barrierDismissible: false,
                  builder: (BuildContext dialogContext) {
                    return AddDeviceDetailsInputDialog(
                      deviceName: widget.deviceName,
                      deviceId: deviceId, // Pass device ID if found
                      flowId: widget.flowId,
                      stepId: deviceId != null
                          ? 'update_entry'
                          : 'create_entry',
                    );
                  },
                );

                // If device was successfully added, close this dialog
                if (dialogResult == true && context.mounted) {
                  Navigator.of(context).pop('success');
                }
              }
            } else {
              // No entry_id found, show dialog without device ID
              setState(() {
                _isLoading = false;
              });

              if (context.mounted) {
                final dialogResult = await showDialog<bool>(
                  context: context,
                  barrierDismissible: false,
                  builder: (BuildContext dialogContext) {
                    return AddDeviceDetailsInputDialog(
                      deviceName: widget.deviceName,
                      flowId: widget.flowId,
                      stepId: 'create_entry',
                    );
                  },
                );

                if (dialogResult == true && context.mounted) {
                  Navigator.of(context).pop('success');
                }
              }
            }
            break;
          }

          // Still in progress, wait before next poll
          if (type == 'show_progress' || type == 'progress') {
            await Future.delayed(pollInterval);
            continue;
          }

          // Unexpected response type
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Unexpected flow type: $type'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          setState(() {
            _isLoading = false;
          });
          break;
        } else if (response.statusCode == 404) {
          // Flow not found - may have been aborted
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Flow not found - setup may have been aborted'),
                backgroundColor: Colors.red,
              ),
            );
          }
          setState(() {
            _isLoading = false;
          });
          break;
        } else {
          // Error response
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Error polling progress: ${response.statusCode}'),
                backgroundColor: Colors.red,
              ),
            );
          }
          setState(() {
            _isLoading = false;
          });
          break;
        }
      }

      // Check if we timed out
      if (DateTime.now().difference(startTime) >= maxWaitTime) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Network formation timeout - please try again'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error polling progress: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Advance to create_entry step with empty POST
  Future<void> _advanceToCreateEntry() async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      return;
    }

    final serverManager = ServerManager();
    final baseUrl = serverManager.getApiBaseUrl();
    final flowUrl = '$baseUrl/api/config/config_entries/flow/${widget.flowId}';

    try {
      // POST with empty body to advance to create_entry
      final response = await http
          .post(
            Uri.parse(flowUrl),
            headers: {
              'accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${widget.accessToken}',
            },
            body: jsonEncode({}), // Empty body
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final type = responseData['type']?.toString();

        if (type == 'create_entry') {
          // Extract entry_id from result
          final result = responseData['result'] as Map<String, dynamic>?;
          final entryId = result?['entry_id']?.toString();

          if (entryId != null) {
            // Get device details from entry_id
            final deviceId = await _getDeviceIdFromEntryId(entryId);

            // Show add device dialog
            setState(() {
              _isLoading = false;
            });

            if (context.mounted) {
              final dialogResult = await showDialog<bool>(
                context: context,
                barrierDismissible: false,
                builder: (BuildContext dialogContext) {
                  return AddDeviceDetailsInputDialog(
                    deviceName: widget.deviceName,
                    deviceId: deviceId, // Pass device ID if found
                    flowId: widget.flowId,
                    stepId: deviceId != null ? 'update_entry' : 'create_entry',
                  );
                },
              );

              // If device was successfully added, close this dialog
              if (dialogResult == true && context.mounted) {
                Navigator.of(context).pop('success');
              }
            }
          } else {
            // No entry_id found, show dialog without device ID
            setState(() {
              _isLoading = false;
            });

            if (context.mounted) {
              final dialogResult = await showDialog<bool>(
                context: context,
                barrierDismissible: false,
                builder: (BuildContext dialogContext) {
                  return AddDeviceDetailsInputDialog(
                    deviceName: widget.deviceName,
                    flowId: widget.flowId,
                    stepId: 'create_entry',
                  );
                },
              );

              if (dialogResult == true && context.mounted) {
                Navigator.of(context).pop('success');
              }
            }
          }
        } else {
          // Unexpected response
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Unexpected response type: $type'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          setState(() {
            _isLoading = false;
          });
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to advance to create_entry: ${response.statusCode}',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error advancing to create_entry: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Get device ID from config entry ID
  Future<String?> _getDeviceIdFromEntryId(String entryId) async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      return null;
    }

    try {
      // Connect to WebSocket
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(widget.accessToken!);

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

  /// Build zeroconf_confirm section
  Widget _buildZeroconfConfirmSection() {
    final descriptionPlaceholders =
        _currentFlowData?['description_placeholders'] as Map<String, dynamic>?;
    final deviceName = descriptionPlaceholders?['name']?.toString() ??
        widget.deviceName;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s16,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Discovered Android TV',
            style: AppTextStyles.h4(color: AppTheme.textColor).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(
                context,
                ResponsiveUtils.isMobile(context) ? 20 : 24,
              ),
            ),
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          Text(
            'Do you want to add the Android TV ($deviceName) to Home Assistant? It will turn on and a pairing code will be displayed on it that you will need to enter in the next screen.',
            style: AppTextStyles.body(color: AppTheme.textColor),
          ),
        ],
      ),
    );
  }

  /// Build pair step section with PIN input
  Widget _buildPairStepSection() {
    final descriptionPlaceholders =
        _currentFlowData?['description_placeholders'] as Map<String, dynamic>?;
    final deviceName = descriptionPlaceholders?['name']?.toString() ??
        widget.deviceName;

    if (_pinController == null) {
      _pinController = TextEditingController();
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s16,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enter the pairing code displayed on the Android TV ($deviceName).',
            style: AppTextStyles.body(color: AppTheme.textColor),
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          TextField(
            controller: _pinController,
            decoration: InputDecoration(
              labelText: 'Pairing Code',
              hintText: 'Enter PIN',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
              ),
            ),
            keyboardType: TextInputType.number,
          ),
        ],
      ),
    );
  }

  /// Handle zeroconf_confirm submission
  Future<void> _handleZeroconfConfirm() async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No access token available'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final submitUrl =
          '$baseUrl/api/config/config_entries/flow/${widget.flowId}';

      final response = await http.post(
        Uri.parse(submitUrl),
        headers: {
          'accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode({}),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final stepId = responseData['step_id']?.toString();

        setState(() {
          _currentFlowData = responseData;
          _currentStepId = stepId;
          _isLoading = false;
        });

        if (stepId == 'pair') {
          // PIN input step - already handled by _buildPairStepSection
        }
      } else {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit: ${response.statusCode}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// Handle PIN submission
  Future<void> _handlePinSubmit() async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No access token available'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final pin = _pinController?.text ?? '';
    if (pin.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a pairing code'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final submitUrl =
          '$baseUrl/api/config/config_entries/flow/${widget.flowId}';

      final response = await http.post(
        Uri.parse(submitUrl),
        headers: {
          'accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode({'pin': pin}),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final type = responseData['type']?.toString();
        final stepId = responseData['step_id']?.toString();
        final errors = responseData['errors'] as Map<String, dynamic>?;

        if (errors != null && errors.isNotEmpty) {
          final errorMessage = errors['pin']?.toString() ??
              errors['base']?.toString() ??
              'Invalid pairing code';
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(errorMessage),
              backgroundColor: Colors.red,
            ),
          );
        } else if (type == 'create_entry') {
          // Device successfully paired
          final result = responseData['result'] as Map<String, dynamic>?;
          final entryId = result?['entry_id']?.toString();

          String? deviceId;
          if (entryId != null && widget.accessToken != null) {
            deviceId = await getDeviceIdFromEntryId(
              entryId,
              widget.accessToken!,
            );
          }

          setState(() {
            _isLoading = false;
          });

          if (context.mounted) {
            if (deviceId != null) {
              // Show add device details dialog
              final dialogResult = await showDialog<bool>(
                context: context,
                barrierDismissible: false,
                builder: (BuildContext dialogContext) {
                  return AddDeviceDetailsInputDialog(
                    deviceName: widget.deviceName,
                    flowId: widget.flowId,
                    deviceId: deviceId,
                    stepId: 'update_entry',
                  );
                },
              );

              if (dialogResult == true && context.mounted) {
                Navigator.of(context).pop('success');
              }
            } else {
              // Show success popup
              final title = responseData['title']?.toString() ?? widget.deviceName;
              await showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (BuildContext dialogContext) {
                  return AlertDialog(
                    backgroundColor: AppTheme.discoveryPopupBackground,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),
                    ),
                    title: Text(
                      title,
                      style: AppTextStyles.h4(color: AppTheme.textColor),
                    ),
                    content: Text(
                      'Created configuration for device $title',
                      style: AppTextStyles.body(color: AppTheme.textColor),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                          if (context.mounted) {
                            Navigator.of(context).pop('success');
                          }
                        },
                        child: Text(
                          'OK',
                          style: AppTextStyles.button(
                            color: AppTheme.popupButtonColor,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            }
          }
        } else {
          // Update flow data for next step
          setState(() {
            _currentFlowData = responseData;
            _currentStepId = stepId;
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to submit PIN: ${response.statusCode}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildUploadFileSection() {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s16,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          if (_uploadedFileId == null)
            _buildUploadButton()
          else
            _buildFileDisplay(),
        ],
      ),
    );
  }

  Widget _buildUploadButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isUploading ? null : _handleFilePick,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1E4050),
          disabledBackgroundColor: const Color(0xFF1E4050).withOpacity(0.5),
          padding: EdgeInsets.symmetric(
            horizontal: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s20,
            ),
            vertical: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
            ),
          ),
        ),
        icon: _isUploading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppTheme.textWhite,
                  ),
                ),
              )
            : Icon(
                Icons.upload_file,
                color: AppTheme.textWhite,
                size: ResponsiveUtils.getResponsiveIconSize(
                  context,
                  AppSpacing.s24,
                ),
              ),
        label: Text(
          _isUploading ? 'Uploading...' : 'Upload file',
          style: TextStyle(
            color: AppTheme.textWhite,
            fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildFileDisplay() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppTheme.serverCardBackgroundColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        border: Border.all(
          color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          // File icon
          Icon(
            Icons.description,
            color: AppTheme.createProfileIconColor,
            size: ResponsiveUtils.getResponsiveIconSize(
              context,
              AppSpacing.s24,
            ),
          ),
          SizedBox(
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s12,
            ),
          ),
          // File name
          Expanded(
            child: Text(
              _uploadedFileName ?? 'backup.json',
              style: TextStyle(
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 14),
                color: AppTheme.createProfileTitleColor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s12,
            ),
          ),
          // Delete button
          IconButton(
            onPressed: _isDeleting ? null : _handleDeleteFile,
            icon: _isDeleting
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.splashButtonBackgroundColor,
                      ),
                    ),
                  )
                : Icon(
                    Icons.delete_outline,
                    color: AppTheme.createProfileErrorTextColor,
                    size: ResponsiveUtils.getResponsiveIconSize(
                      context,
                      AppSpacing.s24,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleFilePick() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (result != null && result.files.single.path != null) {
        final filePath = result.files.single.path!;
        final fileName = result.files.single.name;

        setState(() {
          _isUploading = true;
        });

        final fileId = await _uploadFile(filePath, fileName);

        if (fileId != null && mounted) {
          setState(() {
            _uploadedFileId = fileId;
            _uploadedFileName = fileName;
            _isUploading = false;
          });
        } else {
          if (mounted) {
            setState(() {
              _isUploading = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Failed to upload file'),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<String?> _uploadFile(String filePath, String fileName) async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      return null;
    }

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final uploadUrl = '$baseUrl/api/file_upload';

      // Read file as bytes
      final backupFile = File(filePath);
      final fileBytes = await backupFile.readAsBytes();

      // Create multipart request
      final request = http.MultipartRequest('POST', Uri.parse(uploadUrl));
      request.headers['Authorization'] = 'Bearer ${widget.accessToken}';
      request.files.add(
        http.MultipartFile.fromBytes('file', fileBytes, filename: fileName),
      );

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        return responseData['file_id']?.toString();
      } else {
        return null;
      }
    } catch (e) {
      return null;
    }
  }

  Future<void> _handleDeleteFile() async {
    if (_uploadedFileId == null || widget.accessToken == null) {
      return;
    }

    setState(() {
      _isDeleting = true;
    });

    final success = await _deleteFile(_uploadedFileId!, widget.accessToken!);

    if (mounted) {
      if (success) {
        setState(() {
          _uploadedFileId = null;
          _uploadedFileName = null;
          _isDeleting = false;
        });
      } else {
        setState(() {
          _isDeleting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to delete file'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<bool> _deleteFile(String fileId, String accessToken) async {
    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final deleteUrl = '$baseUrl/api/file_upload';

      final response = await http.delete(
        Uri.parse(deleteUrl),
        headers: {
          'accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode({'file_id': fileId}),
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        return responseData['message']?.toString() == 'File deleted';
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  /// Handle confirm when in upload mode
  Future<void> _handleUploadConfirm(BuildContext context) async {
    if (_uploadedFileId == null || widget.accessToken == null) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Submit the file_id to continue the flow
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final submitUrl =
          '$baseUrl/api/config/config_entries/flow/${widget.flowId}';

      final response = await http
          .post(
            Uri.parse(submitUrl),
            headers: {
              'accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${widget.accessToken}',
            },
            body: jsonEncode({'uploaded_backup_file': _uploadedFileId}),
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        final stepId = responseData['step_id']?.toString();
        final type = responseData['type']?.toString();

        // Handle next step
        if (type == 'create_entry') {
          final result = responseData['result'] as Map<String, dynamic>?;
          final entryId = result?['entry_id']?.toString();

          String? deviceId;
          if (entryId != null) {
            // Get device details from entry_id
            deviceId = await getDeviceIdFromEntryId(
              entryId,
              widget.accessToken!,
            );
          }
          // Show add device dialog
          setState(() {
            _isLoading = false;
          });

          if (context.mounted) {
            final result = await showDialog<bool>(
              context: context,
              barrierDismissible: false,
              builder: (BuildContext dialogContext) {
                return AddDeviceDetailsInputDialog(
                  deviceName: widget.deviceName,
                  flowId: widget.flowId,
                  deviceId: deviceId,
                  stepId: deviceId != null ? 'update_entry' : 'create_entry',
                );
              },
            );

            if (result == true && context.mounted) {
              Navigator.of(context).pop('success');
            }
          }
        } else {
          // Continue with normal flow
          setState(() {
            _isLoading = false;
          });
          if (context.mounted) {
            Navigator.of(context).pop('success');
          }
        }
      } else {
        final responseData = jsonDecode(response.body);
        final stepId = responseData['step_id']?.toString();
        final type = responseData['type']?.toString();
        setState(() {
          _isLoading = false;
        });
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to submit file: ${response.statusCode}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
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

  /// Handle automatic backup selection flow
  Future<void> _handleAutomaticBackupSelection(
    BuildContext context,
    Map<String, dynamic>? currentResponseData,
  ) async {
    if (widget.accessToken == null || widget.accessToken!.isEmpty) {
      return;
    }

    try {
      // First, call POST API to get the form with backup options
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final flowUrl =
          '$baseUrl/api/config/config_entries/flow/${widget.flowId}';

      // If we already have the form data, use it; otherwise fetch it
      Map<String, dynamic> formResponseData;
      if (currentResponseData != null &&
          currentResponseData['type'] == 'form' &&
          currentResponseData['step_id'] == 'choose_automatic_backup') {
        formResponseData = currentResponseData;
      } else {
        // Call POST API to get form data
        final response = await http
            .post(
              Uri.parse(flowUrl),
              headers: {
                'accept': 'application/json',
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${widget.accessToken}',
              },
              body: jsonEncode({'next_step_id': 'choose_automatic_backup'}),
            )
            .timeout(const Duration(seconds: 30));

        if (response.statusCode != 200) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Failed to get backup options: ${response.statusCode}',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        formResponseData = jsonDecode(response.body);
      }

      // Extract backup options from data_schema
      final dataSchema = formResponseData['data_schema'] as List<dynamic>?;
      if (dataSchema == null || dataSchema.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No backup options available'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final backupField = dataSchema[0] as Map<String, dynamic>;
      final options = backupField['options'] as List<dynamic>?;
      final defaultValue = backupField['default']?.toString();

      if (options == null || options.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No backup options available'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      // Extract backup options (each option is [display, value])
      final backupOptions = <Map<String, dynamic>>[];
      for (final option in options) {
        if (option is List && option.length >= 2) {
          backupOptions.add({
            'display': option[0].toString(),
            'value': option[1].toString(),
          });
        } else if (option is String) {
          backupOptions.add({'display': option, 'value': option});
        }
      }

      // Show backup selection dialog
      final selectedBackup = await _showAutomaticBackupDialog(
        context,
        backupOptions,
        defaultValue,
      );

      if (selectedBackup != null && context.mounted) {
        // Submit the selected backup
        setState(() {
          _isLoading = true;
        });

        final submitResponse = await http
            .post(
              Uri.parse(flowUrl),
              headers: {
                'accept': 'application/json',
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${widget.accessToken}',
              },
              body: jsonEncode({'choose_automatic_backup': selectedBackup}),
            )
            .timeout(const Duration(seconds: 30));

        if (submitResponse.statusCode == 200) {
          final submitResponseData = jsonDecode(submitResponse.body);
          final submitType = submitResponseData['type']?.toString();

          // Handle create_entry response
          if (submitType == 'create_entry') {
            final result =
                submitResponseData['result'] as Map<String, dynamic>?;
            final entryId = result?['entry_id']?.toString();

            String? deviceId;
            if (entryId != null) {
              // Get device details from entry_id
              deviceId = await _getDeviceIdFromEntryId(entryId);
            }

            setState(() {
              _isLoading = false;
            });

            if (context.mounted) {
              final dialogResult = await showDialog<bool>(
                context: context,
                barrierDismissible: false,
                builder: (BuildContext dialogContext) {
                  return AddDeviceDetailsInputDialog(
                    deviceName: widget.deviceName,
                    deviceId: deviceId,
                    flowId: widget.flowId,
                    stepId: deviceId != null ? 'update_entry' : 'create_entry',
                  );
                },
              );

              if (dialogResult == true && context.mounted) {
                Navigator.of(context).pop('success');
              }
            }
          } else {
            setState(() {
              _isLoading = false;
            });
            if (context.mounted) {
              Navigator.of(context).pop('success');
            }
          }
        } else {
          setState(() {
            _isLoading = false;
          });
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Failed to submit backup: ${submitResponse.statusCode}',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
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

  /// Show automatic backup selection dialog
  Future<String?> _showAutomaticBackupDialog(
    BuildContext context,
    List<Map<String, dynamic>> backupOptions,
    String? defaultValue,
  ) async {
    String? selectedValue = defaultValue;

    return await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: AppTheme.discoveryPopupBackground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
                ),
              ),
              title: Text(
                'Restore automatic backup',
                style: TextStyle(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 18),
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textColor,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Description text
                  Text(
                    'Restore your network settings from an automatic backup',
                    style: TextStyle(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        14,
                      ),
                      color: AppTheme.textColor.withOpacity(0.8),
                      height: 1.5,
                    ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s16,
                    ),
                  ),
                  // Backup options
                  ...backupOptions.map((option) {
                    final display = option['display'] as String;
                    final value = option['value'] as String;

                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        display,
                        style: TextStyle(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            16,
                          ),
                          color: AppTheme.textColor,
                        ),
                      ),
                      leading: Radio<String>(
                        value: value,
                        groupValue: selectedValue,
                        onChanged: (String? value) {
                          setState(() {
                            selectedValue = value;
                          });
                        },
                        activeColor: AppTheme.popupButtonColor,
                      ),
                    );
                  }).toList(),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: AppTheme.popupButtonColor,
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: selectedValue == null
                      ? null
                      : () {
                          Navigator.of(dialogContext).pop(selectedValue);
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.popupButtonColor,
                    disabledBackgroundColor: AppTheme.popupButtonColor
                        .withOpacity(0.5),
                  ),
                  child: Text(
                    'Submit',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

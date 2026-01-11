import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/login_viewmodel.dart';
import '../viewmodels/zigbee_devices_viewmodel.dart';
import '../widgets/add_device_details_input_dialog.dart';
import '../widgets/device_discovery_confirmation_dialog.dart';

class AvailableZigbeeDevicesScreen extends StatelessWidget {
  const AvailableZigbeeDevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) {
        final viewModel = ZigbeeDevicesViewModel();
        // Get access token and start scanning
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          final loginViewModel = Provider.of<LoginViewModel>(
            context,
            listen: false,
          );
          final tokenData = await loginViewModel.getStoredTokenData();
          if (tokenData != null) {
            final accessToken = tokenData['access_token'] as String;
            await viewModel.startScanning(accessToken);
          }
        });
        return viewModel;
      },
      child: const _AvailableZigbeeDevicesScreenContent(),
    );
  }
}

class _AvailableZigbeeDevicesScreenContent extends StatelessWidget {
  const _AvailableZigbeeDevicesScreenContent();

  @override
  Widget build(BuildContext context) {
    final isDarkMode = AppTheme.isDarkMode;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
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
              Consumer<ZigbeeDevicesViewModel>(
                builder: (context, viewModel, child) {
                  return GestureDetector(
                    onTap: () {
                      // Stop scanning before closing
                      viewModel.stopScanning();
                      Navigator.of(context).pop();
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Icon(
                        Icons.close,
                        color: AppTheme.textColor,
                        size: ResponsiveUtils.getResponsiveIconSize(
                          context,
                          AppSpacing.s24,
                        ),
                      ),
                    ),
                  );
                },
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
                  'Available Zigbee Devices',
                  style: AppTextStyles.h2(color: AppTheme.textColor),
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
                  'Please ensure that the device is in pairing mode.',
                  style: AppTextStyles.body(
                    color: AppTheme.textColor.withOpacity(0.7),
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

              // Device list container
              Expanded(
                child: Consumer<ZigbeeDevicesViewModel>(
                  builder: (context, viewModel, child) {
                    if (viewModel.isScanning && viewModel.devices.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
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
                              'Scanning for devices...\nKeep your device in pairing mode.',
                              style: AppTextStyles.body(
                                color: AppTheme.textColor.withOpacity(0.7),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }

                    if (viewModel.errorMessage != null) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.error_outline,
                              color: AppTheme.errorColor,
                              size: ResponsiveUtils.getResponsiveIconSize(
                                context,
                                AppSpacing.s64,
                              ),
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s16,
                              ),
                            ),
                            Text(
                              viewModel.errorMessage!,
                              style: AppTextStyles.body(
                                color: AppTheme.errorColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }

                    if (viewModel.devices.isEmpty && !viewModel.isScanning) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.devices_other,
                              color: AppTheme.textColor.withOpacity(0.5),
                              size: ResponsiveUtils.getResponsiveIconSize(
                                context,
                                AppSpacing.s64,
                              ),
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
                                color: AppTheme.textColor.withOpacity(0.7),
                              ),
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s8,
                              ),
                            ),
                            Text(
                              'Make sure your device is in pairing mode',
                              style: AppTextStyles.bodySmall(
                                color: AppTheme.textColor.withOpacity(0.5),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }

                    return _buildDeviceList(
                      context,
                      viewModel.devices,
                      isDarkMode,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceList(
    BuildContext context,
    List<ZigbeeDevice> devices,
    bool isDarkMode,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        // Light mode: lighter background, Dark mode: same as screen background
        color: isDarkMode
            ? AppTheme.backgroundColor
            : AppTheme.lightFormCardBackground,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        // Only show border/shadow in light mode
        border: isDarkMode
            ? null
            : Border.all(
                color: AppTheme.textFieldBorderColor.withOpacity(0.1),
                width: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s1,
                ),
              ),
        boxShadow: isDarkMode
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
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
      child: ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: devices.length,
        separatorBuilder: (context, index) => Divider(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s1),
          thickness: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s1,
          ),
          color: isDarkMode
              ? AppTheme.textColor.withOpacity(0.15)
              : AppTheme.textFieldBorderColor.withOpacity(0.3),
          indent: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
          endIndent: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s20,
          ),
        ),
        itemBuilder: (context, index) {
          final device = devices[index];
          return _buildDeviceListItem(context, device, isDarkMode);
        },
      ),
    );
  }

  /// Handle device list item tap - fetch latest state and handle flow
  Future<void> _handleDeviceListItemTap(
    BuildContext context,
    ZigbeeDevice device,
  ) async {
    // Get access token for API calls
    final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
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
    final viewModel = Provider.of<ZigbeeDevicesViewModel>(
      context,
      listen: false,
    );

    // If device has no flowId, handle based on deviceType
    if (device.flowId == null || device.flowId!.isEmpty) {
      if (device.deviceType?.toLowerCase() == 'enddevice') {
        _showAddDeviceDetailsDialog(context, device);
      }
      return;
    }

    // Show loading dialog
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const Center(child: CircularProgressIndicator());
        },
      );
    }

    try {
      // Get latest flow status
      final responseData = await viewModel.getFlowStatus(
        device.flowId!,
        accessToken,
      );

      // Close loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      if (responseData == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to get flow status'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Check for errors
      if (responseData.containsKey('error')) {
        final error = responseData['error'] as String;
        if (error == 'Invalid flow specified') {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Discovered Device ${device.name} is not found'),
                backgroundColor: Colors.orange,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } else {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(error),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
        return;
      }

      // Get latest stepId from response
      final latestStepId = responseData['step_id']?.toString();
      final type = responseData['type']?.toString();

      // Create updated device with latest stepId
      final updatedDevice = ZigbeeDevice(
        id: device.id,
        name: device.name,
        manufacturer: device.manufacturer,
        model: device.model,
        state: device.state,
        isPairing: device.isPairing,
        deviceType: device.deviceType,
        flowId: device.flowId,
        handler: device.handler ?? responseData['handler']?.toString(),
        context: responseData['context'] as Map<String, dynamic>? ?? device.context,
        stepId: latestStepId ?? device.stepId,
      );

      // Handle flow based on latest stepId
      if (!context.mounted) return;
      
      if (updatedDevice.deviceType?.toLowerCase() == 'enddevice') {
        _showAddDeviceDetailsDialog(context, updatedDevice);
      } else if (latestStepId == 'discovery_confirm' ||
          latestStepId == 'confirm') {
        _showDeviceDiscoveryDialog(context, updatedDevice);
      } else if (type == 'menu' &&
          (latestStepId == 'choose_setup_strategy' ||
              latestStepId == 'choose_formation_strategy')) {
        // Show menu options dialog
        final menuOptions = responseData['menu_options'] as List<dynamic>?;
        if (menuOptions != null && menuOptions.isNotEmpty) {
          await _showMenuOptionsDialog(
            context,
            menuOptions,
            responseData,
            updatedDevice,
            accessToken,
            viewModel,
          );
        }
      } else if (latestStepId == 'upload_manual_backup') {
        // Handle manual backup upload
        _handleManualBackupUpload(context, updatedDevice, accessToken, viewModel);
      } else if (latestStepId == 'choose_automatic_backup') {
        // Handle automatic backup selection
        _handleAutomaticBackupSelection(context, updatedDevice);
      } else if (latestStepId == 'create_entry') {
        _showAddDeviceDetailsDialog(context, updatedDevice);
      } else {
        // For other cases, use the existing flow handler
        await _handleConfirmAndShowDialog(context, updatedDevice);
      }
    } catch (e) {
      // Close loading dialog if still open
      if (context.mounted) {
        Navigator.of(context).pop();
      }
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

  Widget _buildDeviceListItem(
    BuildContext context,
    ZigbeeDevice device,
    bool isDarkMode,
  ) {
    return GestureDetector(
      onTap: () => _handleDeviceListItemTap(context, device),
      child: Container(
        width: double.infinity,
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
        child: Row(
          children: [
            // Device info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    device.name,
                    style: AppTextStyles.body(
                      color: AppTheme.textColor,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                  if (device.manufacturer != null || device.model != null)
                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s4,
                      ),
                    ),
                  if (device.manufacturer != null || device.model != null)
                    Text(
                      [
                        device.manufacturer,
                        device.model,
                      ].where((e) => e != null && e.isNotEmpty).join(' '),
                      style: AppTextStyles.bodySmall(
                        color: AppTheme.textColor.withOpacity(0.6),
                      ),
                    ),
                  if (device.isPairing)
                    Padding(
                      padding: EdgeInsets.only(
                        top: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s4,
                        ),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s8,
                            ),
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s8,
                            ),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppTheme.popupButtonColor,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s8,
                            ),
                          ),
                          Text(
                            'Pairing...',
                            style: AppTextStyles.bodySmall(
                              color: AppTheme.popupButtonColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // Arrow right icon
            Icon(
              Icons.arrow_right,
              color: isDarkMode
                  ? AppTheme.textColor.withOpacity(0.4)
                  : AppTheme.textColor.withOpacity(0.5),
              size: ResponsiveUtils.getResponsiveIconSize(
                context,
                AppSpacing.s24,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Handle confirm API call and show dialog to continue flow
  Future<void> _handleConfirmAndShowDialog(
    BuildContext context,
    ZigbeeDevice device,
  ) async {
    if (device.flowId == null || device.flowId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Device flow ID is missing'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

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
    final viewModel = Provider.of<ZigbeeDevicesViewModel>(
      context,
      listen: false,
    );

    // Show loading dialog
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const Center(child: CircularProgressIndicator());
        },
      );
    }

    try {
      // Call ViewModel method to get flow status
      final responseData = await viewModel.getFlowStatus(
        device.flowId!,
        accessToken,
      );

      // Close loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      if (responseData == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to get flow status'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Check for errors
      if (responseData.containsKey('error')) {
        final error = responseData['error'] as String;
        if (error == 'Invalid flow specified') {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Discovered Device ${device.name} is not found'),
                backgroundColor: Colors.orange,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        } else {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(error), backgroundColor: Colors.red),
            );
          }
        }
        return;
      }

      final stepId = responseData['step_id']?.toString();
      final type = responseData['type']?.toString();

      // Handle different response types similar to DeviceDiscoveryConfirmationDialog
      if (stepId == 'discovery_confirm' || stepId == 'confirm') {
        // Device is ready to be confirmed - show dialog which will submit confirm step
        await _showDialogAndHandleResult(
          context,
          device,
          accessToken,
          viewModel,
        );
      } else if (type == 'menu' &&
          (stepId == 'choose_setup_strategy' ||
              stepId == 'choose_formation_strategy')) {
        // Show menu options dialog
        final menuOptions = responseData['menu_options'] as List<dynamic>?;

        if (menuOptions != null && menuOptions.isNotEmpty) {
          // Show menu selection dialog
          await _showMenuOptionsDialog(
            context,
            menuOptions,
            responseData,
            device,
            accessToken,
            viewModel,
          );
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
      } else if (type == 'form' && stepId == 'upload_manual_backup') {
        await _handleManualBackupUpload(
          context,
          device,
          accessToken,
          viewModel,
        );
      } else if (type == 'form' && stepId == 'choose_automatic_backup') {
        // Handle automatic backup selection
        await _handleAutomaticBackupSelection(context, device);
      } else {
        // Unexpected step_id - show dialog anyway to let it handle the flow
        await _showDialogAndHandleResult(
          context,
          device,
          accessToken,
          viewModel,
        );
      }
    } catch (e) {
      // Close loading dialog if still open
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Show menu options dialog (similar to DeviceDiscoveryConfirmationDialog._showMenuOptionsDialog)
  Future<void> _showMenuOptionsDialog(
    BuildContext context,
    List<dynamic> menuOptions,
    Map<String, dynamic> responseData,
    ZigbeeDevice device,
    String accessToken,
    ZigbeeDevicesViewModel viewModel,
  ) async {
    // Format menu options using ViewModel method
    final formattedOptions = viewModel.formatMenuOptions(menuOptions);

    String? selectedValue;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        String? selectedOption;
        bool isSubmitting = false;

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
                      onChanged: isSubmitting
                          ? null
                          : (String? value) {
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
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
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
                  onPressed: (selectedOption == null || isSubmitting)
                      ? null
                      : () async {
                          setState(() {
                            isSubmitting = true;
                          });
                          selectedValue = selectedOption;

                          // Submit the selected option
                          await _submitMenuSelection(
                            context,
                            selectedValue!,
                            device,
                            accessToken,
                            viewModel,
                          );

                          // Close dialog after submission
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop();
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.popupButtonColor,
                    disabledBackgroundColor: AppTheme.popupButtonColor
                        .withOpacity(0.5),
                  ),
                  child: isSubmitting
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : Text(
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

  /// Submit selected menu option (similar to DeviceDiscoveryConfirmationDialog._submitMenuSelection)
  Future<void> _submitMenuSelection(
    BuildContext context,
    String selectedOption,
    ZigbeeDevice device,
    String accessToken,
    ZigbeeDevicesViewModel viewModel,
  ) async {
    if (device.flowId == null || device.flowId!.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Device flow ID is missing'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    try {
      // Call ViewModel method to submit menu selection
      final responseData = await viewModel.submitMenuSelection(
        device.flowId!,
        selectedOption,
        accessToken,
      );

      if (responseData == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to submit menu selection'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Check for errors
      if (responseData.containsKey('error')) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(responseData['error'] as String),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final stepId = responseData['step_id']?.toString();
      final type = responseData['type']?.toString();
      final menuOptions = responseData['menu_options'] as List<dynamic>?;

      if (stepId == 'form_new_network') {
        // Poll for form_new_network progress
        await _handleFormNewNetworkProgress(
          context,
          device,
          accessToken,
          viewModel,
        );
      } else if (type == 'create_entry') {
        final result = responseData['result'] as Map<String, dynamic>?;
        final entryId = result?['entry_id']?.toString();

        String? deviceId;
        if (entryId != null) {
          // Get device details from entry_id
          deviceId = await viewModel.getDeviceIdFromEntryId(
            entryId,
            accessToken,
          );
        }

        // Show add device dialog to set name and area
        if (context.mounted) {
          final result = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (BuildContext dialogContext) {
              return AddDeviceDetailsInputDialog(
                deviceName: device.name,
                flowId: device.flowId ?? '',
                deviceId: deviceId,
                stepId: deviceId != null ? 'update_entry' : 'create_entry',
              );
            },
          );

          // If device was successfully added, refresh devices
          if (result == true) {
            await viewModel.fetchDiscoveredIntegrations();
          }
        }
      } else if (type == 'menu' &&
          (stepId == 'choose_setup_strategy' ||
              stepId == 'choose_formation_strategy')) {
        // Show menu options dialog for next step
        if (menuOptions != null && menuOptions.isNotEmpty) {
          await _showMenuOptionsDialog(
            context,
            menuOptions,
            responseData,
            device,
            accessToken,
            viewModel,
          );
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
      } else if (type == 'form' && stepId == 'upload_manual_backup') {
        await _handleManualBackupUpload(
          context,
          device,
          accessToken,
          viewModel,
        );
      } else if (type == 'form' && stepId == 'choose_automatic_backup') {
        // Handle automatic backup selection
        await _handleAutomaticBackupSelection(context, device);
      } else {
        // Continue with DeviceDiscoveryConfirmationDialog for other cases
        await _showDialogAndHandleResult(
          context,
          device,
          accessToken,
          viewModel,
        );
      }
    } catch (e) {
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

  /// Handle form_new_network progress polling
  Future<void> _handleFormNewNetworkProgress(
    BuildContext context,
    ZigbeeDevice device,
    String accessToken,
    ZigbeeDevicesViewModel viewModel,
  ) async {
    if (device.flowId == null || device.flowId!.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Device flow ID is missing'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    // Show loading dialog while polling
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const Center(child: CircularProgressIndicator());
        },
      );
    }

    try {
      // Call ViewModel method to poll for progress
      final responseData = await viewModel.pollFormNewNetworkProgress(
        device.flowId!,
        accessToken,
      );

      // Close loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      if (responseData == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to poll network formation progress'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Check for errors
      if (responseData.containsKey('error')) {
        final error = responseData['error'] as String;
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(error),
              backgroundColor: error.contains('timeout')
                  ? Colors.orange
                  : Colors.red,
              duration: const Duration(seconds: 4),
            ),
          );
        }
        return;
      }

      final type = responseData['type']?.toString();

      // Check if we've reached create_entry
      if (type == 'create_entry') {
        // Extract entry_id from result
        final result = responseData['result'] as Map<String, dynamic>?;
        final entryId = result?['entry_id']?.toString();

        String? deviceId;
        if (entryId != null) {
          // Get device details from entry_id
          deviceId = await viewModel.getDeviceIdFromEntryId(
            entryId,
            accessToken,
          );
        }

        // Show add device dialog
        if (context.mounted) {
          final dialogResult = await showDialog<bool>(
            context: context,
            barrierDismissible: false,
            builder: (BuildContext dialogContext) {
              return AddDeviceDetailsInputDialog(
                deviceName: device.name,
                deviceId: deviceId, // Pass device ID if found
                flowId: device.flowId ?? '',
                stepId: deviceId != null ? 'update_entry' : 'create_entry',
              );
            },
          );

          // If device was successfully added, refresh devices
          if (dialogResult == true) {
            await viewModel.fetchDiscoveredIntegrations();
          }
        }
      } else {
        // Unexpected response type
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Unexpected flow type: $type'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      // Close loading dialog if still open
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  /// Show dialog and handle result
  Future<void> _showDialogAndHandleResult(
    BuildContext context,
    ZigbeeDevice device,
    String accessToken,
    ZigbeeDevicesViewModel viewModel,
  ) async {
    // Extract host from device information using ViewModel method
    final host = viewModel.extractHostFromDevice(device);

    // Show dialog to continue the flow
    final result = await showDialog<dynamic>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return DeviceDiscoveryConfirmationDialog(
          deviceName: device.name,
          deviceHost: host,
          flowId: device.flowId ?? '',
          handler: device.handler ?? '',
          accessToken: accessToken,
        );
      },
    );

    if (result == true || result == 'success') {
      // User confirmed - device setup completed via dialog
      // Refresh devices after successful onboarding by fetching discovered integrations
      await viewModel.fetchDiscoveredIntegrations();
    } else if (result == 'refresh') {
      // User clicked Ignore - refresh devices
      await viewModel.refreshDevices();
    } else if (result == false) {
      // User ignored the device
    } else if (result == 'invalid_flow') {
      // Invalid flow - device not found
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Discovered Device ${device.name} is not found'),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  /// Show device discovery confirmation dialog
  Future<void> _showDeviceDiscoveryDialog(
    BuildContext context,
    ZigbeeDevice device,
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
    final viewModel = Provider.of<ZigbeeDevicesViewModel>(
      context,
      listen: false,
    );

    // Extract host from device information using ViewModel method
    final host = viewModel.extractHostFromDevice(device);

    final result = await showDialog<dynamic>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return DeviceDiscoveryConfirmationDialog(
          deviceName: device.name,
          deviceHost: host,
          flowId: device.flowId ?? '',
          handler: device.handler ?? '',
          accessToken: accessToken,
        );
      },
    );

    if (result == true || result == 'success') {
      // User confirmed - device setup completed via dialog
      // Refresh devices after successful onboarding by fetching discovered integrations
      await viewModel.fetchDiscoveredIntegrations();
    } else if (result == 'refresh') {
      // User clicked Ignore - refresh devices
      await viewModel.refreshDevices();
    } else if (result == false) {
      // User ignored the device
    } else if (result == 'invalid_flow') {
      // Invalid flow - device not found
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Discovered Device ${device.name} is not found'),
          backgroundColor: Colors.orange,
          duration: const Duration(seconds: 3),
        ),
      );

      // Refresh devices by fetching discovered integrations
      await viewModel.fetchDiscoveredIntegrations();
    }
  }

  /// Handle manual backup upload
  Future<void> _handleManualBackupUpload(
    BuildContext context,
    ZigbeeDevice device,
    String? accessToken,
    ZigbeeDevicesViewModel? viewModel,
  ) async {
    if (device.flowId == null || device.flowId!.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Device flow ID is missing'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    // Get access token if not provided
    String? token = accessToken;
    if (token == null) {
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

      token = tokenData['access_token'] as String;
    }

    // Get viewModel if not provided
    ZigbeeDevicesViewModel? vm = viewModel;
    if (vm == null) {
      vm = Provider.of<ZigbeeDevicesViewModel>(context, listen: false);
    }

    // Show upload dialog
    final result = await _showManualBackupUploadDialog(
      context,
      device,
      token,
      vm,
    );

    // If file was uploaded successfully, refresh devices
    if (result == 'success') {
      await vm.fetchDiscoveredIntegrations();
    }
  }

  /// Show manual backup upload dialog
  Future<dynamic> _showManualBackupUploadDialog(
    BuildContext context,
    ZigbeeDevice device,
    String accessToken,
    ZigbeeDevicesViewModel viewModel,
  ) async {
    String? uploadedFileId;
    String? uploadedFileName;
    bool isUploading = false;
    bool isDeleting = false;

    // Capture the original context that has access to providers
    final originalContext = context;

    return await showDialog<dynamic>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (builderContext, setState) {
            return AlertDialog(
              backgroundColor: AppTheme.discoveryPopupBackground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(
                    builderContext,
                    AppSpacing.s16,
                  ),
                ),
              ),
              title: Text(
                'Upload a manual backup',
                style: TextStyle(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(
                    builderContext,
                    18,
                  ),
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
                    'Restore your network settings from an uploaded backup JSON file. You can download one from a different ZHA installation from Network Settings, or use a Zigbee2MQTT coordinator_backup.json file.',
                    style: TextStyle(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        builderContext,
                        14,
                      ),
                      color: AppTheme.textColor.withOpacity(0.8),
                      height: 1.5,
                    ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      builderContext,
                      AppSpacing.s20,
                    ),
                  ),
                  // Upload button or file display
                  if (uploadedFileId == null)
                    _buildUploadButton(builderContext, isUploading, () async {
                      await _handleFilePickForUpload(
                        originalContext,
                        device,
                        accessToken,
                        (fileId, fileName) {
                          setState(() {
                            uploadedFileId = fileId;
                            uploadedFileName = fileName;
                            isUploading = false;
                          });
                        },
                        () {
                          setState(() {
                            isUploading = true;
                          });
                        },
                        () {
                          setState(() {
                            isUploading = false;
                          });
                        },
                      );
                    })
                  else
                    _buildFileDisplayForUpload(
                      builderContext,
                      uploadedFileName ?? 'backup.json',
                      isDeleting,
                      () async {
                        await _handleDeleteFileForUpload(
                          originalContext,
                          uploadedFileId!,
                          accessToken,
                          () {
                            setState(() {
                              isDeleting = true;
                            });
                          },
                          () {
                            setState(() {
                              uploadedFileId = null;
                              uploadedFileName = null;
                              isDeleting = false;
                            });
                          },
                          () {
                            setState(() {
                              isDeleting = false;
                            });
                          },
                        );
                      },
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: (isUploading || isDeleting)
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: AppTheme.popupButtonColor,
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        builderContext,
                        16,
                      ),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed:
                      (uploadedFileId == null || isUploading || isDeleting)
                      ? null
                      : () async {
                          // Submit the file_id to continue the flow
                          await _submitUploadedFile(
                            originalContext,
                            device,
                            accessToken,
                            uploadedFileId!,
                            viewModel,
                          );
                          if (builderContext.mounted) {
                            Navigator.of(dialogContext).pop('success');
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.popupButtonColor,
                    disabledBackgroundColor: AppTheme.popupButtonColor
                        .withOpacity(0.5),
                  ),
                  child: Text(
                    'Continue',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        builderContext,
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

  Widget _buildUploadButton(
    BuildContext context,
    bool isUploading,
    VoidCallback onTap,
  ) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: isUploading ? null : onTap,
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
        icon: isUploading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    const Color(0xFF60B0F0),
                  ),
                ),
              )
            : Icon(
                Icons.upload_file,
                color: const Color(0xFF60B0F0),
                size: ResponsiveUtils.getResponsiveIconSize(
                  context,
                  AppSpacing.s24,
                ),
              ),
        label: Text(
          isUploading ? 'Uploading...' : 'Upload file',
          style: TextStyle(
            color: const Color(0xFF60B0F0),
            fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildFileDisplayForUpload(
    BuildContext context,
    String fileName,
    bool isDeleting,
    VoidCallback onDelete,
  ) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppTheme.backgroundColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        border: Border.all(
          color: AppTheme.textColor.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          // File icon
          Icon(
            Icons.description,
            color: AppTheme.textColor.withOpacity(0.7),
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
              fileName,
              style: TextStyle(
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 14),
                color: AppTheme.textColor.withOpacity(0.9),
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
            onPressed: isDeleting ? null : onDelete,
            icon: isDeleting
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.textColor.withOpacity(0.7),
                      ),
                    ),
                  )
                : Icon(
                    Icons.delete_outline,
                    color: AppTheme.textColor.withOpacity(0.7),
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

  Future<void> _handleFilePickForUpload(
    BuildContext context,
    ZigbeeDevice device,
    String accessToken,
    Function(String, String) onSuccess,
    VoidCallback onStart,
    VoidCallback onError,
  ) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (result != null && result.files.single.path != null) {
        onStart();
        final filePath = result.files.single.path!;
        final fileName = result.files.single.name;

        final fileId = await _uploadFileForBackup(
          filePath,
          fileName,
          accessToken,
        );

        if (fileId != null && context.mounted) {
          onSuccess(fileId, fileName);
        } else {
          if (context.mounted) {
            onError();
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
      if (context.mounted) {
        onError();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<String?> _uploadFileForBackup(
    String filePath,
    String fileName,
    String accessToken,
  ) async {
    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final uploadUrl = '$baseUrl/api/file_upload';

      // Read file as bytes
      final backupFile = File(filePath);
      final fileBytes = await backupFile.readAsBytes();

      // Create multipart request
      final request = http.MultipartRequest('POST', Uri.parse(uploadUrl));
      request.headers['Authorization'] = 'Bearer $accessToken';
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

  Future<void> _handleDeleteFileForUpload(
    BuildContext context,
    String fileId,
    String accessToken,
    VoidCallback onStart,
    VoidCallback onSuccess,
    VoidCallback onError,
  ) async {
    onStart();

    final success = await _deleteFileForBackup(fileId, accessToken);

    if (context.mounted) {
      if (success) {
        onSuccess();
      } else {
        onError();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to delete file'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<bool> _deleteFileForBackup(String fileId, String accessToken) async {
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

  Future<void> _submitUploadedFile(
    BuildContext context,
    ZigbeeDevice device,
    String accessToken,
    String fileId,
    ZigbeeDevicesViewModel viewModel,
  ) async {
    if (device.flowId == null || device.flowId!.isEmpty) {
      return;
    }

    // Show loading dialog
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const Center(child: CircularProgressIndicator());
        },
      );
    }

    try {
      // Submit the file_id to continue the flow
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final submitUrl =
          '$baseUrl/api/config/config_entries/flow/${device.flowId}';

      final response = await http
          .post(
            Uri.parse(submitUrl),
            headers: {
              'accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode({'uploaded_backup_file': fileId}),
          )
          .timeout(const Duration(seconds: 30));

      // Close loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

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
            deviceId = await viewModel.getDeviceIdFromEntryId(
              entryId,
              accessToken,
            );
          }

          // Show add device dialog
          if (context.mounted) {
            final dialogResult = await showDialog<bool>(
              context: context,
              barrierDismissible: false,
              builder: (BuildContext dialogContext) {
                return AddDeviceDetailsInputDialog(
                  deviceName: device.name,
                  deviceId: deviceId,
                  flowId: device.flowId ?? '',
                  stepId: deviceId != null ? 'update_entry' : 'create_entry',
                );
              },
            );

            // If device was successfully added, refresh devices
            if (dialogResult == true) {
              await viewModel.fetchDiscoveredIntegrations();
            }
          }
        } else {
          // Refresh devices for other response types
          await viewModel.fetchDiscoveredIntegrations();
        }
      } else {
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

  /// Handle automatic backup selection
  Future<void> _handleAutomaticBackupSelection(
    BuildContext context,
    ZigbeeDevice device,
  ) async {
    if (device.flowId == null || device.flowId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Device flow ID is missing'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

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
    final viewModel = Provider.of<ZigbeeDevicesViewModel>(
      context,
      listen: false,
    );

    try {
      // Call POST API to get form data
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final flowUrl =
          '$baseUrl/api/config/config_entries/flow/${device.flowId}';

      // Show loading dialog
      if (context.mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return const Center(child: CircularProgressIndicator());
          },
        );
      }

      final response = await http
          .get(
            Uri.parse(flowUrl),
            headers: {
              'accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 30));

      // Close loading dialog
      if (context.mounted) {
        Navigator.of(context).pop();
      }

      if (response.statusCode != 200) {
        final resoonseData = json.decode(response.body);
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

      final formResponseData = jsonDecode(response.body);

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
        // Show loading dialog
        if (context.mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (BuildContext context) {
              return const Center(child: CircularProgressIndicator());
            },
          );
        }

        // Submit the selected backup
        final submitResponse = await http
            .post(
              Uri.parse(flowUrl),
              headers: {
                'accept': 'application/json',
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $accessToken',
              },
              body: jsonEncode({'choose_automatic_backup': selectedBackup}),
            )
            .timeout(const Duration(seconds: 30));

        // Close loading dialog
        if (context.mounted) {
          Navigator.of(context).pop();
        }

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
              deviceId = await viewModel.getDeviceIdFromEntryId(
                entryId,
                accessToken,
              );
            }

            // Show add device dialog
            if (context.mounted) {
              final dialogResult = await showDialog<bool>(
                context: context,
                barrierDismissible: false,
                builder: (BuildContext dialogContext) {
                  return AddDeviceDetailsInputDialog(
                    deviceName: device.name,
                    deviceId: deviceId,
                    flowId: device.flowId ?? '',
                    stepId: deviceId != null ? 'update_entry' : 'create_entry',
                  );
                },
              );

              // If device was successfully added, refresh devices
              if (dialogResult == true) {
                await viewModel.fetchDiscoveredIntegrations();
              }
            }
          } else {
            // Refresh devices for other response types
            await viewModel.fetchDiscoveredIntegrations();
          }
        } else {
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

  /// Show add device details input dialog for EndDevice
  Future<void> _showAddDeviceDetailsDialog(
    BuildContext context,
    ZigbeeDevice device,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AddDeviceDetailsInputDialog(
          deviceName: device.name,
          deviceId: device.id, // Use device ID (IEEE address)
          flowId: device.flowId, // Pass flow ID for create_entry step
          stepId: device.stepId, // Pass step ID to determine flow type
        );
      },
    );

    // If device was successfully updated, refresh the device list
    if (result == true) {
      final viewModel = Provider.of<ZigbeeDevicesViewModel>(
        context,
        listen: false,
      );
      await viewModel.refreshDevices();
    }
  }
}

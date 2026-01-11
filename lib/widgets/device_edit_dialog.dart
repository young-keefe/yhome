import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/device.dart';
import '../theme/app_theme.dart';
import '../viewmodels/devices_viewmodel.dart';
import '../services/areas_service.dart';
import 'confirmation_dialog.dart';

class DeviceEditDialog extends StatefulWidget {
  final Device device;
  final DevicesViewModel? viewModel;

  const DeviceEditDialog({
    super.key,
    required this.device,
    this.viewModel,
  });

  @override
  State<DeviceEditDialog> createState() => _DeviceEditDialogState();
}

class _DeviceEditDialogState extends State<DeviceEditDialog> {
  late TextEditingController _nameController;
  late FocusNode _nameFocusNode;
  String? _selectedArea;
  final AreasService _areasService = AreasService();
  bool _isEditMode = false;
  bool _isSaving = false;
  bool? _canDelete;
  bool? _isDisabled;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.device.name);
    _nameFocusNode = FocusNode();
    _selectedArea = widget.device.area;
    _checkDeviceCapabilities();
  }

  Future<void> _checkDeviceCapabilities() async {
    final viewModel = widget.viewModel ??
        Provider.of<DevicesViewModel>(context, listen: false);
    
    final canDelete = await viewModel.canDeleteDevice(widget.device.id);
    final isDisabled = await viewModel.isDeviceDisabled(widget.device.id);
    
    if (mounted) {
      setState(() {
        _canDelete = canDelete;
        _isDisabled = isDisabled;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDarkMode = AppTheme.isDarkMode;

    return PopScope(
      canPop: !_isEditMode,
      onPopInvoked: (bool didPop) {
        if (didPop && _isEditMode) {
          // If dialog was closed while in edit mode, exit edit mode
          setState(() {
            _isEditMode = false;
          });
        }
      },
      child: Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
          vertical: 0,
      ),
        child: GestureDetector(
          onTap: () {
            // Prevent taps inside dialog from closing it
            FocusScope.of(context).unfocus();
          },
          behavior: HitTestBehavior.opaque,
          child: Material(
            color: Colors.transparent,
      child: Container(
        width: screenWidth * 0.9,
        constraints: BoxConstraints(
                maxHeight: screenHeight * 0.8 - MediaQuery.of(context).viewInsets.bottom,
        ),
        decoration: BoxDecoration(
          color: isDarkMode
              ? AppTheme.formCardBackground
              : AppTheme.backgroundWhite,
          borderRadius: BorderRadius.circular(
            screenWidth * 0.06,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header with title and menu
            _buildHeader(context, screenWidth, screenHeight, isDarkMode),

            // Content with input fields
            Flexible(
              child: SingleChildScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.06),
                  child: Column(
                          mainAxisSize: MainAxisSize.min,
                    children: [
                      // Name Field
                      _buildInputField(
                        context: context,
                        label: 'Name',
                        controller: _nameController,
                        screenWidth: screenWidth,
                        isDarkMode: isDarkMode,
                      ),
                      SizedBox(height: screenHeight * 0.02),

                            // Area Dropdown
                            _buildAreaDropdown(
                        context: context,
                        screenWidth: screenWidth,
                        isDarkMode: isDarkMode,
                      ),
                    ],
                  ),
                ),
              ),
            ),

                  // Exit/Save Button
                  _isEditMode
                      ? _buildSaveButton(context, screenWidth, screenHeight, isDarkMode)
                      : _buildExitButton(context, screenWidth, screenHeight, isDarkMode),
          ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.06,
        vertical: screenHeight * 0.03,
      ),
      child: Row(
        children: [
          // Title - centered
          Expanded(
            child: Center(
              child: Text(
                'Device Details',
                style: TextStyle(
                  fontSize: screenWidth * 0.05,
                  fontWeight: FontWeight.bold,
                  color: isDarkMode ? AppTheme.textColor : AppTheme.textColor,
                ),
              ),
            ),
          ),

          // Menu button with PopupMenuButton
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert,
              color: isDarkMode ? AppTheme.textColor : AppTheme.textColor,
              size: screenWidth * 0.06,
            ),
            color: isDarkMode
                ? AppTheme.darkFormCardBackground
                : AppTheme.lightFormCardBackground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 8,
            onSelected: (value) {
              if (value == 'edit') {
                setState(() {
                  _isEditMode = true;
                });
              } else if (value == 'delete') {
                _showDeleteConfirmation(context);
              } else if (value == 'disable') {
                _showDisableConfirmation(context);
              } else if (value == 'enable') {
                _enableDevice(context);
              }
            },
            itemBuilder: (BuildContext context) {
              final items = <PopupMenuItem<String>>[
                PopupMenuItem<String>(
                  value: 'edit',
                  child: Text(
                    'Edit',
                    style: TextStyle(
                      fontSize: screenWidth * 0.04,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.popupTitleColor,
                    ),
                  ),
                ),
              ];

              // Show Delete if device can be deleted, otherwise show Disable/Enable
              if (_canDelete == true) {
                items.add(
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Text(
                      'Delete',
                      style: TextStyle(
                        fontSize: screenWidth * 0.04,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.popupDeleteButtonTextColor,
                      ),
                    ),
                  ),
                );
              } else {
                // Show Enable if disabled, Disable if enabled
                if (_isDisabled == true) {
                  items.add(
                    PopupMenuItem<String>(
                      value: 'enable',
                      child: Text(
                        'Enable',
                        style: TextStyle(
                          fontSize: screenWidth * 0.04,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.popupTitleColor,
                        ),
                      ),
                    ),
                  );
                } else {
                  items.add(
                    PopupMenuItem<String>(
                      value: 'disable',
                      child: Text(
                        'Disable',
                        style: TextStyle(
                          fontSize: screenWidth * 0.04,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.popupDeleteButtonTextColor,
                        ),
                      ),
                    ),
                  );
                }
              }

              return items;
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required BuildContext context,
    required String label,
    required TextEditingController controller,
    required double screenWidth,
    required bool isDarkMode,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: screenWidth * 0.035,
            fontWeight: FontWeight.w500,
            color: isDarkMode
                ? AppTheme.textFieldHeaderColor
                : AppTheme.textFieldHeaderColor,
          ),
        ),
        SizedBox(height: screenWidth * 0.02),
        Container(
          decoration: BoxDecoration(
            color: _isEditMode
                ? (isDarkMode
                ? AppTheme.discoveryPopupBackground
                    : AppTheme.devicesGridBgColor)
                : (isDarkMode
                    ? AppTheme.discoveryPopupBackground.withOpacity(0.5)
                    : AppTheme.devicesGridBgColor.withOpacity(0.5)),
            borderRadius: BorderRadius.circular(screenWidth * 0.02),
            border: Border.all(
              color: _isEditMode
                  ? (isDarkMode
                  ? AppTheme.textFieldBorderColor
                      : AppTheme.secondaryLightGray)
                  : (isDarkMode
                      ? AppTheme.textFieldBorderColor.withOpacity(0.5)
                      : AppTheme.secondaryLightGray.withOpacity(0.5)),
              width: 1,
            ),
          ),
          child: TextField(
            controller: controller,
            focusNode: label == 'Name' ? _nameFocusNode : null,
            enabled: _isEditMode,
            readOnly: !_isEditMode,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            enableInteractiveSelection: _isEditMode,
            style: TextStyle(
              color: _isEditMode
                  ? (isDarkMode ? AppTheme.textColor : AppTheme.textColor)
                  : (isDarkMode
                      ? AppTheme.textColor.withOpacity(0.5)
                      : AppTheme.textColor.withOpacity(0.5)),
              fontSize: screenWidth * 0.04,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: screenWidth * 0.04,
                vertical: screenWidth * 0.03,
              ),
              hintStyle: TextStyle(
                color: isDarkMode
                    ? AppTheme.textFieldBorderColor
                    : AppTheme.textFieldHeaderColor,
                fontSize: screenWidth * 0.04,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAreaDropdown({
    required BuildContext context,
    required double screenWidth,
    required bool isDarkMode,
  }) {
    return ListenableBuilder(
      listenable: _areasService,
      builder: (context, child) {
        final areas = _areasService.areas;
        final areaNames = areas.map((area) => area.name).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Area',
              style: TextStyle(
                fontSize: screenWidth * 0.035,
                fontWeight: FontWeight.w500,
                color: isDarkMode
                    ? AppTheme.textFieldHeaderColor
                    : AppTheme.textFieldHeaderColor,
              ),
            ),
            SizedBox(height: screenWidth * 0.02),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _isEditMode
                    ? () {
                        // Close any open keyboard first
                        FocusScope.of(context).unfocus();
                        // Show area picker after a short delay to ensure keyboard is closed
                        Future.delayed(const Duration(milliseconds: 150), () {
                          if (mounted) {
                            _showAreaPicker(context, areaNames, screenWidth, isDarkMode);
                          }
                        });
                      }
                    : null,
                borderRadius: BorderRadius.circular(screenWidth * 0.02),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.04,
                    vertical: screenWidth * 0.03,
                  ),
                  decoration: BoxDecoration(
                    color: _isEditMode
                        ? (isDarkMode
                        ? AppTheme.discoveryPopupBackground
                            : AppTheme.devicesGridBgColor)
                        : (isDarkMode
                            ? AppTheme.discoveryPopupBackground.withOpacity(0.5)
                            : AppTheme.devicesGridBgColor.withOpacity(0.5)),
                    borderRadius: BorderRadius.circular(screenWidth * 0.02),
                    border: Border.all(
                      color: _isEditMode
                          ? (isDarkMode
                          ? AppTheme.textFieldBorderColor
                              : AppTheme.secondaryLightGray)
                          : (isDarkMode
                              ? AppTheme.textFieldBorderColor.withOpacity(0.5)
                              : AppTheme.secondaryLightGray.withOpacity(0.5)),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _selectedArea ?? 'Select Area',
                        style: TextStyle(
                          color: _isEditMode
                              ? (isDarkMode
                              ? (_selectedArea != null
                                  ? AppTheme.textColor
                                  : AppTheme.textFieldBorderColor)
                              : (_selectedArea != null
                                  ? AppTheme.textColor
                                      : AppTheme.textFieldHeaderColor))
                              : (isDarkMode
                                  ? (_selectedArea != null
                                      ? AppTheme.textColor.withOpacity(0.5)
                                      : AppTheme.textFieldBorderColor.withOpacity(0.5))
                                  : (_selectedArea != null
                                      ? AppTheme.textColor.withOpacity(0.5)
                                      : AppTheme.textFieldHeaderColor.withOpacity(0.5))),
                          fontSize: screenWidth * 0.04,
                        ),
                      ),
                      Icon(
                        Icons.arrow_drop_down,
                        color: _isEditMode
                            ? (isDarkMode
                            ? AppTheme.textFieldBorderColor
                                : AppTheme.textFieldHeaderColor)
                            : (isDarkMode
                                ? AppTheme.textFieldBorderColor.withOpacity(0.5)
                                : AppTheme.textFieldHeaderColor.withOpacity(0.5)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showAreaPicker(
    BuildContext context,
    List<String> areaNames,
    double screenWidth,
    bool isDarkMode,
  ) {
    // Use rootNavigator to ensure dialog appears above the Device Details dialog
    showDialog(
      context: context,
      barrierDismissible: true,
      useRootNavigator: true,
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(dialogContext).size.height * 0.5,
            ),
            decoration: BoxDecoration(
              color: isDarkMode
                  ? AppTheme.discoveryPopupBackground
                  : AppTheme.devicesGridBgColor,
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: EdgeInsets.all(screenWidth * 0.04),
                  child: Text(
                    'Select Area',
                    style: TextStyle(
                      fontSize: screenWidth * 0.05,
                      fontWeight: FontWeight.bold,
                      color: isDarkMode
                          ? AppTheme.textColor
                          : AppTheme.textColor,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: areaNames.length,
                    itemBuilder: (context, index) {
                      final areaName = areaNames[index];
                      final isSelected = _selectedArea == areaName;
                      return ListTile(
                        title: Text(
                          areaName,
                          style: TextStyle(
                            color: isSelected
                                ? AppTheme.popupButtonColor
                                : (isDarkMode
                                    ? AppTheme.textColor
                                    : AppTheme.textColor),
                            fontWeight:
                                isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        trailing: isSelected
                            ? Icon(
                                Icons.check,
                                color: AppTheme.popupButtonColor,
                              )
                            : null,
                        onTap: () {
                          setState(() {
                            _selectedArea = areaName;
                          });
                          Navigator.of(dialogContext).pop();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildExitButton(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: screenHeight * 0.03,
        top: screenHeight * 0.02,
      ),
      child: TextButton(
        onPressed: () => Navigator.of(context).pop(),
        style: TextButton.styleFrom(
          padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.08),
        ),
        child: Text(
          'Exit',
          style: TextStyle(
            fontSize: screenWidth * 0.04,
            fontWeight: FontWeight.w500,
            color: AppTheme.popupButtonColor,
          ),
        ),
      ),
    );
  }

  Widget _buildSaveButton(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: screenHeight * 0.03,
        top: screenHeight * 0.02,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
          // Cancel button
          TextButton(
            onPressed: _isSaving
                ? null
                : () {
                    setState(() {
                      _isEditMode = false;
                      // Reset to original values
                      _nameController.text = widget.device.name;
                      _selectedArea = widget.device.area;
                    });
                  },
            style: TextButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.08),
            ),
            child: Text(
              'Cancel',
                          style: TextStyle(
                fontSize: screenWidth * 0.04,
                            fontWeight: FontWeight.w500,
                color: AppTheme.textColor.withOpacity(0.7),
                        ),
                      ),
                    ),
          // Save button
          TextButton(
            onPressed: _isSaving ? null : () => _saveDevice(context),
            style: TextButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.08),
            ),
            child: _isSaving
                ? SizedBox(
                    width: screenWidth * 0.04,
                    height: screenWidth * 0.04,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.popupButtonColor,
                      ),
                    ),
                  )
                : Text(
                    'Save',
                          style: TextStyle(
                      fontSize: screenWidth * 0.04,
                            fontWeight: FontWeight.w500,
                      color: AppTheme.popupButtonColor,
                        ),
                      ),
                    ),
                  ],
                ),
        );
  }


  Future<void> _saveDevice(BuildContext context) async {
    if (_nameController.text.trim().isEmpty) {
      // Show error message
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Device name cannot be empty'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final viewModel = widget.viewModel ??
        Provider.of<DevicesViewModel>(context, listen: false);
    final updatedDevice = widget.device.copyWith(
      name: _nameController.text.trim(),
      area: _selectedArea ?? widget.device.area,
    );

    final success = await viewModel.updateDevice(updatedDevice);

    setState(() {
      _isSaving = false;
    });

    if (success) {
      setState(() {
        _isEditMode = false;
      });

      if (context.mounted) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Device "${updatedDevice.name}" updated successfully'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } else {
      if (context.mounted) {
        // Show error message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Failed to update device. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showDeleteConfirmation(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return ConfirmationDialog(
          title: 'Are you sure?',
          message:
              'Deleting this device will remove it from your list and you will not be able to control it through the app unless you reconnect it. Do you want to continue?',
          primaryButtonText: 'Delete',
          secondaryButtonText: 'Cancel',
          isDestructive: true,
          onPrimaryAction: () {
            Navigator.of(context).pop();
            _deleteDevice(context);
          },
          onSecondaryAction: () {
            Navigator.of(context).pop();
          },
        );
      },
    );
  }

  Future<void> _deleteDevice(BuildContext context) async {
    if (!mounted) return;

    final viewModel = widget.viewModel ??
        Provider.of<DevicesViewModel>(context, listen: false);

    // Show loading indicator
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return const Center(
          child: CircularProgressIndicator(),
    );
      },
    );

    final success = await viewModel.deleteDevice(widget.device.id);
    
    if (!mounted) return;
    Navigator.of(context).pop(); // Close loading dialog

    if (success) {
      if (!mounted) return;
      Navigator.of(context).pop(); // Close edit dialog

    // Show success dialog
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: true,
          builder: (BuildContext dialogContext) {
            return SuccessDialog(
              title: 'Device has been deleted',
              message: 'The device has been successfully removed from your list.',
              buttonText: 'Okay',
              onButtonPressed: () {
                Navigator.of(dialogContext).pop();
              },
            );
          },
        );
      }
    } else {
      // Show error dialog
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: true,
          builder: (BuildContext dialogContext) {
            return SuccessDialog(
              title: 'Delete failed',
              message: 'Failed to delete device. Some devices cannot be removed from Home Assistant.',
              buttonText: 'Okay',
              onButtonPressed: () {
                Navigator.of(dialogContext).pop();
              },
            );
          },
        );
      }
    }
  }

  void _showDisableConfirmation(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return ConfirmationDialog(
          title: 'Are you sure?',
          message:
              'Disabling this device will prevent it from being used in Home Assistant. You can enable it again later. Do you want to continue?',
          primaryButtonText: 'Disable',
          secondaryButtonText: 'Cancel',
          isDestructive: true,
          onPrimaryAction: () {
            Navigator.of(context).pop();
            _disableDevice(context);
          },
          onSecondaryAction: () {
            Navigator.of(context).pop();
          },
        );
      },
    );
  }

  Future<void> _disableDevice(BuildContext context) async {
    if (!mounted) return;

    final viewModel = widget.viewModel ??
        Provider.of<DevicesViewModel>(context, listen: false);

    // Show loading indicator
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return const Center(
          child: CircularProgressIndicator(),
        );
      },
    );

    final success = await viewModel.disableDevice(widget.device.id);
    
    if (!mounted) return;
    Navigator.of(context).pop(); // Close loading dialog

    if (success) {
      if (!mounted) return;
      // Update local state
      setState(() {
        _isDisabled = true;
      });

    // Show success dialog
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: true,
          builder: (BuildContext dialogContext) {
            return SuccessDialog(
              title: 'Device has been disabled',
              message: 'The device has been successfully disabled.',
              buttonText: 'Okay',
              onButtonPressed: () {
                Navigator.of(dialogContext).pop();
              },
            );
          },
        );
      }
    } else {
      // Show error dialog
      if (mounted) {
    showDialog(
      context: context,
      barrierDismissible: true,
          builder: (BuildContext dialogContext) {
        return SuccessDialog(
              title: 'Disable failed',
              message: 'Failed to disable device. Please try again.',
          buttonText: 'Okay',
          onButtonPressed: () {
                Navigator.of(dialogContext).pop();
              },
            );
          },
        );
      }
    }
  }

  Future<void> _enableDevice(BuildContext context) async {
    if (!mounted) return;

    final viewModel = widget.viewModel ??
        Provider.of<DevicesViewModel>(context, listen: false);

    // Show loading indicator
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return const Center(
          child: CircularProgressIndicator(),
        );
      },
    );

    final success = await viewModel.enableDevice(widget.device.id);
    
    if (!mounted) return;
    Navigator.of(context).pop(); // Close loading dialog

    if (success) {
      if (!mounted) return;
      // Update local state
      setState(() {
        _isDisabled = false;
      });

      // Show success dialog
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: true,
          builder: (BuildContext dialogContext) {
            return SuccessDialog(
              title: 'Device has been enabled',
              message: 'The device has been successfully enabled.',
              buttonText: 'Okay',
              onButtonPressed: () {
                Navigator.of(dialogContext).pop();
      },
    );
          },
        );
      }
    } else {
      // Show error dialog
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: true,
          builder: (BuildContext dialogContext) {
            return SuccessDialog(
              title: 'Enable failed',
              message: 'Failed to enable device. Please try again.',
              buttonText: 'Okay',
              onButtonPressed: () {
                Navigator.of(dialogContext).pop();
              },
            );
          },
        );
      }
    }
  }
}

// Helper class for success dialogs
class SuccessDialog extends StatelessWidget {
  final String title;
  final String message;
  final String buttonText;
  final VoidCallback onButtonPressed;

  const SuccessDialog({
    super.key,
    required this.title,
    required this.message,
    required this.buttonText,
    required this.onButtonPressed,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDarkMode = AppTheme.isDarkMode;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
      ),
      child: Container(
        width: screenWidth * 0.9,
        padding: EdgeInsets.all(screenWidth * 0.06),
        decoration: BoxDecoration(
          color: AppTheme.popupBackground,
          borderRadius: BorderRadius.circular(screenWidth * 0.06),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: screenWidth * 0.05,
                fontWeight: FontWeight.bold,
                color: AppTheme.popupTitleColor,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: screenWidth * 0.04),
            Text(
              message,
              style: TextStyle(
                fontSize: screenWidth * 0.04,
                color: AppTheme.popupTextColor,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: screenWidth * 0.06),
            TextButton(
              onPressed: onButtonPressed,
              style: TextButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 12),
                backgroundColor: Colors.transparent,
              ),
              child: Text(
                buttonText,
                style: TextStyle(
                  fontSize: screenWidth * 0.04,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.popupButtonTextColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
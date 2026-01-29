import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/device.dart';
import '../theme/app_theme.dart';
import '../viewmodels/devices_viewmodel.dart';
import '../services/areas_service.dart';
import 'confirmation_dialog.dart';
import 'app_bottom_sheet.dart';
import '../utils/responsive_utils.dart';

class DeviceEditDialog extends StatefulWidget {
  final Device device;
  final DevicesViewModel? viewModel;
  final bool asBottomSheet;

  const DeviceEditDialog({
    super.key,
    required this.device,
    this.viewModel,
    this.asBottomSheet = false,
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
  final GlobalKey _nameFieldKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.device.name);
    _nameFocusNode = FocusNode();
    _nameFocusNode.addListener(_onNameFocusChange);
    _selectedArea = widget.device.area;
    _checkDeviceCapabilities();
  }

  void _onNameFocusChange() {
    if (kDebugMode) {
      debugPrint(
        '[DeviceEditDialog] _onNameFocusChange: hasFocus=${_nameFocusNode.hasFocus} '
        'asBottomSheet=${widget.asBottomSheet} mounted=$mounted',
      );
    }
    if (_nameFocusNode.hasFocus && widget.asBottomSheet && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          final ctx = _nameFieldKey.currentContext;
          if (kDebugMode) {
            debugPrint(
              '[DeviceEditDialog] scrollToName: nameFieldKey.currentContext=${ctx != null}',
            );
          }
          if (ctx != null) {
            Scrollable.ensureVisible(
              ctx,
              alignment: 0.2,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            );
          }
        });
      });
    }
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
    _nameFocusNode.removeListener(_onNameFocusChange);
    _nameController.dispose();
    _nameFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    const isDarkMode = false;
    if (kDebugMode && widget.asBottomSheet) {
      final viewInsets = MediaQuery.of(context).viewInsets.bottom;
      debugPrint(
        '[DeviceEditDialog] build: asBottomSheet=${widget.asBottomSheet} '
        'size=${screenWidth}x$screenHeight viewInsets.bottom=$viewInsets _isEditMode=$_isEditMode',
      );
    }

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
      child: widget.asBottomSheet
          ? _buildSheetContentWrapped(context, screenWidth, screenHeight, isDarkMode)
          : Dialog(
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
          color: AppTheme.backgroundWhite,
          borderRadius: BorderRadius.circular(
            screenWidth * 0.06,
          ),
          border: Border.all(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: _buildSheetContent(context, screenWidth, screenHeight, isDarkMode),
            ),
          ),
        ),
      ),
    );
  }

  /// When shown as bottom sheet, wrap in scroll so content never overflows when keyboard is open.
  Widget _buildSheetContentWrapped(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    if (!widget.asBottomSheet) {
      return _buildSheetContent(context, screenWidth, screenHeight, isDarkMode);
    }
    // Single scrollable column so sheet never overflows when keyboard shrinks available height.
    final viewInsets = MediaQuery.of(context).viewInsets;
    if (kDebugMode) {
      debugPrint(
        '[DeviceEditDialog] _buildSheetContentWrapped: asBottomSheet=true '
        'viewInsets.bottom=${viewInsets.bottom} size=${MediaQuery.of(context).size} '
        '_isEditMode=$_isEditMode',
      );
    }
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Padding(
        padding: EdgeInsets.only(bottom: viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(context, screenWidth, screenHeight, isDarkMode),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.06),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  KeyedSubtree(
                    key: _nameFieldKey,
                    child: _buildInputField(
                      context: context,
                      label: 'Name',
                      controller: _nameController,
                      screenWidth: screenWidth,
                      isDarkMode: isDarkMode,
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.02),
                  _buildAreaDropdown(
                    context: context,
                    screenWidth: screenWidth,
                    isDarkMode: isDarkMode,
                  ),
                ],
              ),
            ),
            _isEditMode
                ? _buildSaveButton(context, screenWidth, screenHeight, isDarkMode)
                : _buildExitButton(context, screenWidth, screenHeight, isDarkMode),
          ],
        ),
      ),
    );
  }

  Widget _buildSheetContent(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildHeader(context, screenWidth, screenHeight, isDarkMode),
        Flexible(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.06),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildInputField(
                    context: context,
                    label: 'Name',
                    controller: _nameController,
                    screenWidth: screenWidth,
                    isDarkMode: isDarkMode,
                  ),
                  SizedBox(height: screenHeight * 0.02),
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
        _isEditMode
            ? _buildSaveButton(context, screenWidth, screenHeight, isDarkMode)
            : _buildExitButton(context, screenWidth, screenHeight, isDarkMode),
      ],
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
                  color: AppTheme.createProfileTitleColor,
                ),
              ),
            ),
          ),

          // Menu button with PopupMenuButton
          PopupMenuButton<String>(
            icon: Icon(
              Icons.more_vert,
              color: AppTheme.createProfileIconColor,
              size: screenWidth * 0.06,
            ),
            color: AppTheme.backgroundWhite,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 8,
            onSelected: (value) {
              if (value == 'edit') {
                if (kDebugMode) {
                  debugPrint(
                    '[DeviceEditDialog] Edit selected: setting _isEditMode=true, '
                    'will requestFocus on name field',
                  );
                }
                setState(() {
                  _isEditMode = true;
                });
                // Auto-focus name field when entering edit mode
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  if (kDebugMode) {
                    debugPrint(
                      '[DeviceEditDialog] postFrameCallback: requesting focus on _nameFocusNode',
                    );
                  }
                  _nameFocusNode.requestFocus();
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
                      color: AppTheme.createProfileTitleColor,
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
                        color: const Color(0xFFFF393C),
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
                          color: AppTheme.createProfileTitleColor,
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
                          color: const Color(0xFFFF393C),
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
            color: AppTheme.createProfileTitleColor,
          ),
        ),
        SizedBox(height: screenWidth * 0.02),
        Container(
          decoration: BoxDecoration(
            color: _isEditMode
                ? AppTheme.createProfileInputBgColor
                : AppTheme.createProfileInputBgColor.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(screenWidth * 0.02),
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
                  ? AppTheme.createProfileTitleColor
                  : AppTheme.createProfileTitleColor.withValues(alpha: 0.6),
              fontSize: screenWidth * 0.04,
            ),
            decoration: InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(
                horizontal: screenWidth * 0.04,
                vertical: screenWidth * 0.03,
              ),
              hintStyle: TextStyle(
                color: AppTheme.createProfileHintColor,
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
                color: AppTheme.createProfileTitleColor,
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
                        ? AppTheme.createProfileInputBgColor
                        : AppTheme.createProfileInputBgColor.withValues(
                            alpha: 0.6,
                          ),
                    borderRadius: BorderRadius.circular(screenWidth * 0.02),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _selectedArea ?? 'Select Area',
                        style: TextStyle(
                          color: _selectedArea != null
                              ? (_isEditMode
                                  ? AppTheme.createProfileTitleColor
                                  : AppTheme.createProfileTitleColor.withValues(
                                      alpha: 0.6,
                                    ))
                              : (_isEditMode
                                  ? AppTheme.createProfileHintColor
                                  : AppTheme.createProfileHintColor.withValues(
                                      alpha: 0.6,
                                    )),
                          fontSize: screenWidth * 0.04,
                        ),
                      ),
                      Icon(
                        Icons.arrow_drop_down,
                        color: _isEditMode
                            ? AppTheme.createProfileIconColor
                            : AppTheme.createProfileIconColor.withValues(
                                alpha: 0.6,
                              ),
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
    showAppBottomSheet<void>(
      context,
      builder: (sheetContext) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select Area',
              style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                sheetContext,
                AppSpacing.s12,
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: areaNames.length,
                itemBuilder: (context, index) {
                  final areaName = areaNames[index];
                  final isSelected = _selectedArea == areaName;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      areaName,
                      style: AppTextStyles.body(
                        color: isSelected
                            ? AppTheme.splashButtonBackgroundColor
                            : AppTheme.createProfileTitleColor,
                      ).copyWith(
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    trailing: isSelected
                        ? Icon(
                            Icons.check,
                            color: AppTheme.splashButtonBackgroundColor,
                          )
                        : null,
                    onTap: () {
                      setState(() {
                        _selectedArea = areaName;
                      });
                      Navigator.of(sheetContext).pop();
                    },
                  );
                },
              ),
            ),
          ],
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
            color: AppTheme.createProfileIconColor,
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
                color: AppTheme.createProfileHintColor,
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
                        AppTheme.splashButtonBackgroundColor,
                      ),
                    ),
                  )
                : Text(
                    'Save',
                          style: TextStyle(
                      fontSize: screenWidth * 0.04,
                            fontWeight: FontWeight.w500,
                      color: AppTheme.splashButtonBackgroundColor,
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
    showAppBottomSheet<void>(
      context,
      builder: (sheetContext) {
        return ConfirmationDialog(
          title: 'Are you sure?',
          message:
              'Deleting this device will remove it from your list and you will not be able to control it through the app unless you reconnect it. Do you want to continue?',
          primaryButtonText: 'Delete',
          secondaryButtonText: 'Cancel',
          isDestructive: true,
          onPrimaryAction: () {
            Navigator.of(sheetContext).pop();
            _deleteDevice(context);
          },
          onSecondaryAction: () => Navigator.of(sheetContext).pop(),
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
    showAppBottomSheet<void>(
      context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) => Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(
            AppTheme.splashButtonBackgroundColor,
          ),
        ),
      ),
    );

    final success = await viewModel.deleteDevice(widget.device.id);
    
    if (!mounted) return;
    Navigator.of(context).pop(); // Close loading sheet

    if (success) {
      if (!mounted) return;
      showAppBottomSheet<void>(
        context,
        builder: (sheetContext) {
          return SuccessDialog(
            title: 'Device has been deleted',
            message: 'The device has been successfully removed from your list.',
            buttonText: 'Okay',
            onButtonPressed: () {
              Navigator.of(sheetContext).pop(); // close success sheet
              Navigator.of(context).pop(); // close edit sheet
            },
          );
        },
      );
    } else {
      if (!mounted) return;
      showAppBottomSheet<void>(
        context,
        builder: (sheetContext) {
          return SuccessDialog(
            title: 'Delete failed',
            message:
                'Failed to delete device. Some devices cannot be removed from Home Assistant.',
            buttonText: 'Okay',
            onButtonPressed: () => Navigator.of(sheetContext).pop(),
          );
        },
      );
    }
  }

  void _showDisableConfirmation(BuildContext context) {
    showAppBottomSheet<void>(
      context,
      builder: (sheetContext) {
        return ConfirmationDialog(
          title: 'Are you sure?',
          message:
              'Disabling this device will prevent it from being used in Home Assistant. You can enable it again later. Do you want to continue?',
          primaryButtonText: 'Disable',
          secondaryButtonText: 'Cancel',
          isDestructive: true,
          onPrimaryAction: () {
            Navigator.of(sheetContext).pop();
            _disableDevice(context);
          },
          onSecondaryAction: () => Navigator.of(sheetContext).pop(),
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
    showAppBottomSheet<void>(
      context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) => Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(
            AppTheme.splashButtonBackgroundColor,
          ),
        ),
      ),
    );

    final success = await viewModel.disableDevice(widget.device.id);
    
    if (!mounted) return;
    Navigator.of(context).pop(); // Close loading sheet

    if (success) {
      if (!mounted) return;
      // Update local state
      setState(() {
        _isDisabled = true;
      });

      if (!mounted) return;
      showAppBottomSheet<void>(
        context,
        builder: (sheetContext) {
          return SuccessDialog(
            title: 'Device has been disabled',
            message: 'The device has been successfully disabled.',
            buttonText: 'Okay',
            onButtonPressed: () => Navigator.of(sheetContext).pop(),
          );
        },
      );
    } else {
      if (!mounted) return;
      showAppBottomSheet<void>(
        context,
        builder: (sheetContext) {
          return SuccessDialog(
            title: 'Disable failed',
            message: 'Failed to disable device. Please try again.',
            buttonText: 'Okay',
            onButtonPressed: () => Navigator.of(sheetContext).pop(),
          );
        },
      );
    }
  }

  Future<void> _enableDevice(BuildContext context) async {
    if (!mounted) return;

    final viewModel = widget.viewModel ??
        Provider.of<DevicesViewModel>(context, listen: false);

    // Show loading indicator
    if (!mounted) return;
    showAppBottomSheet<void>(
      context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) => Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(
            AppTheme.splashButtonBackgroundColor,
          ),
        ),
      ),
    );

    final success = await viewModel.enableDevice(widget.device.id);
    
    if (!mounted) return;
    Navigator.of(context).pop(); // Close loading sheet

    if (success) {
      if (!mounted) return;
      // Update local state
      setState(() {
        _isDisabled = false;
      });

      if (!mounted) return;
      showAppBottomSheet<void>(
        context,
        builder: (sheetContext) {
          return SuccessDialog(
            title: 'Device has been enabled',
            message: 'The device has been successfully enabled.',
            buttonText: 'Okay',
            onButtonPressed: () => Navigator.of(sheetContext).pop(),
          );
        },
      );
    } else {
      // Show error dialog
      if (!mounted) return;
      showAppBottomSheet<void>(
        context,
        builder: (sheetContext) {
          return SuccessDialog(
            title: 'Enable failed',
            message: 'Failed to enable device. Please try again.',
            buttonText: 'Okay',
            onButtonPressed: () => Navigator.of(sheetContext).pop(),
          );
        },
      );
    }
  }
}
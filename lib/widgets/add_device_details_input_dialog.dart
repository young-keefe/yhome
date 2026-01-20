import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/areas_service.dart';
import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/login_viewmodel.dart';
import 'app_bottom_sheet.dart';

class AddDeviceDetailsInputDialog extends StatefulWidget {
  final String? deviceName;
  final String? deviceId; // Device registry ID or flow ID
  final String? flowId; // Flow ID for create_entry step
  final String? stepId; // Step ID to determine if this is create_entry
  final bool asBottomSheet;

  const AddDeviceDetailsInputDialog({
    super.key,
    this.deviceName,
    this.deviceId,
    this.flowId,
    this.stepId,
    this.asBottomSheet = false,
  });

  @override
  State<AddDeviceDetailsInputDialog> createState() =>
      _AddDeviceDetailsInputDialogState();
}

class _AddDeviceDetailsInputDialogState
    extends State<AddDeviceDetailsInputDialog> {
  final TextEditingController _deviceNameController = TextEditingController();
  String? _selectedArea;
  bool _isDropdownOpen = false;
  final TextEditingController _newAreaController = TextEditingController();
  bool _isAddingNewArea = false;
  final AreasService _areasService = AreasService();
  final GlobalKey _areaFieldKey = GlobalKey();
  OverlayEntry? _overlayEntry;
  bool _isSaving = false;

  List<String> _getAreas() {
    final fetchedAreas = _areasService.getAreaNames();

    // Use fetched areas if available, otherwise use default areas
    if (fetchedAreas.isNotEmpty) {
      return fetchedAreas;
    }
    return ['Living room', 'Bed room', 'kitchen', 'garage', 'office'];
  }

  @override
  void initState() {
    super.initState();
    // Fetch areas when dialog is opened if not already loaded
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchAreasIfNeeded();
    });
  }

  Future<void> _fetchAreasIfNeeded() async {
    // Fetch if not loaded, not currently loading, or if areas list is empty
    final currentAreas = _areasService.getAreaNames();
    final shouldFetch =
        (!_areasService.hasLoaded || currentAreas.isEmpty) &&
        !_areasService.isLoading;

    if (shouldFetch) {
      try {
        // Get access token from LoginViewModel
        final loginViewModel = Provider.of<LoginViewModel>(
          context,
          listen: false,
        );
        final tokenData = await loginViewModel.getStoredTokenData();

        if (tokenData != null) {
          final accessToken = tokenData['access_token'] as String;
          await _areasService.fetchAreas(accessToken);
          // Force rebuild after areas are fetched
          if (mounted) {
            setState(() {});
          }
        }
      } catch (e) {
        // Error fetching areas
      }
    }
  }

  void _showDropdownOverlay() {
    if (_overlayEntry != null) return;

    final RenderBox? renderBox =
        _areaFieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);

    _overlayEntry = OverlayEntry(
      builder: (context) => Stack(
        children: [
          // Invisible tap detector to close dropdown when tapping outside
          Positioned.fill(
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _isDropdownOpen = false;
                });
                _hideDropdownOverlay();
              },
              child: Container(color: Colors.transparent),
            ),
          ),
          // Dropdown content
          Positioned(
            left: offset.dx,
            top: offset.dy + size.height,
            width: size.width,
            child: Material(
              color: Colors.transparent,
              elevation: 8,
              child: GestureDetector(
                onTap: () {
                  // Prevent closing when tapping inside dropdown
                },
                child: ListenableBuilder(
                  listenable: _areasService,
                  builder: (context, child) {
                    final areas = _getAreas();

                    if (_areasService.isLoading && areas.isEmpty) {
                      return Container(
                        padding: EdgeInsets.all(AppSpacing.s16),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundWhite,
                          borderRadius: BorderRadius.circular(
                            ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s8,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppTheme.createProfileTitleColor,
                                ),
                              ),
                            ),
                            SizedBox(width: AppSpacing.s12),
                            Text(
                              'Loading areas...',
                              style: AppTextStyles.body(
                                color: AppTheme.createProfileTitleColor,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    if (areas.isEmpty) {
                      return Container(
                        padding: EdgeInsets.all(AppSpacing.s16),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundWhite,
                          borderRadius: BorderRadius.circular(
                            ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s8,
                            ),
                          ),
                        ),
                        child: Text(
                          'No areas available',
                          style: AppTextStyles.body(
                            color: AppTheme.createProfileTitleColor,
                          ),
                        ),
                      );
                    }

                    return Container(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(context).size.height * 0.3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundWhite,
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s8,
                          ),
                        ),
                        border: Border.all(
                          color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                          width: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s1,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ListView(
                        shrinkWrap: true,
                        physics: const ClampingScrollPhysics(),
                        children: [
                          ...areas.map((area) {
                            return GestureDetector(
                              onTap: () {
                                setState(() {
                                  _selectedArea = area;
                                  _isDropdownOpen = false;
                                  _isAddingNewArea = false;
                                });
                                _hideDropdownOverlay();
                              },
                              child: Container(
                                width: double.infinity,
                                padding: EdgeInsets.symmetric(
                                  horizontal:
                                      ResponsiveUtils.getResponsiveSpacing(
                                        context,
                                        AppSpacing.s16,
                                      ),
                                  vertical:
                                      ResponsiveUtils.getResponsiveSpacing(
                                        context,
                                        AppSpacing.s16,
                                      ),
                                ),
                                decoration: BoxDecoration(
                                  border: Border(
                                    top: BorderSide(
                                      color: AppTheme.createProfileHintColor.withValues(alpha: 0.3)
                                          .withOpacity(0.3),
                                      width:
                                          ResponsiveUtils.getResponsiveSpacing(
                                            context,
                                            AppSpacing.s1,
                                          ),
                                    ),
                                  ),
                                ),
                                child: Text(
                                  area,
                                  style:
                                      AppTextStyles.body(
                                        color:
                                            AppTheme.createProfileTitleColor,
                                      ).copyWith(
                                        fontSize:
                                            ResponsiveUtils.getResponsiveFontSize(
                                              context,
                                              16,
                                            ),
                                      ),
                                ),
                              ),
                            );
                          }),
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _isDropdownOpen = false;
                                _isAddingNewArea = false;
                              });
                              _hideDropdownOverlay();
                              _showAddAreaBottomSheet();
                            },
                            child: Container(
                              width: double.infinity,
                              padding: EdgeInsets.symmetric(
                                horizontal: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s16,
                                ),
                                vertical: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s16,
                                ),
                              ),
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(
                                    color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                                    width: ResponsiveUtils.getResponsiveSpacing(
                                      context,
                                      AppSpacing.s1,
                                    ),
                                  ),
                                ),
                              ),
                              child: Text(
                                'Add new Area',
                                style: AppTextStyles.body(
                                  color: AppTheme.splashButtonBackgroundColor,
                                ).copyWith(
                                  fontSize: ResponsiveUtils.getResponsiveFontSize(
                                    context,
                                    16,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  void _hideDropdownOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  Future<void> _showAddAreaBottomSheet() async {
    final controller = TextEditingController();

    await showAppBottomSheet<void>(
      context,
      builder: (sheetContext) {
        bool isSubmitting = false;
        String? errorText;

        return StatefulBuilder(
          builder: (context, setState) {
            Future<void> submit() async {
              final raw = controller.text.trim();
              if (raw.isEmpty) {
                setState(() => errorText = 'Please enter an area name');
                return;
              }

              final exists = _areasService.areas.any(
                (a) => a.name.trim().toLowerCase() == raw.toLowerCase(),
              );
              if (exists) {
                setState(() => errorText = 'Area name already exists');
                return;
              }

              setState(() {
                isSubmitting = true;
                errorText = null;
              });

              try {
                final loginViewModel = Provider.of<LoginViewModel>(
                  sheetContext,
                  listen: false,
                );
                final tokenData = await loginViewModel.getStoredTokenData();
                if (tokenData == null) {
                  throw Exception('No access token available');
                }

                final accessToken = tokenData['access_token'] as String;
                final websocket = HomeAssistantWebSocket();
                final connected = await websocket.connect(accessToken);
                if (!connected) {
                  throw Exception('Failed to connect to WebSocket');
                }

                final createResp = await websocket.sendCommand(
                  'config/area_registry/create',
                  {'id': 1, 'type': 'config/area_registry/create', 'name': raw},
                );

                if (createResp == null || createResp['success'] != true) {
                  final msg = (createResp?['error']?['message'] ??
                          'Failed to create area')
                      .toString();
                  throw Exception(msg);
                }

                // Refresh areas and auto-select the new one
                final listResp = await websocket.sendCommand(
                  'config/area_registry/list',
                  {'id': 2, 'type': 'config/area_registry/list'},
                );
                if (listResp != null && listResp['success'] == true) {
                  final areasList = listResp['result'] as List<dynamic>?;
                  if (areasList != null) {
                    _areasService.setAreasFromData(areasList);
                    // Force a rebuild by notifying listeners
                    _areasService.notifyListeners();
                  }
                }

                if (!mounted) return;
                setState(() => isSubmitting = false);
                this.setState(() {
                  _selectedArea = raw;
                });

                if (mounted) {
                  Navigator.of(sheetContext).pop();
                }
              } catch (e) {
                if (!mounted) return;
                setState(() {
                  isSubmitting = false;
                  errorText = e.toString().replaceFirst('Exception: ', '');
                });
              }
            }

            final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;

            return AnimatedPadding(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Add Area',
                            style: AppTextStyles.h3(
                              color: AppTheme.createProfileTitleColor,
                            ).copyWith(fontWeight: FontWeight.w700),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              sheetContext,
                              AppSpacing.s16,
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: AppTheme.createProfileInputBgColor,
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  sheetContext,
                                  AppSpacing.s12,
                                ),
                              ),
                              border: Border.all(
                                color: AppTheme.createProfileHintColor.withValues(
                                  alpha: 0.3,
                                ),
                                width: 1,
                              ),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: ResponsiveUtils.getResponsiveSpacing(
                                sheetContext,
                                AppSpacing.s12,
                              ),
                            ),
                            child: TextField(
                              controller: controller,
                              enabled: !isSubmitting,
                              decoration: InputDecoration(
                                hintText: 'Area name',
                                hintStyle: AppTextStyles.body(
                                  color: AppTheme.createProfileHintColor,
                                ),
                                border: InputBorder.none,
                              ),
                              style: AppTextStyles.body(
                                color: AppTheme.createProfileTitleColor,
                              ),
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => submit(),
                            ),
                          ),
                          if (errorText != null) ...[
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                sheetContext,
                                AppSpacing.s12,
                              ),
                            ),
                            Text(
                              errorText!,
                              style: AppTextStyles.bodySmall(
                                color: AppTheme.createProfileErrorTextColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      sheetContext,
                      AppSpacing.s12,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.of(sheetContext).pop(),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: AppTheme.createProfileHintColor.withValues(
                                alpha: 0.5,
                              ),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  sheetContext,
                                  AppSpacing.s12,
                                ),
                              ),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: AppTextStyles.button(
                              color: AppTheme.createProfileTitleColor,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: ResponsiveUtils.getResponsiveSpacing(
                          sheetContext,
                          AppSpacing.s12,
                        ),
                      ),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isSubmitting ? null : submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.splashButtonBackgroundColor,
                            disabledBackgroundColor:
                                AppTheme.splashButtonBackgroundColor.withValues(
                              alpha: 0.5,
                            ),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  sheetContext,
                                  AppSpacing.s12,
                                ),
                              ),
                            ),
                          ),
                          child: isSubmitting
                              ? SizedBox(
                                  width: ResponsiveUtils.getResponsiveIconSize(
                                    sheetContext,
                                    AppSpacing.s20,
                                  ),
                                  height: ResponsiveUtils.getResponsiveIconSize(
                                    sheetContext,
                                    AppSpacing.s20,
                                  ),
                                  child: const CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : Text(
                                  'Create',
                                  style: AppTextStyles.button(
                                    color: AppTheme.textWhite,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _hideDropdownOverlay();
    _deviceNameController.dispose();
    _newAreaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _areasService,
      builder: (context, child) {
        return GestureDetector(
          onTap: () {
            // Close dropdown when tapping outside
            if (_isDropdownOpen) {
              setState(() {
                _isDropdownOpen = false;
              });
              _hideDropdownOverlay();
            }
          },
          child: widget.asBottomSheet
              ? _buildSheetBody(context)
              : Dialog(
                  backgroundColor: Colors.transparent,
                  insetPadding: EdgeInsets.symmetric(
                    horizontal: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s20,
                    ),
                  ),
                  child: _buildDialogBody(context),
                ),
        );
      },
    );
  }

  Widget _buildDialogBody(BuildContext context) {
    return GestureDetector(
      onTap: () {},
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.backgroundWhite,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          border: Border.all(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: SingleChildScrollView(
          clipBehavior: Clip.none,
          child: Padding(
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
            ),
            child: _buildFormContent(context),
          ),
        ),
      ),
    );
  }

  Widget _buildSheetBody(BuildContext context) {
    // In bottom sheet mode, the outer container/padding is handled by `showAppBottomSheet`.
    return SingleChildScrollView(
      clipBehavior: Clip.none,
      child: _buildFormContent(context),
    );
  }

  Widget _buildFormContent(BuildContext context) {
    const isDarkMode = false;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Enter Device Details for ${widget.deviceName ?? 'Device'}',
          style: AppTextStyles.h2(color: AppTheme.createProfileTitleColor).copyWith(
            fontSize: ResponsiveUtils.getResponsiveFontSize(context, 24),
          ),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
        ),
        Text(
          'Fill in some information about the device.',
          style: AppTextStyles.body(color: AppTheme.createProfileHintColor).copyWith(
            fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
          ),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s32),
        ),
        _buildAreaInputField(context, isDarkMode),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
        ),
        _buildDeviceNameInputField(context, isDarkMode),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s32),
        ),
        _buildSaveButton(context),
      ],
    );
  }

  Widget _buildAreaInputField(BuildContext context, bool isDarkMode) {
    return Container(
      padding: EdgeInsets.only(
        top: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Input field
          GestureDetector(
            key: _areaFieldKey,
            onTap: () {
              setState(() {
                _isDropdownOpen = !_isDropdownOpen;
                _isAddingNewArea = false;
              });
              if (_isDropdownOpen) {
                _showDropdownOverlay();
              } else {
                _hideDropdownOverlay();
              }
            },
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.backgroundWhite,
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                border: Border.all(
                  color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s1,
                  ),
                ),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
                vertical: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _selectedArea ?? 'Area',
                      style:
                          AppTextStyles.body(
                            color: _selectedArea != null
                                ? AppTheme.createProfileTitleColor
                                : AppTheme.createProfileTitleColor.withOpacity(
                                    0.5,
                                  ),
                          ).copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              16,
                            ),
                          ),
                    ),
                  ),
                  Icon(
                    _isDropdownOpen
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: AppTheme.createProfileTitleColor,
                    size: ResponsiveUtils.getResponsiveIconSize(
                      context,
                      AppSpacing.s24,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Label
          Positioned(
            left: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
            top: ResponsiveUtils.getResponsiveSpacing(context, -AppSpacing.s4),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s4,
                ),
              ),
              color: AppTheme.backgroundWhite,
              child: Text(
                'Area',
                style:
                    AppTextStyles.body(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        12,
                      ),
                    ),
              ),
            ),
          ),

          // New Area Input (shown when "Add new Area" is selected)
          // (Removed) Inline "new area" popup UI.
          // Use the bottom sheet flow via the dropdown item "Add new Area".
        ],
      ),
    );
  }

  Widget _buildDeviceNameInputField(BuildContext context, bool isDarkMode) {
    return Container(
      padding: EdgeInsets.only(
        top: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Stack(
        children: [
          TextFormField(
            controller: _deviceNameController,
            style: AppTextStyles.body(color: AppTheme.createProfileTitleColor)
                .copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                ),
            decoration: InputDecoration(
              hintText: 'Name',
              hintStyle:
                  AppTextStyles.body(
                    color: AppTheme.createProfileHintColor,
                  ).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      16,
                    ),
                  ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide(
                  color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s1,
                  ),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide(
                  color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s1,
                  ),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide(
                  color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s2,
                  ),
                ),
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
                vertical: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
            ),
          ),

          // Label
          Positioned(
            left: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
            top: ResponsiveUtils.getResponsiveSpacing(context, -AppSpacing.s4),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s4,
                ),
              ),
              color: AppTheme.backgroundWhite,
              child: Text(
                'Device Name',
                style:
                    AppTextStyles.body(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        12,
                      ),
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Get device registry ID from IEEE address
  Future<String?> _getDeviceRegistryId(
    HomeAssistantWebSocket websocket,
    String ieeeAddress,
  ) async {
    try {
      // Query device registry to find device by identifiers
      final response = await websocket.sendCommand(
        'config/device_registry/list',
        {'id': 1, 'type': 'config/device_registry/list'},
      );

      if (response != null && response['success'] == true) {
        final devicesList = response['result'] as List<dynamic>?;
        if (devicesList != null) {
          for (final device in devicesList) {
            final deviceData = device as Map<String, dynamic>;
            final identifiers = deviceData['identifiers'] as List<dynamic>?;

            // Check if any identifier matches the IEEE address
            if (identifiers != null) {
              for (final identifier in identifiers) {
                final identifierList = identifier as List<dynamic>?;
                if (identifierList != null && identifierList.length >= 2) {
                  final value = identifierList[1]?.toString();
                  if (value == ieeeAddress) {
                    return deviceData['id']?.toString();
                  }
                }
              }
            }
          }
        }
      }
    } catch (e) {
      // Error getting device registry ID
    }
    return null;
  }

  Future<void> _saveDeviceDetails() async {
    if (_deviceNameController.text.isEmpty || _selectedArea == null) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      // Get access token
      final loginViewModel = Provider.of<LoginViewModel>(
        context,
        listen: false,
      );
      final tokenData = await loginViewModel.getStoredTokenData();

      if (tokenData == null) {
        throw Exception('No access token available');
      }

      final accessToken = tokenData['access_token'] as String;

      // Get area ID from area name
      final area = _areasService.getAreaByName(_selectedArea!);
      final areaId = area?.areaId;

      if (areaId == null) {
        throw Exception('Area not found: $_selectedArea');
      }

      // Check if this is create_entry step - use REST API
      if (widget.stepId == 'create_entry' && widget.flowId != null) {
        await _submitConfigFlowStep(accessToken, widget.flowId!, areaId);
      } else {
        // Use existing WebSocket flow for device registry update
        await _updateDeviceRegistry(accessToken, areaId);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  // Submit config flow step using REST API (for create_entry)
  Future<void> _submitConfigFlowStep(
    String accessToken,
    String flowId,
    String areaId,
  ) async {
    final serverManager = ServerManager();
    final baseUrl = serverManager.getApiBaseUrl();

    final client = HttpClient();
    try {
      final uri = Uri.parse('$baseUrl/api/config/config_entries/flow/$flowId');
      final request = await client.postUrl(uri);
      request.headers.add('Authorization', 'Bearer $accessToken');
      request.headers.add('Content-Type', 'application/json');

      // Prepare request body with device name and area_id
      final requestBody = <String, dynamic>{
        'name': _deviceNameController.text,
        'area_id': areaId,
      };

      request.write(jsonEncode(requestBody));
      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();

      final data = jsonDecode(responseBody);

      // Check if config entry was created successfully
      if (data['type'] == 'create_entry') {
        if (mounted) {
          // Close dialog
          Navigator.of(context).pop(true); // Return true to indicate success

          // Show success message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Device "${_deviceNameController.text}" added successfully',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else if (data['errors'] != null) {
        // Handle validation errors
        final errors = data['errors'] as Map<String, dynamic>?;
        final errorMessages = <String>[];
        errors?.forEach((key, value) {
          if (value is List) {
            errorMessages.addAll(value.map((e) => e.toString()));
          } else {
            errorMessages.add(value.toString());
          }
        });
        throw Exception(errorMessages.join(', '));
      } else {
        throw Exception('Unexpected response: ${data['type']}');
      }
    } finally {
      client.close(force: true);
    }
  }

  // Update device registry using WebSocket (for existing devices)
  Future<void> _updateDeviceRegistry(String accessToken, String areaId) async {
    if (widget.deviceId == null) {
      throw Exception('Device ID not found');
    }

    // Connect to WebSocket
    final websocket = HomeAssistantWebSocket();
    final connected = await websocket.connect(accessToken);

    if (!connected) {
      throw Exception('Failed to connect to WebSocket');
    }

    try {
      // Get device registry ID from IEEE address
      // final deviceRegistryId = await _getDeviceRegistryId(
      //   websocket,
      //   widget.deviceId!,
      // );
      //
      // if (deviceRegistryId == null) {
      //   throw Exception('Device not found in device registry');
      // }

      // Prepare update payload
      final updatePayload = <String, dynamic>{
        'id': 1,
        'type': 'config/device_registry/update',
        'device_id': widget.deviceId,
      };

      // Add area_id if area is selected
      if (areaId.isNotEmpty) {
        updatePayload['area_id'] = areaId;
      }

      // Add name_by_user if device name is provided
      if (_deviceNameController.text.isNotEmpty) {
        updatePayload['name_by_user'] = _deviceNameController.text.trim();
      }

      // Send update command
      final response = await websocket.sendCommand(
        'config/device_registry/update',
        updatePayload,
      );

      if (response != null && response['success'] == true) {
        if (mounted) {
          // Close dialog
          Navigator.of(context).pop(true); // Return true to indicate success

          // Show success message
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Device "${_deviceNameController.text}" updated successfully',
              ),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        final errorMessage = response?['error']?['message'] ?? 'Unknown error';
        throw Exception('Failed to update device: $errorMessage');
      }
    } finally {
      websocket.disconnect();
    }
  }

  Widget _buildSaveButton(BuildContext context) {
    return Center(
      child: TextButton(
        onPressed: _isSaving
            ? null
            : () {
                if (_deviceNameController.text.isNotEmpty &&
                    _selectedArea != null) {
                  _saveDeviceDetails();
                }
              },
        child: _isSaving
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
            : Text(
                'Save',
                style:
                    AppTextStyles.body(
                      color: AppTheme.splashButtonBackgroundColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                      fontWeight: FontWeight.w700,
                    ),
              ),
      ),
    );
  }
}

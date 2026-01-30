import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/automate_viewmodel.dart';
import '../viewmodels/select_devices_viewmodel.dart';
import '../viewmodels/select_states_viewmodel.dart';
import '../viewmodels/login_viewmodel.dart';
import '../services/home_assistant_websocket.dart';
import 'actions_screen.dart';
import 'scene_details_screen.dart';

class SelectStatesScreen extends StatelessWidget {
  final List<DeviceItem> selectedDevices;
  final bool isAutomationFlow;
  final bool isEditMode;
  final String? editSceneId;
  final String? editAutomationId;
  final String? initialSceneName;
  final String? initialAutomationName;
  final AutomateViewModel? automateViewModel;

  const SelectStatesScreen({
    super.key,
    required this.selectedDevices,
    this.isAutomationFlow = false,
    this.isEditMode = false,
    this.editSceneId,
    this.editAutomationId,
    this.initialSceneName,
    this.initialAutomationName,
    this.automateViewModel,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SelectStatesViewModel(
        selectedDevices: selectedDevices,
        isEditMode: isEditMode,
        editSceneId: editSceneId,
        editAutomationId: editAutomationId,
        automateViewModel: automateViewModel,
      ),
      child: _SelectStatesScreenContent(
        isAutomationFlow: isAutomationFlow,
        selectedDevices: selectedDevices,
        isEditMode: isEditMode,
        editSceneId: editSceneId,
        editAutomationId: editAutomationId,
        initialSceneName: initialSceneName,
        initialAutomationName: initialAutomationName,
        automateViewModel: automateViewModel,
      ),
    );
  }
}

class _SelectStatesScreenContent extends StatefulWidget {
  final bool isAutomationFlow;
  final List<DeviceItem> selectedDevices;
  final bool isEditMode;
  final String? editSceneId;
  final String? editAutomationId;
  final String? initialSceneName;
  final String? initialAutomationName;
  final AutomateViewModel? automateViewModel;

  const _SelectStatesScreenContent({
    required this.isAutomationFlow,
    required this.selectedDevices,
    required this.isEditMode,
    this.editSceneId,
    this.editAutomationId,
    this.initialSceneName,
    this.initialAutomationName,
    this.automateViewModel,
  });

  @override
  State<_SelectStatesScreenContent> createState() =>
      _SelectStatesScreenContentState();
}

class _SelectStatesScreenContentState
    extends State<_SelectStatesScreenContent> {
  // Store selected action for each device
  final Map<String, String> _selectedActions = {};
  bool _hasLoadedActions = false; // Track if we've loaded actions from edit data
  
  // Store fetched device automation actions per device (full objects with entity_id, type) - same as actions_screen
  final Map<String, List<Map<String, dynamic>>> _deviceAutomationActions = {};
  final Map<String, String> _entityIdToRegistryId = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.updateStatusBarStyle();
      
      // Pre-fetch device automation actions for all devices
      _prefetchDeviceAutomationActions();
    });
  }
  
  /// Fetch entity registry map (entity_id -> registry id) for matching API action entity_ids.
  Future<void> _fetchEntityRegistryMap(HomeAssistantWebSocket websocket) async {
    try {
      final viewModel = Provider.of<SelectStatesViewModel>(context, listen: false);
      final entityIds = viewModel.deviceStates.map((s) => s.id).where((id) => id.isNotEmpty).toSet().toList();
      if (entityIds.isEmpty) return;

      final response = await websocket.sendCommand(
        'config/entity_registry/get_entries',
        {'entity_ids': entityIds},
      );
      if (response == null || response['success'] != true) return;

      final result = response['result'];
      if (result is! Map<String, dynamic>) return;

      for (final entry in result.entries) {
        final entityId = entry.key;
        final value = entry.value;
        if (value is Map<String, dynamic>) {
          final id = value['id']?.toString();
          if (id != null && id.isNotEmpty) _entityIdToRegistryId[entityId] = id;
        }
      }
    } catch (_) {}
  }

  /// Pre-fetch device automation actions (full objects) and entity registry - same approach as actions_screen.
  Future<void> _prefetchDeviceAutomationActions() async {
    final viewModel = Provider.of<SelectStatesViewModel>(context, listen: false);

    if (viewModel.isLoading || viewModel.deviceStates.isEmpty) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) _prefetchDeviceAutomationActions();
      });
      return;
    }

    final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
    final tokenData = await loginViewModel.getStoredTokenData();
    if (tokenData == null) return;

    final websocket = HomeAssistantWebSocket();
    final connected = await websocket.connect(tokenData['access_token'] as String);
    if (!connected) return;

    await _fetchEntityRegistryMap(websocket);

    final Set<String> fetchedDeviceIds = {};
    for (var deviceState in viewModel.deviceStates) {
      final deviceId = deviceState.deviceId;
      if (deviceId != null && deviceId.isNotEmpty && fetchedDeviceIds.add(deviceId)) {
        final actions = await _fetchDeviceAutomationActions(deviceId);
        _deviceAutomationActions[deviceId] = actions;
      }
    }
    websocket.disconnect();
    if (mounted) setState(() {});
  }

  /// Fetch device automation actions (full objects with entity_id, type) - same as actions_screen.
  Future<List<Map<String, dynamic>>> _fetchDeviceAutomationActions(String deviceId) async {
    try {
      final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
      final tokenData = await loginViewModel.getStoredTokenData();
      if (tokenData == null) return [];

      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(tokenData['access_token'] as String);
      if (!connected) return [];

      final response = await websocket.sendCommand(
        'device_automation/action/list',
        {'device_id': deviceId},
      );
      websocket.disconnect();

      if (response != null && response['success'] == true) {
        final actions = response['result'] as List<dynamic>?;
        if (actions != null && actions.isNotEmpty) {
          final list = <Map<String, dynamic>>[];
          for (final action in actions) {
            if (action is Map<String, dynamic> && action['type'] != null && action['type'].toString().isNotEmpty) {
              list.add(Map<String, dynamic>.from(action));
            }
          }
          return list;
        }
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Get supported action types for this row - filter by entity_id / registry id (same as actions_screen).
  List<String> _getSupportedActions(String domain, String? deviceId, String entityId) {
    if (deviceId == null || !_deviceAutomationActions.containsKey(deviceId)) {
      return ['turn_on', 'turn_off', 'toggle'];
    }
    final allActions = _deviceAutomationActions[deviceId]!;
    final registryId = _entityIdToRegistryId[entityId];
    final filtered = allActions.where((action) {
      final actionEntityId = action['entity_id']?.toString() ?? '';
      return actionEntityId.isEmpty ||
          actionEntityId == entityId ||
          (registryId != null && registryId.isNotEmpty && actionEntityId == registryId);
    });
    final types = filtered.map((a) => a['type']?.toString()).whereType<String>().toSet().toList();
    if (types.isEmpty) return ['turn_on', 'turn_off', 'toggle'];
    if (widget.isAutomationFlow) {
      return types.where((a) => a != 'toggle').toList();
    }
    return types;
  }

  /// Get current action label to display
  String _getCurrentActionLabel(
    DeviceStateItem deviceState,
    List<String> supportedActions,
    String domain,
  ) {
    final selectedAction = _selectedActions[deviceState.id];
    if (selectedAction != null) {
      if (widget.isAutomationFlow) {
        // For automation flow, show simplified labels and never show toggle
        if (selectedAction == 'turn_on') {
          return 'ON';
        } else if (selectedAction == 'turn_off') {
          return 'OFF';
        } else if (selectedAction == 'toggle') {
          // Fallback: if toggle somehow selected, show based on current state
          return deviceState.state.toLowerCase() == 'on' ? 'ON' : 'OFF';
        }
      }
      return selectedAction.replaceAll('_', ' ').toUpperCase();
    }
    
    // Default based on state
    if (deviceState.state.toLowerCase() == 'on') {
      if (domain == 'light' && supportedActions.contains('set_brightness')) {
        return 'SET BRIGHTNESS';
      }
      // If toggle is available and not in automation flow, default to toggle
      if (!widget.isAutomationFlow && supportedActions.contains('toggle')) {
        return 'TOGGLE';
      }
      return widget.isAutomationFlow ? 'ON' : 'TURN ON';
    } else {
      // If toggle is available and not in automation flow, default to toggle
      if (!widget.isAutomationFlow && supportedActions.contains('toggle')) {
        return 'TOGGLE';
      }
      return widget.isAutomationFlow ? 'OFF' : 'TURN OFF';
    }
  }

  /// Show action selection dialog
  void _showActionSelectionDialog(
    BuildContext context,
    DeviceStateItem deviceState,
    List<String> supportedActions,
    String domain,
    SelectStatesViewModel viewModel,
  ) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: screenHeight * 0.8,
        ),
        child: Container(
        decoration: BoxDecoration(
          color: AppTheme.backgroundWhite,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(screenWidth * 0.05),
            topRight: Radius.circular(screenWidth * 0.05),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.all(screenWidth * 0.05),
              child: Text(
                'Select Action',
                style: AppTextStyles.h4(
                  color: AppTheme.createProfileTitleColor,
                ),
              ),
            ),
            Divider(
              color: AppTheme.createProfileHintColor,
              height: 1,
            ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
            ...supportedActions.map((action) {
              final isSelected = _selectedActions[deviceState.id] == action;
              // Get display label for action
              String actionLabel;
              if (widget.isAutomationFlow) {
                // For automation flow, show simplified labels
                if (action == 'turn_on') {
                  actionLabel = 'ON';
                } else if (action == 'turn_off') {
                  actionLabel = 'OFF';
                } else {
                  actionLabel = action.replaceAll('_', ' ').toUpperCase();
                }
              } else {
                actionLabel = action.replaceAll('_', ' ').toUpperCase();
              }
              
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedActions[deviceState.id] = action;
                    deviceState.actionType = action; // Store action type in device state
                    
                    // Update device state based on action
                    if (action == 'toggle') {
                      // Toggle the current state
                      final currentState = deviceState.state.toLowerCase();
                      final newState = currentState == 'on' ? 'off' : 'on';
                      viewModel.updateToggleState(deviceState.id, newState);
                      
                      // IMPORTANT: Re-set actionType after updateToggleState in case it was cleared
                      // Get the deviceState from viewModel to ensure we're updating the right reference
                      final updatedDeviceState = viewModel.deviceStates.firstWhere(
                        (ds) => ds.id == deviceState.id,
                        orElse: () => deviceState,
                      );
                      updatedDeviceState.actionType = action;
                      
                      if (newState == 'off' && deviceState.deviceType == DeviceType.slider) {
                        viewModel.updateSliderValue(deviceState.id, 0.0);
                      }
                    } else if (action.contains('turn_on') || action.contains('set_brightness') || action.contains('open')) {
                      viewModel.updateToggleState(deviceState.id, 'on');
                      // Re-set actionType after updateToggleState
                      final updatedDeviceState = viewModel.deviceStates.firstWhere(
                        (ds) => ds.id == deviceState.id,
                        orElse: () => deviceState,
                      );
                      updatedDeviceState.actionType = action;
                      // For set_brightness, if slider is at 0, set a default brightness
                      if (action == 'set_brightness' && deviceState.sliderValue == 0.0) {
                        viewModel.updateSliderValue(deviceState.id, 50.0 / 100.0); // Set to 50%
                      }
                    } else if (action.contains('turn_off') || action.contains('close') || action.contains('stop')) {
                      viewModel.updateToggleState(deviceState.id, 'off');
                      // Re-set actionType after updateToggleState
                      final updatedDeviceState = viewModel.deviceStates.firstWhere(
                        (ds) => ds.id == deviceState.id,
                        orElse: () => deviceState,
                      );
                      updatedDeviceState.actionType = action;
                      if (deviceState.deviceType == DeviceType.slider) {
                        viewModel.updateSliderValue(deviceState.id, 0.0);
                      }
                    }
                  });
                  Navigator.pop(context);
                },
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.05,
                    vertical: screenHeight * 0.02,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.createProfileInputBgColor
                        : Colors.transparent,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          actionLabel,
                          style: AppTextStyles.body(
                            color: AppTheme.createProfileTitleColor,
                          ).copyWith(
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ),
                      if (isSelected)
                        Icon(
                          Icons.check,
                          color: AppTheme.createProfileIconColor,
                          size: screenWidth * 0.06,
                        ),
                    ],
                  ),
                ),
              );
                      }).toList(),
            SizedBox(height: screenHeight * 0.02),
          ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const isDarkMode = false;

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            _buildHeader(context, isDarkMode),

            // Search Bar
            _buildSearchBar(context, isDarkMode),

            if (!widget.isAutomationFlow)
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),

            if (widget.isAutomationFlow)
              Padding(
                padding: ResponsiveUtils.getResponsiveHorizontalPadding(
                  context,
                ),
                child: Text(
                  'Select states of devices in order to trigger action',
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.createProfileHintColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),

            // Device States List
            Expanded(child: _buildDeviceStatesList(context, isDarkMode)),

            // Bottom Navigation
            _buildBottomNavigation(context, isDarkMode),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isDarkMode) {
    final iconSize = ResponsiveUtils.getResponsiveIconSize(context, 24.0);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s20,
        ),
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(
              Icons.close,
              color: AppTheme.createProfileTitleColor,
              size: iconSize,
            ),
          ),
          Expanded(
            child: Text(
              widget.isAutomationFlow
                  ? 'Device Conditions'
                  : 'Select States(s)',
              textAlign: TextAlign.center,
              style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
            ),
          ),
          SizedBox(width: iconSize), // Balance the close button
        ],
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context, bool isDarkMode) {
    final iconSize = ResponsiveUtils.getResponsiveIconSize(context, 20.0);
    final searchBarHeight = ResponsiveUtils.getResponsiveButtonHeight(context);
    final borderRadius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );
    final horizontalPadding = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s16,
    );

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s20,
        ),
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Container(
        height: searchBarHeight,
        decoration: BoxDecoration(
          color: AppTheme.createProfileInputBgColor,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        child: Row(
          children: [
            SizedBox(width: horizontalPadding),
            SvgPicture.asset(
              'assets/images/search_light.svg',
              width: iconSize,
              height: iconSize,
              colorFilter: ColorFilter.mode(
                AppTheme.createProfileIconColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
            ),
            Expanded(
              child: Text(
                AppConstants.searchPlaceholder,
                style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
              ),
            ),
            SvgPicture.asset(
              'assets/images/search_trail_light.svg',
              width: iconSize,
              height: iconSize,
              colorFilter: ColorFilter.mode(
                AppTheme.createProfileIconColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(width: horizontalPadding),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceStatesList(BuildContext context, bool isDarkMode) {
    return Consumer<SelectStatesViewModel>(
      builder: (context, viewModel, child) {
        // Load selected actions from device states when they're loaded (for edit mode pre-fill)
        // Only do this once when loading completes, not on every rebuild
        if (!viewModel.isLoading && viewModel.deviceStates.isNotEmpty && !_hasLoadedActions) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            // Load selected actions from device states (for edit mode pre-fill)
            // Only set actions for devices that have actionType from edit data
            // Clear any existing selections first to ensure clean state
            _selectedActions.clear();
            
            for (var deviceState in viewModel.deviceStates) {
              // Only set action if device has actionType from edit data
              // Devices without matching edit data won't have actionType set
              if (deviceState.actionType != null) {
                _selectedActions[deviceState.id] = deviceState.actionType!;
              }
            }
            _hasLoadedActions = true;
            setState(() {});
          });
        }

        if (viewModel.isLoading) {
          return Center(
            child: CircularProgressIndicator(
              color: AppTheme.splashButtonBackgroundColor,
            ),
          );
        }

        if (viewModel.error != null) {
          final errorIconSize = ResponsiveUtils.getResponsiveIconSize(
            context,
            48.0,
          );

          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  color: AppTheme.createProfileErrorTextColor,
                  size: errorIconSize,
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                Padding(
                  padding: ResponsiveUtils.getResponsiveHorizontalPadding(
                    context,
                  ),
                  child: Text(
                  viewModel.error!,
                  style: AppTextStyles.body(
                    color: AppTheme.createProfileTitleColor,
                  ),
                  textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          );
        }

        if (viewModel.deviceStates.isEmpty) {
          return Center(
            child: Text(
              'No device states available',
              style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
            ),
          );
        }

        final borderRadius = ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s12,
        );

        return Container(
          margin: EdgeInsets.symmetric(
            horizontal: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s20,
            ),
          ),
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            border: Border.all(
              color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
              width: AppSpacing.s1,
            ),
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(borderRadius),
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: viewModel.deviceStates.length,
              itemBuilder: (context, index) {
                final deviceState = viewModel.deviceStates[index];
                return _buildDeviceStateItem(
                  context,
                  deviceState,
                  viewModel,
                  isDarkMode,
                  index < viewModel.deviceStates.length - 1,
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildDeviceStateItem(
    BuildContext context,
    DeviceStateItem deviceState,
    SelectStatesViewModel viewModel,
    bool isDarkMode,
    bool showDivider,
  ) {
    final hasSlider = deviceState.deviceType == DeviceType.slider;
    final hasToggle = deviceState.deviceType == DeviceType.toggle;

    final iconSize = ResponsiveUtils.getResponsiveIconSize(context, 24.0);
    final arrowIconSize = ResponsiveUtils.getResponsiveIconSize(context, 16.0);
    final borderRadius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s8,
    );
    final horizontalPadding = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s16,
    );
    final verticalPadding = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s16,
    );
    final buttonPadding = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );
    final thumbRadius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );
    final trackHeight = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s4,
    );

    return Column(
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            vertical: verticalPadding,
            horizontal: horizontalPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Person/Device Icon
                  Icon(
                    Icons.person_outline,
                    color: AppTheme.createProfileIconColor,
                    size: iconSize,
                  ),
                  SizedBox(
                    width: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s16,
                    ),
                  ),
                  // Device Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          deviceState.name,
                          style: AppTextStyles.body(
                            color: AppTheme.createProfileTitleColor,
                          ).copyWith(fontWeight: FontWeight.w500),
                        ),
                        SizedBox(
                          height: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s4,
                          ),
                        ),
                        Text(
                          deviceState.location,
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.createProfileHintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // State Control - Show action selection for both toggle and slider devices
                  if (hasToggle || hasSlider)
                    GestureDetector(
                      onTap: () {
                        final supportedActions = _getSupportedActions(deviceState.domain, deviceState.deviceId, deviceState.id);
                        _showActionSelectionDialog(
                          context,
                          deviceState,
                          supportedActions,
                          deviceState.domain,
                          viewModel,
                        );
                      },
                      child: Container(
                          padding: EdgeInsets.symmetric(
                          horizontal: buttonPadding,
                          vertical: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s8,
                          ),
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.createProfileInputBgColor,
                          borderRadius: BorderRadius.circular(borderRadius),
                          ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _getCurrentActionLabel(
                                deviceState,
                                _getSupportedActions(deviceState.domain, deviceState.deviceId, deviceState.id),
                                deviceState.domain,
                              ),
                            style: AppTextStyles.bodySmall(
                              color: AppTheme.createProfileTitleColor,
                            ).copyWith(fontWeight: FontWeight.w500),
                            ),
                            SizedBox(
                              width: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s4,
                          ),
                        ),
                        Icon(
                              Icons.arrow_drop_down,
                          color: AppTheme.createProfileIconColor,
                              size: arrowIconSize,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              // Slider Control
              if (hasSlider) ...[
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s12,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: AppTheme.splashButtonBackgroundColor,
                          inactiveTrackColor:
                              AppTheme.createProfileHintColor.withValues(
                                alpha: 0.3,
                              ),
                          thumbColor: AppTheme.splashButtonBackgroundColor,
                          thumbShape: RoundSliderThumbShape(
                            enabledThumbRadius: thumbRadius,
                          ),
                          trackHeight: trackHeight,
                        ),
                        child: Slider(
                          value:
                              deviceState.sliderValue /
                              100.0, // Convert percentage to 0.0-1.0
                          min: 0.0,
                          max: 1.0,
                          onChanged: (value) {
                            viewModel.updateSliderValue(deviceState.id, value);
                            // Automatically set state to 'on' when slider is moved above 0
                            if (value > 0 &&
                                deviceState.state.toLowerCase() == 'off') {
                              viewModel.updateToggleState(deviceState.id, 'on');
                            }
                          },
                        ),
                      ),
                    ),
                    SizedBox(
                      width: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s12,
                      ),
                    ),
                    Container(
                      width: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s56,
                      ),
                      padding: EdgeInsets.symmetric(
                        horizontal: buttonPadding,
                        vertical: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s2,
                        ),
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.createProfileInputBgColor,
                        borderRadius: BorderRadius.circular(borderRadius),
                      ),
                      child: Text(
                        '${deviceState.sliderValue.toInt()}%',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySmall(
                          color: AppTheme.createProfileTitleColor,
                        ).copyWith(fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (showDivider)
          Container(
            height: AppSpacing.s1,
            margin: EdgeInsets.symmetric(horizontal: horizontalPadding),
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
          ),
      ],
    );
  }

  Widget _buildBottomNavigation(BuildContext context, bool isDarkMode) {
    final buttonHeight = ResponsiveUtils.getResponsiveButtonHeight(context);
    final iconSize = ResponsiveUtils.getResponsiveIconSize(context, 20.0);
    final borderRadius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );
    final padding = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s20,
    );

    return Container(
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        border: Border(
          top: BorderSide(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
            width: AppSpacing.s1,
          ),
        ),
      ),
      child: Row(
        children: [
          // Back Button
          Expanded(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                height: buttonHeight,
                decoration: BoxDecoration(
                  color: AppTheme.splashButtonBackgroundColor,
                  borderRadius: BorderRadius.circular(borderRadius),
                  boxShadow: const [
                    BoxShadow(
                      color: AppTheme.shadowColor,
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.arrow_back,
                      color: AppTheme.textWhite,
                      size: iconSize,
                    ),
                    SizedBox(
                      width: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s8,
                      ),
                    ),
                    Text(
                      'Back',
                      style: AppTextStyles.button(
                        color: AppTheme.textWhite,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s12,
            ),
          ),
          // Next Button
          Expanded(
            child: GestureDetector(
              onTap: () {
                if (widget.isAutomationFlow) {
                  // Navigate to Actions screen for automation flow
                  // Use AutomateViewModel from widget parameter or try to get from context
                  AutomateViewModel? automateVm = widget.automateViewModel;
                  if (automateVm == null) {
                    try {
                      automateVm = Provider.of<AutomateViewModel>(context, listen: false);
                    } catch (e) {
                      // Not available
                    }
                  }
                  
                  // Store device trigger states in AutomateViewModel before navigating
                  if (automateVm != null) {
                    final viewModel = Provider.of<SelectStatesViewModel>(context, listen: false);
                    final deviceStates = viewModel.deviceStates;
                    automateVm.setDeviceTriggerStates(deviceStates);
                  }
                  
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ActionsScreen(
                        selectedDevices: widget.selectedDevices,
                        isEditMode: widget.isEditMode,
                        editAutomationId: widget.editAutomationId,
                        initialAutomationName: widget.initialAutomationName,
                        automateViewModel: automateVm,
                      ),
                    ),
                  );
                } else {
                  // Navigate to Scene Details for scene flow
                  final viewModel = Provider.of<SelectStatesViewModel>(
                    context,
                    listen: false,
                  );
                  // Use AutomateViewModel from widget parameter or try to get from context
                  AutomateViewModel? automateVm = widget.automateViewModel;
                  if (automateVm == null) {
                    try {
                      automateVm = Provider.of<AutomateViewModel>(
                        context,
                        listen: false,
                      );
                    } catch (e) {
                      // Not available
                    }
                  }

                  // Ensure action types are synced from _selectedActions to deviceStates before navigating
                  // Sync action types: if user hasn't explicitly selected an action but the UI shows a default,
                  // we need to infer what action should be used based on the current label shown
                  for (var deviceState in viewModel.deviceStates) {
                    final selectedAction = _selectedActions[deviceState.id];
                    if (selectedAction != null) {
                      deviceState.actionType = selectedAction;
                    } else if (deviceState.actionType != null) {
                      // If deviceState already has actionType but not in _selectedActions, keep it
                      _selectedActions[deviceState.id] = deviceState.actionType!;
                    } else {
                      // If no actionType is set, infer from the current label that would be shown
                      // This handles the case where user sees "TOGGLE" as default but hasn't explicitly selected it
                      final supportedActions = _getSupportedActions(deviceState.domain, deviceState.deviceId, deviceState.id);
                      final currentLabel = _getCurrentActionLabel(deviceState, supportedActions, deviceState.domain);
                      
                      // Infer action type from the label that would be shown
                      String? inferredAction;
                      if (currentLabel == 'TOGGLE' && supportedActions.contains('toggle')) {
                        inferredAction = 'toggle';
                      } else if (currentLabel == 'TURN ON' || currentLabel == 'ON') {
                        inferredAction = 'turn_on';
                      } else if (currentLabel == 'TURN OFF' || currentLabel == 'OFF') {
                        inferredAction = 'turn_off';
                      } else if (currentLabel == 'SET BRIGHTNESS') {
                        inferredAction = 'set_brightness';
                      }
                      
                      if (inferredAction != null) {
                        deviceState.actionType = inferredAction;
                        _selectedActions[deviceState.id] = inferredAction;
                      }
                    }
                  }

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (newContext) => SceneDetailsScreen(
                        selectedDevices: widget.selectedDevices,
                        isEditMode: widget.isEditMode,
                        editSceneId: widget.editSceneId,
                        initialName: widget.initialSceneName,
                        deviceStates: viewModel.deviceStates,
                        automateViewModel: automateVm,
                      ),
                    ),
                  );
                }
              },
              child: Container(
                height: buttonHeight,
                decoration: BoxDecoration(
                  color: AppTheme.splashButtonBackgroundColor,
                  borderRadius: BorderRadius.circular(borderRadius),
                  boxShadow: const [
                    BoxShadow(
                      color: AppTheme.shadowColor,
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Next',
                      style: AppTextStyles.button(
                        color: AppTheme.textWhite,
                      ),
                    ),
                    SizedBox(
                      width: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s8,
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: AppTheme.textWhite,
                      size: iconSize,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

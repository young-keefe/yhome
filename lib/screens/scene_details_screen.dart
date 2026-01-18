import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/automate_viewmodel.dart';
import '../viewmodels/scene_details_viewmodel.dart';
import '../viewmodels/select_devices_viewmodel.dart';
import '../viewmodels/select_states_viewmodel.dart';

class SceneDetailsScreen extends StatelessWidget {
  final bool isEditMode;
  final String? editSceneId;
  final String? initialName;
  final List<DeviceStateItem>? deviceStates;
  final AutomateViewModel? automateViewModel; // Pass from parent
  final List<DeviceItem>? selectedDevices;

  const SceneDetailsScreen({
    super.key,
    this.selectedDevices,
    this.isEditMode = false,
    this.editSceneId,
    this.initialName,
    this.deviceStates,
    this.automateViewModel,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SceneDetailsViewModel(),
      child: automateViewModel != null
          ? ChangeNotifierProvider.value(
              value: automateViewModel!,
              child: _SceneDetailsScreenContent(
                isEditMode: isEditMode,
                editSceneId: editSceneId,
                initialName: initialName,
                deviceStates: deviceStates,
                automateViewModel: automateViewModel!,
              ),
            )
          : _SceneDetailsScreenContent(
              isEditMode: isEditMode,
              editSceneId: editSceneId,
              initialName: initialName,
              deviceStates: deviceStates,
              automateViewModel: null,
            ),
    );
  }
}

class _SceneDetailsScreenContent extends StatefulWidget {
  final bool isEditMode;
  final String? editSceneId;
  final String? initialName;
  final List<DeviceStateItem>? deviceStates;
  final AutomateViewModel? automateViewModel;

  const _SceneDetailsScreenContent({
    required this.isEditMode,
    this.editSceneId,
    this.initialName,
    this.deviceStates,
    this.automateViewModel,
  });

  @override
  State<_SceneDetailsScreenContent> createState() =>
      _SceneDetailsScreenContentState();
}

class _SceneDetailsScreenContentState
    extends State<_SceneDetailsScreenContent> {
  final TextEditingController _sceneNameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.updateStatusBarStyle();

      // Set initial name if provided
      if (widget.initialName != null) {
        _sceneNameController.text = widget.initialName!;
      }
    });
  }

  @override
  void dispose() {
    _sceneNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            _buildHeader(context, screenWidth, false),

            SizedBox(height: screenHeight * 0.03),

            // Scene Name Input Field
            Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
              child: _buildSceneNameField(
                context,
                screenHeight,
                screenWidth,
                false,
              ),
            ),

            const Spacer(),

            // Bottom Navigation Buttons
            _buildBottomNavigation(
              context,
              screenWidth,
              screenHeight,
              false,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
        vertical: AppSpacing.s16,
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(
              Icons.close,
              color: AppTheme.createProfileTitleColor,
              size: screenWidth * 0.06,
            ),
          ),
          Expanded(
            child: Text(
              'Scene Details',
              textAlign: TextAlign.center,
              style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
            ),
          ),
          SizedBox(width: screenWidth * 0.06), // Balance the close button
        ],
      ),
    );
  }

  Widget _buildSceneNameField(
    BuildContext context,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Container(
      padding: EdgeInsets.only(
        top: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Stack(
        children: [
          TextFormField(
            controller: _sceneNameController,
            style: AppTextStyles.body(color: AppTheme.createProfileTitleColor)
                .copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                  fontWeight: FontWeight.bold,
                ),
            decoration: InputDecoration(
              hintText: AppConstants.namePlaceholder,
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
              filled: true,
              fillColor: AppTheme.createProfileInputBgColor,
            ),
          ),
          Positioned(
            left: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s6),
            top: ResponsiveUtils.getResponsiveSpacing(context, -AppSpacing.s6),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s8,
                ),
                vertical: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s2,
                ),
              ),
              decoration: const BoxDecoration(color: AppTheme.backgroundWhite),
              child: Text(
                'Scene Name',
                style:
                    AppTextStyles.bodySmall(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        12,
                      ),
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigation(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    final buttonHeight = ResponsiveUtils.getResponsiveButtonHeight(context);
    return Container(
      padding: EdgeInsets.all(screenWidth * 0.05),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        border: Border(
          top: BorderSide(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
            width: 1,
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
                  borderRadius: BorderRadius.circular(screenWidth * 0.03),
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
                      size: screenWidth * 0.05,
                    ),
                    SizedBox(width: screenWidth * 0.02),
                    Text(
                      'Back',
                      style: AppTextStyles.body(
                        color: AppTheme.textWhite,
                      ).copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(width: screenWidth * 0.03),
          // Finish Button
          Expanded(
            child: GestureDetector(
              onTap: () async {
                if (_sceneNameController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Scene name is required'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }

                // Show loading
                if (context.mounted) {
                  showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (context) => Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.automateTextColor,
                      ),
                    ),
                  );
                }

                try {
                  // Get AutomateViewModel from widget parameter
                  final automateViewModel = widget.automateViewModel;

                  if (automateViewModel == null) {
                    if (context.mounted) {
                      Navigator.of(context).pop(); // Close loading
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'AutomateViewModel not available. Please navigate from AutomateScreen.',
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                    return;
                  }

                  if (widget.isEditMode && widget.editSceneId != null) {
                    // Update existing scene
                    // Get current scene data first
                    final sceneData = await automateViewModel
                        .getSceneFromServer(widget.editSceneId!);
                    if (sceneData != null && !sceneData.containsKey('error')) {
                      // Convert device states to entities format
                      final entities = _convertDeviceStatesToEntities(
                        widget.deviceStates,
                      );
                      final result = await automateViewModel
                          .updateSceneOnServer(
                            widget.editSceneId!,
                            _sceneNameController.text,
                            entities,
                          );
                      if (context.mounted) {
                        Navigator.of(context).pop(); // Close loading
                        if (result != null && !result.containsKey('error')) {
                          await automateViewModel.fetchScenes();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Scene updated successfully'),
                              backgroundColor: Colors.green,
                            ),
                          );
                          Navigator.popUntil(context, (route) => route.isFirst);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                result?['error'] ?? 'Failed to update scene',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      }
                    } else {
                      if (context.mounted) {
                        Navigator.of(context).pop(); // Close loading
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Scene not found'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  } else {
                    // Create new scene
                    // Generate scene ID from name
                    final sceneId = _sceneNameController.text
                        .toLowerCase()
                        .replaceAll(RegExp(r'[^a-z0-9]'), '_')
                        .replaceAll(RegExp(r'_+'), '_')
                        .replaceAll(RegExp(r'^_|_$'), '');

                    // Convert device states to entities format
                    final entities = _convertDeviceStatesToEntities(
                      widget.deviceStates,
                    );
                    final result = await automateViewModel.createSceneOnServer(
                      sceneId,
                      _sceneNameController.text,
                      entities,
                    );
                    if (context.mounted) {
                      Navigator.of(context).pop(); // Close loading
                      if (result != null && !result.containsKey('error')) {
                        await automateViewModel.fetchScenes();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Scene created successfully'),
                            backgroundColor: Colors.green,
                          ),
                        );
                        Navigator.popUntil(context, (route) => route.isFirst);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              result?['error'] ?? 'Failed to create scene',
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  }
                } catch (e) {
                  if (context.mounted) {
                    Navigator.of(context).pop(); // Close loading
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              child: Container(
                height: buttonHeight,
                decoration: BoxDecoration(
                  color: AppTheme.splashButtonBackgroundColor,
                  borderRadius: BorderRadius.circular(screenWidth * 0.03),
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
                      'Finish',
                      style: AppTextStyles.body(
                        color: AppTheme.textWhite,
                      ).copyWith(fontWeight: FontWeight.bold),
                    ),
                    SizedBox(width: screenWidth * 0.02),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: AppTheme.textWhite,
                      size: screenWidth * 0.05,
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

  /// Convert DeviceStateItem list to Home Assistant entities format
  /// Entities format: { 'entity_id': { 'state': 'on', 'brightness': 255, ... } }
  /// Following Home Assistant API format as documented in HOMEASSISTANT_SCENES_AUTOMATIONS_CRUD.md
  Map<String, dynamic> _convertDeviceStatesToEntities(
    List<DeviceStateItem>? deviceStates,
  ) {
    final Map<String, dynamic> entities = {};

    if (deviceStates == null || deviceStates.isEmpty) {
      return entities;
    }

    for (var deviceState in deviceStates) {
      // Use actual entity ID from deviceState
      final entityId = deviceState.entityId;
      final domain = deviceState.domain;

      // Skip remote entities - they send commands, not states, so they're not suitable for scenes
      // Remote entities are used in automations as actions, not in scenes
      if (domain == 'remote') {
        continue;
      }

      final Map<String, dynamic> entityState = {};

      if (deviceState.deviceType == DeviceType.toggle) {
        // For toggle devices (switches, fans, media_player on/off, etc.)
        // Format: { "entity_id": "on" } or { "entity_id": "off" }
        // If action type is "toggle", store it as metadata to preserve it when editing
        final state = deviceState.state.toLowerCase();
        final actionType = deviceState.actionType;
        
        // Store action type if it's "toggle" to preserve it when editing
        if (actionType == 'toggle') {
          // Store as map with state and action_type to preserve toggle action
          final entityData = {
            'state': state,
            'action_type': 'toggle',
          };
          entities[entityId] = entityData;
        } else {
          // For other actions (turn_on, turn_off), use simple string format
          entities[entityId] = state;
        }
      } else if (deviceState.deviceType == DeviceType.slider) {
        // For slider devices (dimmers, brightness)
        // Format: { "entity_id": { "state": "on", "brightness": 255 } }
        // or { "entity_id": "off" } if brightness is 0
        final brightness = (deviceState.sliderValue * 255 / 100).round();
        final state = deviceState.state.toLowerCase();
        if (brightness > 0 && state == 'on') {
          // Light is on with brightness
          entityState['state'] = 'on';
          entityState['brightness'] = brightness;
          entities[entityId] = entityState;
        } else {
          // Light is off (brightness is 0 or state is off)
          entities[entityId] = 'off'; // Simple string format for off state
        }
      } else {
        // Fallback for other device types (media_player, etc.)
        final state = deviceState.state.toLowerCase();
        entities[entityId] = state;
      }
    }
    return entities;
  }
}

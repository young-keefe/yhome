import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/automate_viewmodel.dart';
import '../viewmodels/scene_details_viewmodel.dart';
import '../viewmodels/select_states_viewmodel.dart';
import '../viewmodels/select_devices_viewmodel.dart';

class AutomationDetailsScreen extends StatelessWidget {
  final bool isEditMode;
  final String? editAutomationId;
  final String? initialName;
  final List<DeviceStateItem>? actionDeviceStates;
  final AutomateViewModel? automateViewModel; // Pass from parent

  const AutomationDetailsScreen({
    super.key,
    this.isEditMode = false,
    this.editAutomationId,
    this.initialName,
    this.actionDeviceStates,
    this.automateViewModel,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SceneDetailsViewModel(),
      child: automateViewModel != null
          ? ChangeNotifierProvider.value(
              value: automateViewModel!,
              child: _AutomationDetailsScreenContent(
                isEditMode: isEditMode,
                editAutomationId: editAutomationId,
                initialName: initialName,
                actionDeviceStates: actionDeviceStates,
                automateViewModel: automateViewModel!,
              ),
            )
          : _AutomationDetailsScreenContent(
              isEditMode: isEditMode,
              editAutomationId: editAutomationId,
              initialName: initialName,
              actionDeviceStates: actionDeviceStates,
              automateViewModel: null,
            ),
    );
  }
}

class _AutomationDetailsScreenContent extends StatefulWidget {
  final bool isEditMode;
  final String? editAutomationId;
  final String? initialName;
  final List<DeviceStateItem>? actionDeviceStates;
  final AutomateViewModel? automateViewModel;

  const _AutomationDetailsScreenContent({
    required this.isEditMode,
    this.editAutomationId,
    this.initialName,
    this.actionDeviceStates,
    this.automateViewModel,
  });

  @override
  State<_AutomationDetailsScreenContent> createState() =>
      _AutomationDetailsScreenContentState();
}

class _AutomationDetailsScreenContentState
    extends State<_AutomationDetailsScreenContent> {
  final TextEditingController _automationNameController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      AppTheme.updateStatusBarStyle();

      // Set initial name if provided
      if (widget.initialName != null) {
        _automationNameController.text = widget.initialName!;
      } else if (widget.isEditMode &&
          widget.editAutomationId != null &&
          widget.automateViewModel != null) {
        // Load automation name from server if not provided
        try {
          final automationData = await widget.automateViewModel!
              .getAutomationFromServer(widget.editAutomationId!);
          if (automationData != null && !automationData.containsKey('error')) {
            final alias =
                automationData['alias']?.toString() ??
                automationData['name']?.toString();
            if (alias != null && alias.isNotEmpty) {
              _automationNameController.text = alias;
            }
          }
        } catch (e) {
          // Error loading automation name
        }
      }
    });
  }

  @override
  void dispose() {
    _automationNameController.dispose();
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

            // Automation Name Input Field
            Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
              child: _buildAutomationNameField(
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
              'Automation Details',
              textAlign: TextAlign.center,
              style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
            ),
          ),
          SizedBox(width: screenWidth * 0.06),
        ],
      ),
    );
  }

  Widget _buildAutomationNameField(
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
            controller: _automationNameController,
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
                'Automation Name',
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
                if (_automationNameController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Automation name is required'),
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

                  if (widget.isEditMode && widget.editAutomationId != null) {
                    // Update existing automation
                    final automationData = await automateViewModel
                        .getAutomationFromServer(widget.editAutomationId!);
                    if (automationData != null &&
                        !automationData.containsKey('error')) {
                      // Convert device states to actions format
                      final actions = _convertDeviceStatesToActions(
                        widget.actionDeviceStates,
                      );

                      // Build triggers - device triggers take priority over schedule triggers
                      final triggers = automateViewModel.buildTriggers();

                      final result = await automateViewModel
                          .updateAutomationOnServer(
                            widget.editAutomationId!,
                            alias: _automationNameController.text,
                            trigger: triggers.isNotEmpty
                                ? triggers
                                : null, // Only update trigger if data exists
                            action: actions,
                          );

                      if (context.mounted) {
                        Navigator.of(context).pop(); // Close loading
                        if (result != null && !result.containsKey('error')) {
                          await automateViewModel.fetchAutomations();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Automation updated successfully'),
                              backgroundColor: Colors.green,
                            ),
                          );
                          Navigator.popUntil(context, (route) => route.isFirst);
                        } else {
                          if (kDebugMode) {
                            debugPrint(
                              'AutomationDetailsScreen update automation API error: ${result?['error']}',
                            );
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                result?['error'] ??
                                    'Failed to update automation',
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
                            content: Text('Automation not found'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  } else {
                    // Create new automation
                    // Generate automation ID from name
                    final automationId = _automationNameController.text
                        .toLowerCase()
                        .replaceAll(RegExp(r'[^a-z0-9]'), '_')
                        .replaceAll(RegExp(r'_+'), '_')
                        .replaceAll(RegExp(r'^_|_$'), '');

                    // Convert device states to actions format
                    final actions = _convertDeviceStatesToActions(
                      widget.actionDeviceStates,
                    );

                    // Build triggers - device triggers take priority over schedule triggers
                    final triggers = automateViewModel.buildTriggers();
                    if (triggers.isEmpty) {
                      // Fallback to default schedule trigger if no trigger data exists
                      triggers.add({
                        'trigger': 'time',
                        'at': '12:00:00',
                        'weekday': [
                          'mon',
                          'tue',
                          'wed',
                          'thu',
                          'fri',
                          'sat',
                          'sun',
                        ],
                      });
                    }

                    final result = await automateViewModel
                        .createAutomationOnServer(
                          automationId,
                          _automationNameController.text,
                          triggers,
                          actions,
                        );

                    if (context.mounted) {
                      Navigator.of(context).pop(); // Close loading
                      if (result != null && !result.containsKey('error')) {
                        await automateViewModel.fetchAutomations();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Automation created successfully'),
                            backgroundColor: Colors.green,
                          ),
                        );
                        Navigator.popUntil(context, (route) => route.isFirst);
                      } else {
                        if (kDebugMode) {
                          debugPrint(
                            'AutomationDetailsScreen create automation API error: ${result?['error']}',
                          );
                        }
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              result?['error'] ?? 'Failed to create automation',
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  }
                } catch (e, stackTrace) {
                  if (kDebugMode) {
                    debugPrint(
                      'AutomationDetailsScreen save automation exception: $e',
                    );
                    debugPrint('AutomationDetailsScreen save stackTrace: $stackTrace');
                  }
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

  /// Convert DeviceStateItem list to Home Assistant actions format
  /// Uses device automation action format for supported domains (remote, light, switch, fan, cover, etc.)
  /// Uses service call format only for media_player (which doesn't support device automation actions)
  /// Device action format: { 'type': 'toggle', 'device_id': '...', 'entity_id': 'registry_id', 'domain': 'remote' }
  /// Service call format: { 'service': 'media_player.turn_on', 'target': { 'entity_id': 'media_player.xxx' } }
  List<Map<String, dynamic>> _convertDeviceStatesToActions(
    List<DeviceStateItem>? deviceStates,
  ) {
    final List<Map<String, dynamic>> actions = [];

    if (deviceStates == null || deviceStates.isEmpty) {
      return actions;
    }

    // Get SelectDevicesViewModel to access device entities (if available)
    SelectDevicesViewModel? selectDevicesViewModel;
    try {
      selectDevicesViewModel = Provider.of<SelectDevicesViewModel>(context, listen: false);
    } catch (e) {
      // SelectDevicesViewModel not available in this context, continue without it
      selectDevicesViewModel = null;
    }

    for (var deviceState in deviceStates) {
      final domain = deviceState.domain;
      final deviceId = deviceState.deviceId ?? '';
      final entityId = deviceState.entityId;
      
      // Determine action type - use from deviceState if available, otherwise default to 'toggle'
      String actionType = deviceState.actionType ?? 'toggle';
      final state = deviceState.state.toLowerCase();

      // For Android TV Remote devices: if domain is media_player and action is turn_on/turn_off,
      // use the remote entity with device automation action format instead
      if (domain == 'media_player' && 
          deviceId.isNotEmpty &&
          selectDevicesViewModel != null &&
          (actionType == 'turn_on' || actionType == 'turn_off' || 
           (actionType == 'toggle' && (state == 'on' || state == 'off')))) {
        // Check if this device has a remote entity (Android TV Remote)
        final deviceEntities = selectDevicesViewModel.getEntitiesForDevice(deviceId);
        final remoteEntity = deviceEntities.firstWhere(
          (e) => (e['ei']?.toString() ?? '').startsWith('remote.'),
          orElse: () => <String, dynamic>{},
        );
        
        if (remoteEntity.isNotEmpty) {
          // Use remote entity with device automation action format
          final remoteEntityId = remoteEntity['ei']?.toString() ?? '';
          final remoteEntityRegistryId = remoteEntity['id']?.toString() ?? remoteEntityId;
          
          // Normalize action type
          String normalizedActionType = actionType;
          if (actionType == 'turn_on' || (actionType == 'toggle' && state == 'on')) {
            normalizedActionType = 'turn_on';
          } else if (actionType == 'turn_off' || (actionType == 'toggle' && state == 'off')) {
            normalizedActionType = 'turn_off';
          }
          
          // Build action in device automation action format using remote entity
          // API format: device_id, domain, entity_id (registry UUID), type — no "action" key
          final action = {
            'type': normalizedActionType,
            'device_id': deviceId,
            'entity_id': remoteEntityRegistryId, // Remote entity registry ID (UUID format)
            'domain': 'remote',
          };
          actions.add(action);
          continue; // Skip the rest of the media_player handling
        }
      }

      // media_player domain doesn't support device automation actions, use service call format
      if (domain == 'media_player') {
        final entityId = deviceState.entityId; // Use full entity ID for service calls
        
        // Map action types to service calls
        String service;
        if (actionType == 'media_play') {
          service = 'media_player.media_play';
        } else if (actionType == 'media_pause') {
          service = 'media_player.media_pause';
        } else if (actionType == 'media_play_pause') {
          service = 'media_player.media_play_pause';
        } else if (actionType == 'media_stop') {
          service = 'media_player.media_stop';
        } else if (actionType == 'media_next_track') {
          service = 'media_player.media_next_track';
        } else if (actionType == 'media_previous_track') {
          service = 'media_player.media_previous_track';
        } else if (actionType == 'turn_on' || (actionType == 'toggle' && state == 'on')) {
          service = 'media_player.turn_on';
        } else {
          service = 'media_player.turn_off';
        }

        // Build action in service call format
        final action = {
          'service': service,
          'target': {
            'entity_id': entityId,
          },
        };
        actions.add(action);
      } else {
        // Z-Wave / device automation: use full selectedActionData when present (from device_automation/action/list)
        final selectedActionData = deviceState.selectedActionData;
        final isZwaveOrDeviceAction = (domain == 'lock' || domain == 'zwave_js') && deviceId.isNotEmpty;
        if (isZwaveOrDeviceAction && selectedActionData != null && selectedActionData.isNotEmpty) {
          final actionTypeStr = (selectedActionData['type'] ?? 'set_config_parameter').toString();
          final actionDomain = (selectedActionData['domain'] ?? 'zwave_js').toString();

          // set_lock_usercode / clear_lock_usercode: payload only device_id, domain, entity_id, type, code_slot, usercode (no endpoint, parameter, bitmask, subtype)
          if (actionTypeStr == 'set_lock_usercode' || actionTypeStr == 'clear_lock_usercode') {
            final action = <String, dynamic>{
              'device_id': deviceId,
              'domain': actionDomain,
              'type': actionTypeStr,
            };
            String? entityRegistryId = deviceState.entityRegistryId ?? deviceState.entityId ?? '';
            if (entityRegistryId.isEmpty || entityRegistryId.contains('.')) {
              if (selectDevicesViewModel != null) {
                final deviceEntities = selectDevicesViewModel.getEntitiesForDevice(deviceId);
                final entityIdToMatch = deviceState.entityId ?? '';
                for (var e in deviceEntities) {
                  if ((e['ei']?.toString() ?? '') == entityIdToMatch) {
                    final regId = e['id']?.toString();
                    if (regId != null && regId.isNotEmpty && !regId.contains('.')) {
                      entityRegistryId = regId;
                      break;
                    }
                  }
                }
              }
            }
            if (entityRegistryId != null && entityRegistryId.isNotEmpty && !entityRegistryId.contains('.')) {
              action['entity_id'] = entityRegistryId;
            }
            final params = deviceState.actionParams;
            if (params != null) {
              final codeSlot = params['code_slot']?.toString();
              if (codeSlot != null && codeSlot.isNotEmpty) action['code_slot'] = codeSlot;
              if (actionTypeStr == 'set_lock_usercode') {
                final usercode = params['usercode']?.toString();
                if (usercode != null && usercode.isNotEmpty) action['usercode'] = usercode;
              }
            }
            actions.add(action);
            continue;
          }

          // ping: minimal payload (device_id, domain, type only) — no entity_id, endpoint, parameter, etc.
          if (actionTypeStr == 'ping') {
            final action = <String, dynamic>{
              'device_id': deviceId,
              'domain': actionDomain,
              'type': actionTypeStr,
            };
            actions.add(action);
            continue;
          }

          // lock / unlock / open: minimal payload (device_id, domain, entity_id, type); use domain from action e.g. "lock"
          if (actionTypeStr == 'lock' || actionTypeStr == 'unlock' || actionTypeStr == 'open') {
            final action = <String, dynamic>{
              'device_id': deviceId,
              'domain': actionDomain,
              'type': actionTypeStr,
            };
            String? entityRegistryId = deviceState.entityRegistryId ?? deviceState.entityId ?? '';
            if (entityRegistryId.isEmpty || entityRegistryId.contains('.')) {
              if (selectDevicesViewModel != null) {
                final deviceEntities = selectDevicesViewModel.getEntitiesForDevice(deviceId);
                final entityIdToMatch = deviceState.entityId ?? '';
                for (var e in deviceEntities) {
                  if ((e['ei']?.toString() ?? '') == entityIdToMatch) {
                    final regId = e['id']?.toString();
                    if (regId != null && regId.isNotEmpty && !regId.contains('.')) {
                      entityRegistryId = regId;
                      break;
                    }
                  }
                }
              }
            }
            if (entityRegistryId != null && entityRegistryId.isNotEmpty && !entityRegistryId.contains('.')) {
              action['entity_id'] = entityRegistryId;
            }
            actions.add(action);
            continue;
          }

          // set_config_parameter / set_value / others: include endpoint, parameter, subtype, value; bitmask only when required (present and non-null)
          final action = <String, dynamic>{
            'device_id': deviceId,
            'domain': actionDomain,
            'type': actionTypeStr,
          };
          if (selectedActionData.containsKey('endpoint')) {
            final v = selectedActionData['endpoint'];
            action['endpoint'] = v is num ? v : (int.tryParse(v?.toString() ?? '') ?? 0);
          }
          if (selectedActionData.containsKey('parameter')) {
            final v = selectedActionData['parameter'];
            action['parameter'] = v is num ? v : (int.tryParse(v?.toString() ?? '') ?? 0);
          }
          // Include bitmask only when required (present in action and non-null)
          if (selectedActionData.containsKey('bitmask')) {
            final v = selectedActionData['bitmask'];
            if (v != null) {
              action['bitmask'] = v is num ? v : int.tryParse(v.toString());
            }
          }
          if (selectedActionData.containsKey('subtype')) {
            action['subtype'] = (selectedActionData['subtype'] ?? '').toString();
          }
          final needsEntityId = actionTypeStr != 'set_config_parameter' && actionTypeStr != 'set_value';
          if (needsEntityId) {
            String? entityRegistryId = deviceState.entityRegistryId ?? deviceState.entityId ?? '';
            if (entityRegistryId.isEmpty || entityRegistryId.contains('.')) {
              if (selectDevicesViewModel != null) {
                final deviceEntities = selectDevicesViewModel.getEntitiesForDevice(deviceId);
                final entityIdToMatch = deviceState.entityId ?? '';
                for (var e in deviceEntities) {
                  if ((e['ei']?.toString() ?? '') == entityIdToMatch) {
                    final regId = e['id']?.toString();
                    if (regId != null && regId.isNotEmpty && !regId.contains('.')) {
                      entityRegistryId = regId;
                      break;
                    }
                  }
                }
              }
            }
            if (entityRegistryId != null && entityRegistryId.isNotEmpty && !entityRegistryId.contains('.')) {
              action['entity_id'] = entityRegistryId;
            }
          }
          final params = deviceState.actionParams;
          if (params != null) {
            for (final e in params.entries) {
              if (e.key == 'type' || e.key == 'domain' || e.key == 'device_id') continue;
              if (e.value == null) continue;
              if (e.key == 'value') {
                final n = e.value is num ? e.value as num : (int.tryParse(e.value.toString()) ?? double.tryParse(e.value.toString()));
                if (n != null) action['value'] = n;
              } else if (e.key == 'code_slot' || e.key == 'usercode') {
                action[e.key] = e.value.toString();
              } else {
                action[e.key] = e.value;
              }
            }
          }
          if (actionTypeStr == 'set_config_parameter' && !action.containsKey('value')) {
            action['value'] = 0;
          }
          actions.add(action);
          continue;
        }
        // Fallback: legacy zwave_js handling when selectedActionData is null
        const lockOnlyTypes = ['lock', 'open', 'unlock'];
        final isZwaveLockNonLock = (domain == 'lock' || domain == 'zwave_js') &&
            deviceId.isNotEmpty &&
            (domain == 'zwave_js' || !lockOnlyTypes.contains(actionType));
        if (isZwaveLockNonLock) {
          final action = <String, dynamic>{
            'device_id': deviceId,
            'domain': 'zwave_js',
            'type': actionType.toString(),
          };
          if (actionType == 'set_lock_usercode' || actionType == 'clear_lock_usercode') {
            String entityRegistryId = deviceState.entityRegistryId ?? deviceState.entityId ?? '';
            if (entityRegistryId.isEmpty || entityRegistryId.contains('.')) {
              if (selectDevicesViewModel != null) {
                final deviceEntities = selectDevicesViewModel.getEntitiesForDevice(deviceId);
                final entityIdToMatch = deviceState.entityId ?? '';
                for (var e in deviceEntities) {
                  if ((e['ei']?.toString() ?? '') == entityIdToMatch) {
                    final regId = e['id']?.toString();
                    if (regId != null && regId.isNotEmpty && !regId.contains('.')) {
                      entityRegistryId = regId;
                      break;
                    }
                  }
                }
              }
            }
            if (entityRegistryId.isNotEmpty) action['entity_id'] = entityRegistryId;
            final params = deviceState.actionParams;
            if (params != null) {
              final codeSlot = params['code_slot']?.toString();
              if (codeSlot != null && codeSlot.isNotEmpty) action['code_slot'] = codeSlot;
              if (actionType == 'set_lock_usercode') {
                final usercode = params['usercode']?.toString();
                if (usercode != null && usercode.isNotEmpty) action['usercode'] = usercode;
              }
            }
          }
          actions.add(action);
          continue;
        }

        // For all other domains (remote, light, switch, fan, cover, lock, etc.), use device automation action format
        // API format: device_id, domain, entity_id (registry UUID), type — no "action" key
        String entityRegistryId = deviceState.entityRegistryId ?? deviceState.entityId ?? '';
        // If we don't have a registry UUID (e.g. device-only loaded action), resolve from viewModel
        if (entityRegistryId.isEmpty || entityRegistryId.contains('.')) {
          if (deviceId.isNotEmpty && selectDevicesViewModel != null) {
            final deviceEntities = selectDevicesViewModel.getEntitiesForDevice(deviceId);
            final entityIdToMatch = deviceState.entityId ?? '';
            for (var e in deviceEntities) {
              if ((e['ei']?.toString() ?? '') == entityIdToMatch) {
                final regId = e['id']?.toString();
                if (regId != null && regId.isNotEmpty && !regId.contains('.')) {
                  entityRegistryId = regId;
                  break;
                }
              }
            }
          }
        }
        
        // Normalize action type for device automation actions
        // Lock domain: only lock, open, unlock — use as-is
        String normalizedActionType = actionType;
        if (domain == 'lock') {
          // lock, open, unlock — use as-is
        } else if (actionType == 'set_brightness' || (actionType == 'turn_on' && deviceState.deviceType == DeviceType.slider)) {
          // For lights with brightness, we still use turn_on but brightness would need to be handled separately
          // For now, use turn_on - brightness can be added as a separate action if needed
          normalizedActionType = 'turn_on';
        } else if (actionType == 'open_cover') {
          normalizedActionType = 'open_cover';
        } else if (actionType == 'close_cover') {
          normalizedActionType = 'close_cover';
        } else if (actionType == 'stop_cover') {
          normalizedActionType = 'stop_cover';
        } else if (actionType == 'turn_on' || (actionType == 'toggle' && state == 'on')) {
          normalizedActionType = 'turn_on';
        } else if (actionType == 'turn_off' || (actionType == 'toggle' && state == 'off')) {
          normalizedActionType = 'turn_off';
        }
        // For other action types, keep as-is (e.g., 'toggle')

        // Build action in device automation action format (no "action" key — API rejects extra keys)
        // API expects 'type' to be a string
        final action = {
          'type': normalizedActionType.toString(),
          'device_id': deviceId,
          'entity_id': entityRegistryId, // Entity registry ID (UUID format)
          'domain': domain.toString(),
        };
        actions.add(action);
      }
    }
    
    return actions;
  }
}

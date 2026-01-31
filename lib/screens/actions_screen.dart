import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/select_devices_viewmodel.dart';
import '../viewmodels/select_states_viewmodel.dart';
import '../viewmodels/automate_viewmodel.dart';
import '../viewmodels/login_viewmodel.dart';
import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../models/discovered_server.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'automation_details_screen.dart';

class ActionsScreen extends StatelessWidget {
  final List<DeviceItem> selectedDevices;
  final bool isEditMode;
  final String? editAutomationId;
  final String? initialAutomationName;
  final AutomateViewModel? automateViewModel; // Pass from parent

  const ActionsScreen({
    super.key,
    required this.selectedDevices,
    this.isEditMode = false,
    this.editAutomationId,
    this.initialAutomationName,
    this.automateViewModel,
  });

  @override
  Widget build(BuildContext context) {
    // Use AutomateViewModel from widget parameter or try to get from context
    AutomateViewModel? automateViewModel = this.automateViewModel;
    if (automateViewModel == null) {
      try {
        automateViewModel = Provider.of<AutomateViewModel>(context, listen: false);
      } catch (e) {
        // Not available
      }
    }
    
    // Use SelectDevicesViewModel to fetch all available devices
    return ChangeNotifierProvider(
      create: (context) => SelectDevicesViewModel(
        isEditMode: isEditMode,
        editAutomationId: editAutomationId,
        automateViewModel: automateViewModel,
      ),
      child: automateViewModel != null
          ? ChangeNotifierProvider.value(
              value: automateViewModel,
              child: _ActionsScreenContent(
                selectedDevices: selectedDevices,
                isEditMode: isEditMode,
                editAutomationId: editAutomationId,
                initialAutomationName: initialAutomationName,
                automateViewModel: automateViewModel,
              ),
            )
          : _ActionsScreenContent(
              selectedDevices: selectedDevices,
              isEditMode: isEditMode,
              editAutomationId: editAutomationId,
              initialAutomationName: initialAutomationName,
              automateViewModel: null,
      ),
    );
  }
}

class _ActionsScreenContent extends StatefulWidget {
  final List<DeviceItem> selectedDevices; // Devices selected in Device Trigger(s) screen
  final bool isEditMode;
  final String? editAutomationId;
  final String? initialAutomationName;
  final AutomateViewModel? automateViewModel;

  const _ActionsScreenContent({
    required this.selectedDevices,
    required this.isEditMode,
    this.editAutomationId,
    this.initialAutomationName,
    this.automateViewModel,
  });

  @override
  State<_ActionsScreenContent> createState() => _ActionsScreenContentState();
}

class _ActionsScreenContentState extends State<_ActionsScreenContent> {
  // Store device states for actions
  final Map<String, DeviceStateItem> _deviceStatesMap = {};

  // Store selected action for each device
  final Map<String, String> _selectedActions = {};
  
  // Store fetched device automation actions for each device
  final Map<String, List<String>> _deviceAutomationActions = {};

  /// Which devices are included in the automation (checkbox checked). Key = device.id, value = true to include. Absent = not included (default unchecked).
  final Map<String, bool> _deviceIncluded = {};

  /// True only after all device actions have been fetched; show loader until then so selection never shows empty.
  bool _actionsFetchComplete = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.updateStatusBarStyle();

      final viewModel = Provider.of<SelectDevicesViewModel>(context, listen: false);
      viewModel.fetchEntities().then((_) async {
        if (!mounted) return;
        if (widget.isEditMode && widget.editAutomationId != null) {
          _loadExistingActions();
        }
        // Pre-fetch device automation actions for all devices; show loader until done so action selection never shows empty
        await _prefetchDeviceAutomationActions();
        if (mounted) {
          setState(() {
            _actionsFetchComplete = true;
          });
        }
      });
    });
  }

  /// Pre-fetch device automation actions for every device we display (same list as _buildActionsList).
  /// Fetches actions per device_id so each device (including 3-Load Relay lights) has actions ready.
  Future<void> _prefetchDeviceAutomationActions() async {
    final viewModel = Provider.of<SelectDevicesViewModel>(context, listen: false);
    final allDevices = viewModel.devices;
    final devices = widget.selectedDevices.isNotEmpty
        ? allDevices.where((d) => widget.selectedDevices.any((s) => s.id == d.id)).toList()
        : allDevices;

    final Set<String> fetchedDeviceIds = {};

    for (var device in devices) {
      final entities = viewModel.getEntitiesForDevice(device.id);
      if (entities.isEmpty) continue;

      // Get device_id from primary entity (same order as _buildDeviceActionItem: light > media_player > switch/fan > other)
      String? deviceId;
      for (var entity in entities) {
        final ei = entity['ei']?.toString() ?? '';
        if (ei.startsWith('light.')) {
          deviceId = entity['di']?.toString();
          break;
        }
      }
      if (deviceId == null) {
        for (var entity in entities) {
          final ei = entity['ei']?.toString() ?? '';
          if (ei.startsWith('media_player.')) {
            deviceId = entity['di']?.toString();
            break;
          }
        }
      }
      if (deviceId == null) {
        for (var entity in entities) {
          final ei = entity['ei']?.toString() ?? '';
          if (ei.startsWith('switch.') || ei.startsWith('fan.')) {
            deviceId = entity['di']?.toString();
            break;
          }
        }
      }
      if (deviceId == null) {
        deviceId = entities.first['di']?.toString();
      }

      if (deviceId != null &&
          deviceId.isNotEmpty &&
          !fetchedDeviceIds.contains(deviceId) &&
          !_deviceAutomationActions.containsKey(deviceId)) {
        fetchedDeviceIds.add(deviceId);
        if (kDebugMode && deviceId == '7d857bc51c8eedb8462e031a2ebb5467') {
          debugPrint(
            'ActionsScreen _prefetchDeviceAutomationActions: fetching Z-WAVE LOCK deviceId=$deviceId deviceName="${device.name}"',
          );
        }
        final actions = await _fetchDeviceAutomationActions(deviceId);
        _deviceAutomationActions[deviceId] = actions;
        if (kDebugMode && deviceId == '7d857bc51c8eedb8462e031a2ebb5467') {
          debugPrint(
            'ActionsScreen _prefetchDeviceAutomationActions Z-WAVE LOCK: got ${actions.length} actions: $actions',
          );
        }
        if (mounted) {
          setState(() {});
        }
      }
    }
  }

  /// Load existing actions from automation in edit mode
  Future<void> _loadExistingActions() async {
    if (widget.automateViewModel == null || widget.editAutomationId == null) {
      return;
    }

    try {
      final result = await widget.automateViewModel!.getAutomationFromServer(widget.editAutomationId!);
      if (result == null || result.containsKey('error')) {
        if (kDebugMode) {
          debugPrint('ActionsScreen _loadExistingActions: no result or error keys=${result?.keys.toList()}');
        }
        return;
      }

      if (kDebugMode) {
        debugPrint('ActionsScreen _loadExistingActions: result.keys=${result.keys.toList()}');
      }

      // API returns 'actions' (plural), but also support 'action' for backward compatibility
      final actions = result['actions'] as List<dynamic>? ?? result['action'] as List<dynamic>? ?? [];
      if (kDebugMode) {
        debugPrint('ActionsScreen _loadExistingActions: actions.length=${actions.length}');
      }

      // Get SelectDevicesViewModel to access device entities for matching
      final viewModel = Provider.of<SelectDevicesViewModel>(context, listen: false);

      /// Parse code_slot / usercode from loaded action for set_lock_usercode / clear_lock_usercode.
      Map<String, dynamic>? _parseLockActionParams(Map<String, dynamic> action) {
        final codeSlot = action['code_slot']?.toString();
        if (codeSlot == null || codeSlot.isEmpty) return null;
        final type = action['type']?.toString();
        if (type == 'set_lock_usercode') {
          final usercode = action['usercode']?.toString();
          return {'code_slot': codeSlot, 'usercode': usercode ?? ''};
        }
        if (type == 'clear_lock_usercode') {
          return {'code_slot': codeSlot};
        }
        return null;
      }

      /// Resolve primary entity id for a device (same order as _buildDeviceActionItem).
      String? primaryEntityIdForDevice(String deviceId) {
        final entities = viewModel.getEntitiesForDevice(deviceId);
        if (entities.isEmpty) return null;
        for (var entity in entities) {
          final ei = entity['ei']?.toString() ?? '';
          if (ei.startsWith('light.')) return ei;
        }
        for (var entity in entities) {
          final ei = entity['ei']?.toString() ?? '';
          if (ei.startsWith('media_player.')) return ei;
        }
        for (var entity in entities) {
          final ei = entity['ei']?.toString() ?? '';
          if (ei.startsWith('switch.') || ei.startsWith('fan.')) return ei;
        }
        for (var entity in entities) {
          final ei = entity['ei']?.toString() ?? '';
          if (ei.startsWith('lock.')) return ei;
        }
        final first = entities.first;
        return first['ei']?.toString();
      }
      
      // Build device states map from actions
      for (var i = 0; i < actions.length; i++) {
        final action = actions[i];
        if (kDebugMode && action is Map) {
          final m = action as Map<String, dynamic>;
          debugPrint(
            'ActionsScreen _loadExistingActions: action[$i] keys=${m.keys.toList()} '
            'device_id=${m['device_id']} entity_id=${m['entity_id']} type=${m['type']} domain=${m['domain']}',
          );
        }
        
        if (action is Map<String, dynamic>) {
          // Device-only format (e.g. Z-Wave): device_id, type, domain, no entity_id
          if (action.containsKey('device_id') && action.containsKey('type') && !action.containsKey('entity_id')) {
            final deviceId = action['device_id']?.toString();
            final actionType = action['type']?.toString() ?? 'toggle';
            final domain = action['domain']?.toString() ?? 'light';
            if (deviceId != null && deviceId.isNotEmpty) {
              final keyForSelectedActions = primaryEntityIdForDevice(deviceId);
              if (keyForSelectedActions != null && keyForSelectedActions.isNotEmpty) {
                String state = 'off';
                if (actionType == 'turn_on' || actionType == 'toggle' || actionType == 'unlock' || actionType == 'unlocked') {
                  state = 'on';
                } else if (actionType == 'lock' || actionType == 'locked') {
                  state = 'off';
                }
                _deviceStatesMap[keyForSelectedActions] = DeviceStateItem(
                  id: keyForSelectedActions,
                  name: keyForSelectedActions.split('.').last.replaceAll('_', ' '),
                  location: 'Area',
                  entityId: keyForSelectedActions,
                  deviceId: deviceId,
                  entityRegistryId: null,
                  actionType: actionType,
                  domain: domain == 'zwave_js' ? 'lock' : domain,
                  state: state,
                  sliderValue: 0.0,
                  deviceType: DeviceType.toggle,
                  actionParams: _parseLockActionParams(action),
                );
                _selectedActions[keyForSelectedActions] = actionType;
                if (kDebugMode) {
                  debugPrint(
                    'ActionsScreen _loadExistingActions: parsed device-only action deviceId=$deviceId '
                    'key=$keyForSelectedActions actionType=$actionType',
                  );
                }
              } else if (kDebugMode) {
                debugPrint('ActionsScreen _loadExistingActions: device-only action deviceId=$deviceId has no primaryEntity');
              }
            }
          }
          // New format: type, device_id, entity_id (registry ID), domain
          else if (action.containsKey('type') && action.containsKey('entity_id')) {
            final actionType = action['type']?.toString() ?? 'toggle';
            final entityRegistryId = action['entity_id']?.toString(); // Registry ID (UUID)
            final deviceId = action['device_id']?.toString();
            final domain = action['domain']?.toString() ?? 'light';
            // Key must match UI: _buildDeviceActionItem uses primaryEntityId (full entity id like lock.xxx).
            // API gives entity_id as registry UUID — resolve to full entity id from device entities.
            String fullEntityId = entityRegistryId ?? '';
            String? mediaPlayerEntityId;
            
            if (domain == 'remote' && deviceId != null) {
              // For TV Remote, find the media_player entity for this device
              final deviceEntities = viewModel.getEntitiesForDevice(deviceId);
              final mediaPlayerEntity = deviceEntities.firstWhere(
                (e) => (e['ei']?.toString() ?? '').startsWith('media_player.'),
                orElse: () => <String, dynamic>{},
              );
              
              if (mediaPlayerEntity.isNotEmpty) {
                mediaPlayerEntityId = mediaPlayerEntity['ei']?.toString();
                fullEntityId = mediaPlayerEntityId ?? fullEntityId;
              } else {
                fullEntityId = primaryEntityIdForDevice(deviceId) ?? '$domain.$entityRegistryId';
              }
            } else if (deviceId != null && entityRegistryId != null && !entityRegistryId.contains('.')) {
              // Registry UUID: resolve to full entity id so key matches UI (primaryEntityId)
              final deviceEntities = viewModel.getEntitiesForDevice(deviceId);
              for (var e in deviceEntities) {
                if ((e['id']?.toString() ?? '') == entityRegistryId) {
                  final ei = e['ei']?.toString();
                  if (ei != null && ei.isNotEmpty) {
                    fullEntityId = ei;
                    break;
                  }
                }
              }
              if (fullEntityId == entityRegistryId) {
                // Not found by registry id — use device primary entity so UI shows correct action
                fullEntityId = primaryEntityIdForDevice(deviceId) ?? '$domain.$entityRegistryId';
              }
            } else {
              if (!fullEntityId.contains('.')) {
                fullEntityId = '$domain.$entityRegistryId';
              }
            }
            
            // Determine state from action type
            String state = 'off';
            if (actionType == 'turn_on' || actionType == 'toggle') {
              state = 'on'; // Assume on for toggle/turn_on
            }
            
            // Determine device type
            DeviceType deviceType = DeviceType.toggle;
            double sliderValue = 0.0;
            // Slider devices would have brightness in a separate field if needed
            
            // Use media_player entity ID as key for TV Remote, otherwise use fullEntityId
            final keyForSelectedActions = mediaPlayerEntityId ?? fullEntityId;
            // Check if device state already exists (created when building UI before actions loaded)
            final existingState = _deviceStatesMap[keyForSelectedActions];
            final actionParams = _parseLockActionParams(action);
            if (existingState != null) {
              // Update the existing device state's actionType and params
              existingState.actionType = actionType;
              existingState.state = state;
              existingState.actionParams = actionParams;
            }
            
            // Store with registry ID as key for now (or update existing)
            _deviceStatesMap[keyForSelectedActions] = DeviceStateItem(
              id: keyForSelectedActions,
              name: keyForSelectedActions.split('.').last.replaceAll('_', ' '),
              location: 'Area',
              entityId: keyForSelectedActions,
              deviceId: deviceId,
              entityRegistryId: entityRegistryId, // Store the registry ID
              actionType: actionType, // Store the action type
              domain: domain == 'remote' ? 'media_player' : domain, // Map remote to media_player for UI
              state: state,
              sliderValue: sliderValue,
              deviceType: deviceType,
              actionParams: actionParams,
            );
            
            // Set selected action using the key that matches what we use when building UI
            _selectedActions[keyForSelectedActions] = actionType;
          } 
          // New automation action format: {action: "media_player.turn_on", target: {entity_id: "..."}}
          else if (action.containsKey('action') && action.containsKey('target')) {
            final actionService = action['action']?.toString() ?? '';
            final target = action['target'] as Map<String, dynamic>?;
            
            if (target != null) {
              final targetEntityId = target['entity_id'];
              String? entityId;
              if (targetEntityId is String) {
                entityId = targetEntityId;
              } else if (targetEntityId is List && targetEntityId.isNotEmpty) {
                entityId = targetEntityId.first?.toString();
              }
              
              if (entityId != null && actionService.isNotEmpty) {
                // Extract action type from service (e.g., "media_player.turn_on" -> "turn_on")
                final actionParts = actionService.split('.');
                String? actionType;
                if (actionParts.length > 1) {
                  actionType = actionParts.sublist(1).join('.');
                } else {
                  actionType = actionService;
                }
                
                final domain = entityId.split('.').first;
                
                // Special handling for TV Remote devices (media_player with remote entity)
                String? mediaPlayerEntityId;
                String? deviceId;
                
                if (domain == 'media_player') {
                  // Try to find device_id from SelectDevicesViewModel
                  final viewModel = Provider.of<SelectDevicesViewModel>(context, listen: false);
                  // Find device that has this entity
                  for (var device in widget.selectedDevices) {
                    final entities = viewModel.getEntitiesForDevice(device.id);
                    final hasMediaPlayerEntity = entities.any((e) => 
                      (e['ei']?.toString() ?? '') == entityId
                    );
                    final hasRemoteEntity = entities.any((e) => 
                      (e['ei']?.toString() ?? '').startsWith('remote.')
                    );
                    
                    if (hasMediaPlayerEntity && hasRemoteEntity) {
                      deviceId = device.id;
                      mediaPlayerEntityId = entityId;
                      break;
                    }
                  }
                }
                
                // Use media_player entity ID as key for TV Remote, otherwise use entityId
                final keyForSelectedActions = mediaPlayerEntityId ?? entityId;
                
                // Determine state from action type
                String state = 'off';
                if (actionType.contains('turn_on') || actionType.contains('play')) {
                  state = 'on';
                } else if (actionType.contains('turn_off') || actionType.contains('stop')) {
                  state = 'off';
                }
                
                // Check if device state already exists
                final existingState = _deviceStatesMap[keyForSelectedActions];
                if (existingState != null) {
                  existingState.actionType = actionType;
                  existingState.state = state;
                } else {
                  // Create new device state
                  _deviceStatesMap[keyForSelectedActions] = DeviceStateItem(
                    id: keyForSelectedActions,
                    name: keyForSelectedActions.split('.').last.replaceAll('_', ' '),
                    location: 'Area',
                    entityId: keyForSelectedActions,
                    deviceId: deviceId,
                    domain: domain,
                    actionType: actionType,
                    state: state,
                    sliderValue: 0.0,
                    deviceType: DeviceType.toggle,
                  );
                }
                
                // Set selected action
                _selectedActions[keyForSelectedActions] = actionType;
              }
            }
          }
          // Service-based format (current format used by Home Assistant API)
          else if (action.containsKey('service')) {
            // Support both old format (entity_id directly) and new format (target.entity_id)
            String? entityId;
            if (action.containsKey('entity_id')) {
              // Old format
              entityId = action['entity_id']?.toString();
            } else if (action.containsKey('target')) {
              // New format: target.entity_id (can be single entity_id string or list)
              final target = action['target'] as Map<String, dynamic>?;
              if (target != null) {
                final targetEntityId = target['entity_id'];
                if (targetEntityId is String) {
                  entityId = targetEntityId;
                } else if (targetEntityId is List && targetEntityId.isNotEmpty) {
                  // If it's a list, use the first entity
                  entityId = targetEntityId.first?.toString();
                }
              }
            }
            
            if (entityId != null) {
              final service = action['service']?.toString() ?? '';
              
              // Support both old format (brightness directly) and new format (data.brightness)
              int? brightness;
              if (action.containsKey('brightness')) {
                // Old format
                brightness = action['brightness'] as int?;
              } else if (action.containsKey('data')) {
                // New format: data.brightness
                final data = action['data'] as Map<String, dynamic>?;
                if (data != null) {
                  brightness = data['brightness'] as int?;
                }
              }
              
              // Determine state from service
              String state = 'off';
              if (service.contains('turn_on') || service.contains('media_play')) {
                state = 'on';
              } else if (service.contains('turn_off') || service.contains('media_stop')) {
                state = 'off';
              }
              
              // Determine device type based on service and brightness
              DeviceType deviceType = DeviceType.toggle;
              double sliderValue = 0.0;
              if (brightness != null) {
                deviceType = DeviceType.slider;
                sliderValue = (brightness / 255 * 100).clamp(0.0, 100.0);
              }
              
              // Extract device info from entity (we'll need to match with devices)
              final domain = entityId.split('.').first;
              
              // Extract action type from service (e.g., "light.turn_on" -> "turn_on", "media_player.media_play" -> "media_play")
              String? actionType;
              if (service.isNotEmpty) {
                // Extract action from service (e.g., "light.turn_on" -> "turn_on")
                final actionParts = service.split('.');
                if (actionParts.length > 1) {
                  actionType = actionParts.sublist(1).join('.');
                  _selectedActions[entityId] = actionType;
                }
              }
              
              _deviceStatesMap[entityId] = DeviceStateItem(
                id: entityId,
                name: entityId.split('.').last.replaceAll('_', ' '),
                location: 'Area',
                entityId: entityId,
                domain: domain,
                actionType: actionType, // Store action type
                state: state,
                sliderValue: sliderValue,
                deviceType: deviceType,
              );
            }
          }
        }
      }
      
      if (kDebugMode) {
        debugPrint(
          'ActionsScreen _loadExistingActions: _deviceStatesMap.keys=${_deviceStatesMap.keys.toList()} '
          '_selectedActions=$_selectedActions',
        );
      }

      // Pre-check devices that have actions in the existing automation
      for (final deviceState in _deviceStatesMap.values) {
        final id = deviceState.deviceId;
        if (id != null && id.isNotEmpty) {
          _deviceIncluded[id] = true;
        }
      }
      if (kDebugMode) {
        debugPrint(
          'ActionsScreen _loadExistingActions: after pre-check _deviceStatesMap.keys=${_deviceStatesMap.keys.toList()} '
          '_selectedActions=$_selectedActions _deviceIncluded=${_deviceIncluded.keys.toList()}',
        );
      }

      setState(() {});
    } catch (e) {
      // Error loading existing actions
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    const isDarkMode = false;

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            _buildHeader(context, screenWidth, isDarkMode),

            // Search Bar
            _buildSearchBar(context, screenWidth, isDarkMode),

            SizedBox(height: screenHeight * 0.02),

            // Actions List
            Expanded(
              child: _buildActionsList(
                context,
                screenHeight,
                screenWidth,
                isDarkMode,
              ),
            ),

            // Bottom Navigation
            _buildBottomNavigation(
              context,
              screenWidth,
              screenHeight,
              isDarkMode,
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
              'Action(s)',
              textAlign: TextAlign.center,
              style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
            ),
          ),
          SizedBox(width: screenWidth * 0.06),
        ],
      ),
    );
  }

  Widget _buildSearchBar(
    BuildContext context,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
        vertical: AppSpacing.s16,
      ),
      child: Container(
        height: screenWidth * 0.12,
        decoration: BoxDecoration(
          color: AppTheme.createProfileInputBgColor,
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
        ),
        child: Row(
          children: [
            SizedBox(width: screenWidth * 0.04),
            SvgPicture.asset(
              'assets/images/search_light.svg',
              width: screenWidth * 0.05,
              height: screenWidth * 0.05,
              colorFilter: ColorFilter.mode(
                AppTheme.createProfileIconColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(width: screenWidth * 0.03),
            Expanded(
              child: Text(
                AppConstants.searchPlaceholder,
                style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
              ),
            ),
            SvgPicture.asset(
              'assets/images/search_trail_light.svg',
              width: screenWidth * 0.05,
              height: screenWidth * 0.05,
              colorFilter: ColorFilter.mode(
                AppTheme.createProfileIconColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(width: screenWidth * 0.04),
          ],
        ),
      ),
    );
  }

  Widget _buildActionsList(
    BuildContext context,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Consumer<SelectDevicesViewModel>(
      builder: (context, viewModel, child) {
        if (viewModel.isLoading) {
          return Center(
            child: CircularProgressIndicator(
              color: AppTheme.splashButtonBackgroundColor,
            ),
          );
        }

        if (viewModel.error != null) {
          return Center(
            child: Text(
              viewModel.error!,
              style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
            ),
          );
        }

        // Show loader until all device actions are fetched so action selection never shows empty
        if (!_actionsFetchComplete) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  color: AppTheme.splashButtonBackgroundColor,
                ),
                SizedBox(height: screenHeight * 0.02),
                Text(
                  'Loading actions for devices...',
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.createProfileHintColor,
                  ),
                ),
              ],
            ),
          );
        }

        // Get devices: show only selected devices when user came from trigger screen, else all devices
        final allDevices = viewModel.devices;
        final devices = widget.selectedDevices.isNotEmpty
            ? allDevices
                .where((d) => widget.selectedDevices.any((s) => s.id == d.id))
                .toList()
            : allDevices;
        if (kDebugMode) {
          debugPrint(
            'ActionsScreen _buildActionsList: selectedDevices=${widget.selectedDevices.length}, '
            'allDevices=${allDevices.length}, filtered devices=${devices.length}',
          );
        }
        
        if (devices.isEmpty) {
          return Center(
            child: Text(
              'No devices available',
              style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
            ),
          );
        }

        // One row per device (multi-light devices like 3-Load Relay show as single device with device name and its actions)
        final rows = <Map<String, dynamic>>[];
        for (final device in devices) {
          final entities = viewModel.getEntitiesForDevice(device.id);
          if (entities.isEmpty) continue;
          rows.add({'device': device, 'entity': null, 'entityId': null, 'displayName': null});
        }

        if (rows.isEmpty) {
          return Center(
            child: Text(
              'No devices available',
              style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
            ),
          );
        }

        return Container(
          margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            border: Border.all(
              color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
              width: 1,
            ),
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                final device = row['device'] as DeviceItem;
                final entityOverride = row['entity'] as Map<String, dynamic>?;
                final entityIdOverride = row['entityId'] as String?;
                final displayNameOverride = row['displayName'] as String?;
                return _buildDeviceActionItem(
                  context,
                  device,
                  viewModel,
                  screenHeight,
                  screenWidth,
                  isDarkMode,
                  index < rows.length - 1,
                  entityOverride: entityOverride,
                  entityIdOverride: entityIdOverride,
                  displayNameOverride: displayNameOverride,
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildDeviceActionItem(
    BuildContext context,
    DeviceItem device,
    SelectDevicesViewModel viewModel,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
    bool showDivider, {
    Map<String, dynamic>? entityOverride,
    String? entityIdOverride,
    String? displayNameOverride,
  }) {
    // Get entities for this device
    final entities = viewModel.getEntitiesForDevice(device.id);
    if (entities.isEmpty) {
      return const SizedBox.shrink();
    }

    // When row is for a specific entity (e.g. one of 3 lights), use it; otherwise pick primary
    Map<String, dynamic>? primaryEntity;
    String? primaryEntityId;
    final String displayName;

    if (entityOverride != null && entityIdOverride != null && entityIdOverride.isNotEmpty) {
      primaryEntity = entityOverride;
      primaryEntityId = entityIdOverride;
      displayName = displayNameOverride ?? device.name;
    } else {
      // Get the primary controllable entity (light > media_player > switch > fan > other)
      for (var entity in entities) {
        final entityId = entity['ei']?.toString() ?? '';
        if (entityId.startsWith('light.')) {
          primaryEntity = entity;
          primaryEntityId = entityId;
          break;
        }
      }
      if (primaryEntity == null) {
        for (var entity in entities) {
          final entityId = entity['ei']?.toString() ?? '';
          if (entityId.startsWith('media_player.')) {
            primaryEntity = entity;
            primaryEntityId = entityId;
            break;
          }
        }
      }
      if (primaryEntity == null) {
        for (var entity in entities) {
          final entityId = entity['ei']?.toString() ?? '';
          if (entityId.startsWith('switch.') || entityId.startsWith('fan.')) {
            primaryEntity = entity;
            primaryEntityId = entityId;
            break;
          }
        }
      }
      if (primaryEntity == null && entities.isNotEmpty) {
        primaryEntity = entities.first;
        primaryEntityId = primaryEntity['ei']?.toString();
      }
      displayName = device.name;
    }

    if (primaryEntity == null || primaryEntityId == null) {
      if (kDebugMode) {
        debugPrint(
          'ActionsScreen _buildDeviceActionItem: device=${device.id} "${device.name}" '
          'has no primaryEntity, entities=${entities.length}',
        );
      }
      return const SizedBox.shrink();
    }

    if (kDebugMode) {
      debugPrint(
        'ActionsScreen _buildDeviceActionItem: device=${device.id} "${device.name}" '
        'primaryEntityId=$primaryEntityId _selectedActions[$primaryEntityId]=${_selectedActions[primaryEntityId]} '
        '_selectedActions.keys=${_selectedActions.keys.toList()}',
      );
    }

    // Determine device type and get current state
    final domain = primaryEntityId.split('.').first;
    final isLight = domain == 'light';
    final isMediaPlayer = domain == 'media_player';
    // Check if selected action is brightness-related to show slider
    final selectedAction = _selectedActions[primaryEntityId] ?? '';
    final isBrightnessAction = selectedAction.contains('brightness') || 
                                selectedAction == 'set_value' ||
                                selectedAction == 'set_brightness';
    final hasSlider = isLight && isBrightnessAction; // Show slider only for brightness-related actions
    final hasMediaControls = isMediaPlayer; // Media players have media controls
    final hasToggle = !isLight && !isMediaPlayer; // Switches, fans, etc. are toggles
    
    // Get supported actions/services for this device
    // For ALL device types, fetch capabilities dynamically from device_automation/action/list API
    // Following frontend approach: uses device_automation/action/list API for all domains
    // Frontend does NOT hardcode actions by domain - it uses whatever the API returns
    List<String> supportedActions = [];
    
    // Get device_id from entity data (di = device_id in abbreviated format)
    final deviceId = primaryEntity?['di']?.toString();
    
    // Check if this device has a remote entity (Android TV Remote)
    final hasRemoteEntity = deviceId != null && 
        viewModel.getEntitiesForDevice(device.id).any((e) => 
          (e['ei']?.toString() ?? '').startsWith('remote.')
        );
    
    // Use only actions from device (device_automation/action/list API) - no fallback
    if (deviceId != null && _deviceAutomationActions.containsKey(deviceId)) {
      final fetchedActions = _deviceAutomationActions[deviceId]!;

      if (domain == 'media_player' && hasRemoteEntity) {
        supportedActions = fetchedActions
            .where((action) =>
                action == 'turn_on' || action == 'turn_off' || action == 'toggle')
            .toList();
        if (supportedActions.isEmpty) {
          supportedActions = fetchedActions;
        }
      } else {
        supportedActions = fetchedActions;
      }
    } else {
      // No cached actions yet - fetch for this device; use empty until API returns
      supportedActions = [];

      if (deviceId != null) {
        _fetchDeviceAutomationActions(deviceId).then((fetchedActions) {
          if (mounted) {
            setState(() {
              _deviceAutomationActions[deviceId] = fetchedActions;
            });
          }
        });
      }
    }

    // Get or create device state (key is primaryEntityId for this device)
    DeviceStateItem deviceState;
    if (_deviceStatesMap.containsKey(primaryEntityId)) {
      // Use existing device state (from loaded actions in edit mode)
      deviceState = _deviceStatesMap[primaryEntityId]!;
      // Restore selected action from loaded device state
      // This ensures actions are restored when editing automations
      if (deviceState.actionType != null && deviceState.actionType!.isNotEmpty) {
        _selectedActions[primaryEntityId] = deviceState.actionType!;
      }
      
      // Note: name and location are final fields, so we can't update them
      // They were set when the device state was created from loaded actions
    } else {
      // Create new device state
      // Get device_id from entity data (di = device_id in abbreviated format)
      final deviceId = primaryEntity['di']?.toString();
      // Entity registry ID (UUID) for API - entity map may have 'id' from list_for_display
      final entityRegistryId = primaryEntity['id']?.toString();
      
      // Determine device type - use toggle for media players, we'll handle UI specially
      DeviceType deviceType;
      if (hasSlider) {
        deviceType = DeviceType.slider;
      } else {
        deviceType = DeviceType.toggle; // Use toggle for media players too, handle UI specially
      }
      
      deviceState = DeviceStateItem(
        id: primaryEntityId,
        name: displayName,
        location: device.location,
        entityId: primaryEntityId,
        deviceId: deviceId,
        entityRegistryId: entityRegistryId,
        domain: domain,
        state: 'off',
        sliderValue: 0.0,
        deviceType: deviceType,
      );
      
      _deviceStatesMap[primaryEntityId] = deviceState;
    }
    // Ensure selection key is in sync (deviceState.id must match primaryEntityId)
    assert(deviceState.id == primaryEntityId, 'deviceState.id must match primaryEntityId');

    return Column(
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            vertical: screenHeight * 0.02,
            horizontal: screenWidth * 0.04,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  // Checkbox: include this device's action in the automation
                  SizedBox(
                    width: screenWidth * 0.08,
                    child: Checkbox(
                      value: _deviceIncluded[device.id] ?? false,
                      onChanged: (value) {
                        setState(() {
                          _deviceIncluded[device.id] = value ?? false;
                        });
                      },
                      activeColor: AppTheme.splashButtonBackgroundColor,
                    ),
                  ),
                  SizedBox(width: screenWidth * 0.02),
                  // Person/Device Icon
                  Icon(
                    Icons.person_outline,
                    color: AppTheme.createProfileIconColor,
                    size: screenWidth * 0.06,
                  ),
                  SizedBox(width: screenWidth * 0.04),
                  // Device Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          displayName,
                          style: AppTextStyles.body(
                            color: AppTheme.createProfileTitleColor,
                          ).copyWith(fontWeight: FontWeight.w500),
                        ),
                        SizedBox(height: screenHeight * 0.005),
                        Text(
                          device.location,
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.createProfileHintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // State Control - Show action selection for toggle devices and lights (not media players)
                  if ((hasToggle || isLight) && !hasMediaControls)
                    GestureDetector(
                      onTap: () {
                        // Always look up actions by this row's device id so the correct device's actions are shown
                        final deviceIdForActions = deviceState.deviceId;
                        List<String> latestActions = [];
                        if (deviceIdForActions != null &&
                            deviceIdForActions.isNotEmpty &&
                            _deviceAutomationActions.containsKey(deviceIdForActions)) {
                          latestActions = List.from(_deviceAutomationActions[deviceIdForActions]!);
                        }
                        final seen = <String>{};
                        final uniqueActions = latestActions.where((a) => seen.add(a)).toList();
                        if (uniqueActions.isEmpty) {
                          if (deviceIdForActions != null && deviceIdForActions.isNotEmpty) {
                            _fetchDeviceAutomationActions(deviceIdForActions).then((fetched) {
                              if (mounted) {
                                setState(() {
                                  _deviceAutomationActions[deviceIdForActions] = fetched;
                                });
                              }
                            });
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No actions available for this device')),
                          );
                          return;
                        }
                        _showActionSelectionDialog(
                          context,
                          actionKey: primaryEntityId!,
                          deviceState: deviceState,
                          supportedActions: uniqueActions,
                          domain: domain,
                          screenHeight: screenHeight,
                          screenWidth: screenWidth,
                          isDarkMode: isDarkMode,
                        );
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                          vertical: screenHeight * 0.01,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.createProfileInputBgColor,
                          borderRadius: BorderRadius.circular(screenWidth * 0.02),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Builder(
                              builder: (context) {
                                final deviceIdForLabel = deviceState.deviceId;
                                List<String> latestActions = supportedActions;
                                if (deviceIdForLabel != null &&
                                    _deviceAutomationActions.containsKey(deviceIdForLabel)) {
                                  latestActions = _deviceAutomationActions[deviceIdForLabel]!;
                                }
                                return Text(
                                  _getCurrentActionLabel(primaryEntityId!, deviceState, latestActions, domain),
                                  style: AppTextStyles.bodySmall(
                                    color: AppTheme.createProfileTitleColor,
                                  ).copyWith(fontWeight: FontWeight.w500),
                                );
                              },
                            ),
                            SizedBox(width: screenWidth * 0.02),
                            Icon(
                              Icons.arrow_drop_down,
                              color: AppTheme.createProfileIconColor,
                              size: screenWidth * 0.05,
                            ),
                          ],
                        ),
                      ),
                    ),
                  // Media Player Action Selection - Show for media players
                  if (hasMediaControls)
                    GestureDetector(
                      onTap: () {
                        final deviceIdForActions = deviceState.deviceId;
                        List<String> latestActions = [];
                        if (deviceIdForActions != null &&
                            deviceIdForActions.isNotEmpty &&
                            _deviceAutomationActions.containsKey(deviceIdForActions)) {
                          latestActions = List.from(_deviceAutomationActions[deviceIdForActions]!);
                        }
                        final seen = <String>{};
                        final uniqueActions = latestActions.where((a) => seen.add(a)).toList();
                        if (uniqueActions.isEmpty) {
                          if (deviceIdForActions != null && deviceIdForActions.isNotEmpty) {
                            _fetchDeviceAutomationActions(deviceIdForActions).then((fetched) {
                              if (mounted) {
                                setState(() {
                                  _deviceAutomationActions[deviceIdForActions] = fetched;
                                });
                              }
                            });
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No actions available for this device')),
                          );
                          return;
                        }
                        _showActionSelectionDialog(
                          context,
                          actionKey: primaryEntityId!,
                          deviceState: deviceState,
                          supportedActions: uniqueActions,
                          domain: domain,
                          screenHeight: screenHeight,
                          screenWidth: screenWidth,
                          isDarkMode: isDarkMode,
                        );
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.04,
                          vertical: screenHeight * 0.01,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.createProfileInputBgColor,
                          borderRadius: BorderRadius.circular(screenWidth * 0.02),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Builder(
                              builder: (context) {
                                final deviceIdForLabel = deviceState.deviceId;
                                List<String> latestActions = supportedActions;
                                if (deviceIdForLabel != null &&
                                    _deviceAutomationActions.containsKey(deviceIdForLabel)) {
                                  latestActions = _deviceAutomationActions[deviceIdForLabel]!;
                                }
                                return Text(
                                  _getCurrentActionLabel(primaryEntityId!, deviceState, latestActions, domain),
                                  style: AppTextStyles.bodySmall(
                                    color: AppTheme.createProfileTitleColor,
                                  ).copyWith(fontWeight: FontWeight.w500),
                                );
                              },
                            ),
                            SizedBox(width: screenWidth * 0.02),
                            Icon(
                              Icons.arrow_drop_down,
                              color: AppTheme.createProfileIconColor,
                              size: screenWidth * 0.05,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              // // Media Player Controls - Show for media player devices (but not for TV remote devices)
              // // TV remote devices already show actions in the selection dialog, so hide quick action buttons
              // if (hasMediaControls && !hasRemoteEntity) ...[
              //   SizedBox(height: screenHeight * 0.015),
              //   _buildMediaPlayerControls(
              //     context,
              //     deviceState,
              //     supportedActions,
              //     screenHeight,
              //     screenWidth,
              //     isDarkMode,
              //   ),
              // ],
              // Slider Control - Show for slider devices (lights)
              if (hasSlider) ...[
                SizedBox(height: screenHeight * 0.015),
                Row(
                  children: [
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: AppTheme.splashButtonBackgroundColor,
                          inactiveTrackColor: AppTheme.createProfileHintColor.withValues(
                            alpha: 0.3,
                          ),
                          thumbColor: AppTheme.splashButtonBackgroundColor,
                          thumbShape: RoundSliderThumbShape(
                            enabledThumbRadius: screenWidth * 0.03,
                          ),
                          trackHeight: screenHeight * 0.008,
                        ),
                        child: Slider(
                          value: deviceState.sliderValue / 100.0,
                          min: 0.0,
                          max: 1.0,
                          onChanged: (value) {
                            setState(() {
                              deviceState.sliderValue = value * 100;
                              // Automatically set state to 'on' when slider is moved above 0
                              if (value > 0 && deviceState.state.toLowerCase() == 'off') {
                                deviceState.state = 'on';
                              }
                            });
                          },
                        ),
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.03),
                    Container(
                      width: screenWidth * 0.14, // Fixed width for percentage box (same as SelectStatesScreen)
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.03,
                        vertical: screenHeight * 0.008,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.createProfileInputBgColor,
                        borderRadius: BorderRadius.circular(screenWidth * 0.02),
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
            height: 1,
            margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
          ),
      ],
    );
  }

  /// Build media player controls widget
  Widget _buildMediaPlayerControls(
    BuildContext context,
    DeviceStateItem deviceState,
    List<String> supportedActions,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    // Filter media player actions
    final mediaActions = supportedActions.where((action) =>
        action.startsWith('media_') || action == 'turn_on' || action == 'turn_off').toList();
    
    return Wrap(
      spacing: screenWidth * 0.02,
      runSpacing: screenHeight * 0.01,
      children: mediaActions.map((action) {
        final isSelected = _selectedActions[deviceState.id] == action;
        return GestureDetector(
          onTap: () {
            setState(() {
              _selectedActions[deviceState.id] = action;
              deviceState.actionType = action;
            });
          },
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: screenWidth * 0.03,
              vertical: screenHeight * 0.01,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppTheme.splashButtonBackgroundColor
                  : AppTheme.createProfileInputBgColor,
              borderRadius: BorderRadius.circular(screenWidth * 0.02),
              border: isSelected
                  ? Border.all(
                      color: AppTheme.splashButtonBackgroundColor,
                      width: 2,
                    )
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _getMediaActionIcon(action),
                  color: isSelected
                      ? AppTheme.textWhite
                      : AppTheme.createProfileTitleColor,
                  size: screenWidth * 0.05,
                ),
                SizedBox(width: screenWidth * 0.02),
                Text(
                  action.replaceAll('_', ' ').toUpperCase(),
                  style: AppTextStyles.bodySmall(
                    color: isSelected
                        ? AppTheme.textWhite
                        : AppTheme.createProfileTitleColor,
                  ).copyWith(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  /// Fetch device automation actions from Home Assistant backend API
  /// Returns list of action types (e.g., ['turn_on', 'turn_off', 'toggle'])
  Future<List<String>> _fetchDeviceAutomationActions(String deviceId) async {
    try {
      final loginViewModel = Provider.of<LoginViewModel>(
        context,
        listen: false,
      );
      final tokenData = await loginViewModel.getStoredTokenData();
      
      if (tokenData == null) {
        return [];
      }
      
      final accessToken = tokenData['access_token'] as String;
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);
      
      if (!connected) {
        return [];
      }
      
      // Fetch device automation actions using device_automation/action/list
      // Following frontend approach from src/data/device_automation.ts:
      // hass.callWS({ type: "device_automation/action/list", device_id: deviceId })
      final response = await websocket.sendCommand(
        'device_automation/action/list',
        {
          'device_id': deviceId,
        },
      );

      websocket.disconnect();

      // Z-Wave lock: log full response to fix action format (payload uses domain zwave_js, type ping, etc.)
      const zWaveLockDeviceId = '7d857bc51c8eedb8462e031a2ebb5467';
      if (kDebugMode && deviceId == zWaveLockDeviceId) {
        debugPrint(
          'ActionsScreen _fetchDeviceAutomationActions Z-WAVE LOCK: deviceId=$deviceId '
          'response success=${response?['success']} result length=${(response?['result'] as List?)?.length}',
        );
        final rawResult = response?['result'];
        if (rawResult is List && rawResult.isNotEmpty) {
          for (var i = 0; i < rawResult.length && i < 5; i++) {
            final a = rawResult[i];
            if (a is Map) {
              debugPrint(
                'ActionsScreen _fetchDeviceAutomationActions Z-WAVE LOCK action[$i]: $a',
              );
            }
          }
          if (rawResult.length > 5) {
            debugPrint(
              'ActionsScreen _fetchDeviceAutomationActions Z-WAVE LOCK: ... and ${rawResult.length - 5} more',
            );
          }
        }
      }

      if (response != null && response['success'] == true) {
        final actions = response['result'] as List<dynamic>?;
        if (actions != null && actions.isNotEmpty) {
          // Extract action types from the response
          final actionTypes = <String>[];
          for (final action in actions) {
            if (action is Map<String, dynamic>) {
              final actionType = action['type']?.toString();
              if (actionType != null) {
                actionTypes.add(actionType);
              }
            }
          }
          if (kDebugMode && deviceId == zWaveLockDeviceId) {
            debugPrint(
              'ActionsScreen _fetchDeviceAutomationActions Z-WAVE LOCK extracted types: $actionTypes',
            );
          }
          return actionTypes;
        } else {
          return [];
        }
      } else {
        return [];
      }
    } catch (e) {
      return [];
    }
  }

  /// Get icon for media action
  IconData _getMediaActionIcon(String action) {
    if (action.contains('play') && !action.contains('pause')) {
      return Icons.play_arrow;
    } else if (action.contains('pause') && !action.contains('play')) {
      return Icons.pause;
    } else if (action.contains('play_pause')) {
      // Use play_arrow as play_pause icon doesn't exist
      return Icons.play_arrow;
    } else if (action.contains('stop')) {
      return Icons.stop;
    } else if (action.contains('next')) {
      return Icons.skip_next;
    } else if (action.contains('previous')) {
      return Icons.skip_previous;
    } else if (action.contains('turn_on')) {
      return Icons.power_settings_new;
    } else if (action.contains('turn_off')) {
      return Icons.power_off;
    }
    return Icons.music_note;
  }

  /// Get current action label to display
  /// [actionKey] must be primaryEntityId for this device so selection is keyed per-entity.
  String _getCurrentActionLabel(
    String actionKey,
    DeviceStateItem deviceState,
    List<String> supportedActions,
    String domain,
  ) {
    // Check _selectedActions first, then fallback to deviceState.actionType (for loaded actions)
    final selectedActionFromMap = _selectedActions[actionKey];
    final selectedAction = selectedActionFromMap ?? deviceState.actionType;
    if (selectedAction != null && selectedAction.isNotEmpty) {
      return selectedAction.replaceAll('_', ' ').toUpperCase();
    }
    
    // Default based on state and domain
    if (domain == 'media_player') {
      // For media players, default to play_pause if available, otherwise play
      if (supportedActions.contains('media_play_pause')) {
        return 'MEDIA PLAY PAUSE';
      } else if (supportedActions.contains('media_play')) {
        return 'MEDIA PLAY';
      } else if (supportedActions.contains('media_pause')) {
        return 'MEDIA PAUSE';
      }
      return 'SELECT ACTION';
    }
    
    if (deviceState.state.toLowerCase() == 'on') {
      // For lights, check for brightness-related actions first
      if (domain == 'light') {
        if (supportedActions.contains('set_brightness')) {
          return 'SET BRIGHTNESS';
        } else if (supportedActions.contains('set_value')) {
          return 'SET VALUE';
        } else if (supportedActions.contains('brightness_increase')) {
          return 'BRIGHTNESS INCREASE';
        } else if (supportedActions.contains('brightness_decrease')) {
          return 'BRIGHTNESS DECREASE';
        }
      }
      // If toggle is available, default to toggle
      if (supportedActions.contains('toggle')) {
        return 'TOGGLE';
      }
      return 'TURN ON';
    } else {
      // For lights, check for brightness-related actions
      if (domain == 'light') {
        if (supportedActions.contains('brightness_increase')) {
          return 'BRIGHTNESS INCREASE';
        } else if (supportedActions.contains('brightness_decrease')) {
          return 'BRIGHTNESS DECREASE';
        } else if (supportedActions.contains('set_value')) {
          return 'SET VALUE';
        }
      }
      // If toggle is available, default to toggle
      if (supportedActions.contains('toggle')) {
        return 'TOGGLE';
      }
      return 'TURN OFF';
    }
  }

  /// Shows a dialog to collect code_slot and usercode for set_lock_usercode. Returns params map or null if cancelled.
  Future<Map<String, dynamic>?> _showSetLockUsercodeParamDialog(
    BuildContext context, {
    String? initialCodeSlot,
    String? initialUsercode,
  }) async {
    final codeSlotController = TextEditingController(text: initialCodeSlot ?? '');
    final usercodeController = TextEditingController(text: initialUsercode ?? '');
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundWhite,
        title: Text(
          'Set user code',
          style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Code slot',
                style: AppTextStyles.bodySmall(color: AppTheme.createProfileTitleColor),
              ),
              SizedBox(height: MediaQuery.of(ctx).size.height * 0.01),
              TextField(
                controller: codeSlotController,
                decoration: InputDecoration(
                  hintText: 'e.g. 1 or 1111',
                  hintStyle: AppTextStyles.body(color: AppTheme.createProfileHintColor),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                keyboardType: TextInputType.number,
                autofocus: true,
              ),
              SizedBox(height: MediaQuery.of(ctx).size.height * 0.02),
              Text(
                'User code',
                style: AppTextStyles.bodySmall(color: AppTheme.createProfileTitleColor),
              ),
              SizedBox(height: MediaQuery.of(ctx).size.height * 0.01),
              TextField(
                controller: usercodeController,
                decoration: InputDecoration(
                  hintText: 'e.g. 1111',
                  hintStyle: AppTextStyles.body(color: AppTheme.createProfileHintColor),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                keyboardType: TextInputType.number,
                obscureText: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
            ),
          ),
          TextButton(
            onPressed: () {
              final codeSlot = codeSlotController.text.trim();
              final usercode = usercodeController.text.trim();
              if (codeSlot.isEmpty || usercode.isEmpty) return;
              Navigator.of(ctx).pop(<String, dynamic>{
                'code_slot': codeSlot,
                'usercode': usercode,
              });
            },
            child: Text(
              'OK',
              style: AppTextStyles.body(color: AppTheme.splashButtonBackgroundColor),
            ),
          ),
        ],
      ),
    );
    // Defer dispose until after the dialog route is fully closed to avoid "used after being disposed"
    WidgetsBinding.instance.addPostFrameCallback((_) {
      codeSlotController.dispose();
      usercodeController.dispose();
    });
    return result;
  }

  /// Shows a dialog to collect code_slot for clear_lock_usercode. Returns params map or null if cancelled.
  Future<Map<String, dynamic>?> _showClearLockUsercodeParamDialog(
    BuildContext context, {
    String? initialCodeSlot,
  }) async {
    final codeSlotController = TextEditingController(text: initialCodeSlot ?? '');
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.backgroundWhite,
        title: Text(
          'Clear user code',
          style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Code slot',
                style: AppTextStyles.bodySmall(color: AppTheme.createProfileTitleColor),
              ),
              SizedBox(height: MediaQuery.of(ctx).size.height * 0.01),
              TextField(
                controller: codeSlotController,
                decoration: InputDecoration(
                  hintText: 'e.g. 1 or 1111',
                  hintStyle: AppTextStyles.body(color: AppTheme.createProfileHintColor),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                keyboardType: TextInputType.number,
                autofocus: true,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
            ),
          ),
          TextButton(
            onPressed: () {
              final codeSlot = codeSlotController.text.trim();
              if (codeSlot.isEmpty) return;
              Navigator.of(ctx).pop(<String, dynamic>{'code_slot': codeSlot});
            },
            child: Text(
              'OK',
              style: AppTextStyles.body(color: AppTheme.splashButtonBackgroundColor),
            ),
          ),
        ],
      ),
    );
    // Defer dispose until after the dialog route is fully closed to avoid "used after being disposed"
    WidgetsBinding.instance.addPostFrameCallback((_) {
      codeSlotController.dispose();
    });
    return result;
  }

  /// Show action selection dialog
  /// [actionKey] must be primaryEntityId for this device so selection is stored per-entity.
  void _showActionSelectionDialog(
    BuildContext context, {
    required String actionKey,
    required DeviceStateItem deviceState,
    required List<String> supportedActions,
    required String domain,
    required double screenHeight,
    required double screenWidth,
    required bool isDarkMode,
  }) {
    if (kDebugMode) {
      debugPrint(
        'ActionsScreen _showActionSelectionDialog: actionKey=$actionKey deviceState.id=${deviceState.id} '
        '_selectedActions[$actionKey]=${_selectedActions[actionKey]}',
      );
    }
    // Deduplicate actions while preserving order (e.g. remove repeated "SET CONFIG PARAMETER")
    final seen = <String>{};
    final uniqueActions = supportedActions.where((a) => seen.add(a)).toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: screenHeight * 0.8),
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
                child: uniqueActions.isEmpty
                    ? Padding(
                        padding: EdgeInsets.all(screenWidth * 0.08),
                        child: Text(
                          'No actions available',
                          style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
                        ),
                      )
                    : SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
            ...uniqueActions.map((action) {
              final isSelected = _selectedActions[actionKey] == action;
              return GestureDetector(
              onTap: () async {
                // Actions that need extra params: show dialog first
                if (action == 'set_lock_usercode') {
                  final existing = deviceState.actionParams;
                  final params = await _showSetLockUsercodeParamDialog(
                    context,
                    initialCodeSlot: existing?['code_slot']?.toString(),
                    initialUsercode: existing?['usercode']?.toString(),
                  );
                  if (params == null || !mounted) return;
                  setState(() {
                    _selectedActions[actionKey] = action;
                    deviceState.actionType = action;
                    deviceState.actionParams = params;
                  });
                  if (context.mounted) Navigator.pop(context);
                  return;
                }
                if (action == 'clear_lock_usercode') {
                  final existing = deviceState.actionParams;
                  final params = await _showClearLockUsercodeParamDialog(
                    context,
                    initialCodeSlot: existing?['code_slot']?.toString(),
                  );
                  if (params == null || !mounted) return;
                  setState(() {
                    _selectedActions[actionKey] = action;
                    deviceState.actionType = action;
                    deviceState.actionParams = params;
                  });
                  if (context.mounted) Navigator.pop(context);
                  return;
                }
                setState(() {
                  _selectedActions[actionKey] = action;
                  deviceState.actionType = action; // Store action type in device state
                  deviceState.actionParams = null; // Clear params when switching to another action
                  if (kDebugMode) {
                    debugPrint(
                      'ActionsScreen action selected: actionKey=$actionKey action=$action '
                      '_selectedActions.keys=${_selectedActions.keys.toList()}',
                    );
                  }
                  
                  // Update device state based on action
                  if (action == 'toggle') {
                    // Toggle the current state
                    deviceState.state = deviceState.state.toLowerCase() == 'on' ? 'off' : 'on';
                    if (deviceState.state == 'off' && deviceState.deviceType == DeviceType.slider) {
                      deviceState.sliderValue = 0.0;
                    }
                  } else if (action.contains('turn_on') || 
                             action.contains('set_brightness') || 
                             action.contains('set_value') ||
                             action.contains('brightness_increase') ||
                             action.contains('open')) {
                    deviceState.state = 'on';
                  } else if (action.contains('turn_off') || 
                             action.contains('brightness_decrease') ||
                             action.contains('close') || 
                             action.contains('stop')) {
                    deviceState.state = 'off';
                    if (deviceState.deviceType == DeviceType.slider) {
                      deviceState.sliderValue = 0.0;
                    }
                  }
                });
                if (context.mounted) Navigator.pop(context);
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
                          action.replaceAll('_', ' ').toUpperCase(),
                          style: AppTextStyles.body(
                            color: AppTheme.createProfileTitleColor,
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

  Widget _buildActionItem(
    BuildContext context,
    DeviceStateItem deviceState,
    SelectStatesViewModel viewModel,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
    bool showDivider,
  ) {
    // Show slider for brightness-related actions (set_brightness, set_value, brightness_increase, brightness_decrease)
    final selectedAction = _selectedActions[deviceState.id] ?? '';
    final isBrightnessAction = selectedAction.contains('brightness') || 
                                selectedAction == 'set_value' ||
                                selectedAction == 'set_brightness';
    final hasSlider = deviceState.deviceType == DeviceType.slider && isBrightnessAction;
    final hasToggle = deviceState.deviceType == DeviceType.toggle;

    return Column(
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            vertical: screenHeight * 0.02,
            horizontal: screenWidth * 0.04,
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
                    size: screenWidth * 0.06,
                  ),
                  SizedBox(width: screenWidth * 0.04),
                  // Device Info
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Action ${deviceState.name}',
                          style: AppTextStyles.body(
                            color: AppTheme.createProfileTitleColor,
                          ).copyWith(fontWeight: FontWeight.w500),
                        ),
                        SizedBox(height: screenHeight * 0.005),
                        Text(
                          deviceState.location,
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.createProfileHintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // State Control
                  if (hasToggle)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.04,
                            vertical: screenHeight * 0.01,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.createProfileInputBgColor,
                            borderRadius: BorderRadius.circular(
                              screenWidth * 0.02,
                            ),
                          ),
                          child: Text(
                            deviceState.state.toUpperCase(),
                            style: AppTextStyles.bodySmall(
                              color: AppTheme.createProfileTitleColor,
                            ).copyWith(fontWeight: FontWeight.w500),
                          ),
                        ),
                        SizedBox(width: screenWidth * 0.02),
                        Icon(
                          Icons.arrow_right,
                          color: AppTheme.createProfileIconColor,
                          size: screenWidth * 0.05,
                        ),
                      ],
                    ),
                ],
              ),
              // Slider Control
              if (hasSlider) ...[
                SizedBox(height: screenHeight * 0.015),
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
                            enabledThumbRadius: screenWidth * 0.03,
                          ),
                          trackHeight: screenHeight * 0.008,
                        ),
                        child: Slider(
                          value: deviceState.sliderValue / 100.0,
                          min: 0.0,
                          max: 1.0,
                          onChanged: (value) {
                            viewModel.updateSliderValue(deviceState.id, value);
                          },
                        ),
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.03),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.03,
                        vertical: screenHeight * 0.008,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.createProfileInputBgColor,
                        borderRadius: BorderRadius.circular(screenWidth * 0.02),
                      ),
                      child: Text(
                        '${deviceState.sliderValue.toInt()}%',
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
            height: 1,
            margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
          ),
      ],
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
          // Next Button
          Expanded(
            child: GestureDetector(
              onTap: () {
                // Convert device states map to list; only include devices that are checked (included in automation)
                final deviceStatesList = _deviceStatesMap.values
                    .where((deviceState) =>
                        deviceState.deviceId != null &&
                        (_deviceIncluded[deviceState.deviceId!] ?? false))
                    .map((deviceState) {
                  // Set the action type from selected actions
                  final selectedAction = _selectedActions[deviceState.id];
                  if (selectedAction != null) {
                    deviceState.actionType = selectedAction;
                  }
                  return deviceState;
                }).toList();

                if (kDebugMode) {
                  debugPrint(
                    'ActionsScreen Next: included ${deviceStatesList.length} devices, '
                    'deviceIds=${deviceStatesList.map((s) => s.deviceId).toList()}',
                  );
                }

                // Use AutomateViewModel from widget parameter
                final automateViewModel = widget.automateViewModel;
                
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AutomationDetailsScreen(
                      isEditMode: widget.isEditMode,
                      editAutomationId: widget.editAutomationId,
                      initialName: widget.initialAutomationName,
                      actionDeviceStates: deviceStatesList,
                      automateViewModel: automateViewModel,
                    ),
                  ),
                );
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
                      'Next',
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
}

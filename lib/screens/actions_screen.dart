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
  /// Full action objects from device_automation/action/list (same as frontend device_automation.ts)
  final Map<String, List<Map<String, dynamic>>> _deviceAutomationActions = {};

  /// Identifier keys for device automation (match frontend device_automation.ts deviceAutomationIdentifiers + action-specific)
  static const _deviceAutomationIdentifierKeys = [
    'device_id', 'domain', 'entity_id', 'type', 'subtype', 'event',
    'condition', 'trigger', 'endpoint', 'parameter', 'bitmask',
  ];

  /// Which devices are included in the automation (checkbox checked). Key = device.id, value = true to include. Absent = not included (default unchecked).
  final Map<String, bool> _deviceIncluded = {};

  /// Cache: deviceId -> (entity registry id -> display name) for action labels (e.g. refresh_value: "Battery level")
  final Map<String, Map<String, String>> _entityIdToNameCache = {};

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

      /// Parse action params from loaded action (all keys that are not device automation identifiers).
      /// Matches frontend approach: identifier keys identify the action; the rest are params (value, code_slot, usercode, etc.).
      Map<String, dynamic>? _parseActionParams(Map<String, dynamic> action) {
        final params = <String, dynamic>{};
        for (final entry in action.entries) {
          final key = entry.key;
          if (_deviceAutomationIdentifierKeys.contains(key)) continue;
          if (key == 'metadata' || key == 'enabled') continue;
          if (entry.value != null) params[key] = entry.value;
        }
        return params.isEmpty ? null : params;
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
                  domain: domain,
                  state: state,
                  sliderValue: 0.0,
                  deviceType: DeviceType.toggle,
                  actionParams: _parseActionParams(action),
                  selectedActionData: Map<String, dynamic>.from(action),
                );
                _selectedActions[keyForSelectedActions] = _actionListKey(action);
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
            final actionParams = _parseActionParams(action);
            if (existingState != null) {
              existingState.actionType = actionType;
              existingState.state = state;
              existingState.actionParams = actionParams;
              existingState.selectedActionData = Map<String, dynamic>.from(action);
            }
            
            _deviceStatesMap[keyForSelectedActions] = DeviceStateItem(
              id: keyForSelectedActions,
              name: keyForSelectedActions.split('.').last.replaceAll('_', ' '),
              location: 'Area',
              entityId: keyForSelectedActions,
              deviceId: deviceId,
              entityRegistryId: entityRegistryId,
              actionType: actionType,
              domain: domain == 'remote' ? 'media_player' : domain,
              state: state,
              sliderValue: sliderValue,
              deviceType: deviceType,
              actionParams: actionParams,
              selectedActionData: Map<String, dynamic>.from(action),
            );
            
            _selectedActions[keyForSelectedActions] = _actionListKey(action);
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
    
    // Get supported actions/services for this device (full action objects from device_automation/action/list)
    // Get device_id from entity data (di = device_id in abbreviated format)
    final deviceId = primaryEntity?['di']?.toString();
    
    // Check if this device has a remote entity (Android TV Remote)
    final hasRemoteEntity = deviceId != null && 
        viewModel.getEntitiesForDevice(device.id).any((e) => 
          (e['ei']?.toString() ?? '').startsWith('remote.')
        );
    
    // Use only actions from device (device_automation/action/list API) - full action objects
    List<Map<String, dynamic>> actionList = [];
    if (deviceId != null && _deviceAutomationActions.containsKey(deviceId)) {
      final fetchedActions = _deviceAutomationActions[deviceId]!;
      if (domain == 'media_player' && hasRemoteEntity) {
        actionList = fetchedActions
            .where((a) => ['turn_on', 'turn_off', 'toggle'].contains(a['type']?.toString()))
            .toList();
        if (actionList.isEmpty) actionList = fetchedActions;
      } else {
        actionList = fetchedActions;
      }
    } else {
      if (deviceId != null) {
        _fetchDeviceAutomationActions(deviceId).then((fetched) {
          if (mounted) {
            setState(() => _deviceAutomationActions[deviceId] = fetched);
          }
        });
      }
    }
    // For _getCurrentActionLabel and media filter we use action list (full maps)
    final supportedActions = actionList;

    // Get or create device state (key is primaryEntityId for this device)
    DeviceStateItem deviceState;
    if (_deviceStatesMap.containsKey(primaryEntityId)) {
      // Use existing device state (from loaded actions in edit mode)
      deviceState = _deviceStatesMap[primaryEntityId]!;
      // Restore selected action from loaded device state
      // This ensures actions are restored when editing automations
      if (deviceState.actionType != null && deviceState.actionType!.isNotEmpty) {
        if (deviceState.selectedActionData != null) {
          _selectedActions[primaryEntityId] = _actionListKey(deviceState.selectedActionData!);
        } else {
          _selectedActions[primaryEntityId] = deviceState.actionType!;
        }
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
                    Expanded(
                      child: GestureDetector(
                      onTap: () async {
                        final deviceIdForActions = deviceState.deviceId;
                        List<Map<String, dynamic>> latestActions = [];
                        if (deviceIdForActions != null &&
                            deviceIdForActions.isNotEmpty &&
                            _deviceAutomationActions.containsKey(deviceIdForActions)) {
                          latestActions = List.from(_deviceAutomationActions[deviceIdForActions]!);
                        }
                        final seenKeys = <String>{};
                        final uniqueActions = latestActions.where((a) => seenKeys.add(_actionListKey(a))).toList();
                        if (uniqueActions.isEmpty) {
                          if (deviceIdForActions != null && deviceIdForActions.isNotEmpty) {
                            _fetchDeviceAutomationActions(deviceIdForActions).then((fetched) {
                              if (mounted) {
                                setState(() => _deviceAutomationActions[deviceIdForActions] = fetched);
                              }
                            });
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No actions available for this device')),
                          );
                          return;
                        }
                        final entityIdToName = deviceIdForActions != null
                            ? await _getEntityIdToNameMap(deviceIdForActions)
                            : <String, String>{};
                        if (!mounted) return;
                        _showActionSelectionDialog(
                          context,
                          actionKey: primaryEntityId!,
                          deviceState: deviceState,
                          actions: uniqueActions,
                          viewModel: viewModel,
                          entityIdToName: entityIdToName,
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
                            Expanded(
                              child: Builder(
                                builder: (context) {
                                  final deviceIdForLabel = deviceState.deviceId;
                                  List<Map<String, dynamic>> latestActions = supportedActions;
                                  if (deviceIdForLabel != null &&
                                      _deviceAutomationActions.containsKey(deviceIdForLabel)) {
                                    latestActions = _deviceAutomationActions[deviceIdForLabel]!;
                                  }
                                  return Text(
                                    _getCurrentActionLabel(primaryEntityId!, deviceState, latestActions, domain, viewModel),
                                    style: AppTextStyles.bodySmall(
                                      color: AppTheme.createProfileTitleColor,
                                    ).copyWith(fontWeight: FontWeight.w500),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  );
                                },
                              ),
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
                    ),
                  // Media Player Action Selection - Show for media players
                  if (hasMediaControls)
                    Expanded(
                      child: GestureDetector(
                      onTap: () async {
                        final deviceIdForActions = deviceState.deviceId;
                        List<Map<String, dynamic>> latestActions = [];
                        if (deviceIdForActions != null &&
                            deviceIdForActions.isNotEmpty &&
                            _deviceAutomationActions.containsKey(deviceIdForActions)) {
                          latestActions = List.from(_deviceAutomationActions[deviceIdForActions]!);
                        }
                        final seenKeys = <String>{};
                        final uniqueActions = latestActions.where((a) => seenKeys.add(_actionListKey(a))).toList();
                        if (uniqueActions.isEmpty) {
                          if (deviceIdForActions != null && deviceIdForActions.isNotEmpty) {
                            _fetchDeviceAutomationActions(deviceIdForActions).then((fetched) {
                              if (mounted) {
                                setState(() => _deviceAutomationActions[deviceIdForActions] = fetched);
                              }
                            });
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No actions available for this device')),
                          );
                          return;
                        }
                        final entityIdToName = deviceIdForActions != null
                            ? await _getEntityIdToNameMap(deviceIdForActions)
                            : <String, String>{};
                        if (!mounted) return;
                        _showActionSelectionDialog(
                          context,
                          actionKey: primaryEntityId!,
                          deviceState: deviceState,
                          actions: uniqueActions,
                          viewModel: viewModel,
                          entityIdToName: entityIdToName,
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
                            Expanded(
                              child: Builder(
                                builder: (context) {
                                  final deviceIdForLabel = deviceState.deviceId;
                                  List<Map<String, dynamic>> latestActions = supportedActions;
                                  if (deviceIdForLabel != null &&
                                      _deviceAutomationActions.containsKey(deviceIdForLabel)) {
                                    latestActions = _deviceAutomationActions[deviceIdForLabel]!;
                                  }
                                  return Text(
                                    _getCurrentActionLabel(primaryEntityId!, deviceState, latestActions, domain, viewModel),
                                    style: AppTextStyles.bodySmall(
                                      color: AppTheme.createProfileTitleColor,
                                    ).copyWith(fontWeight: FontWeight.w500),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  );
                                },
                              ),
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
  /// Returns full action objects (e.g. [{ type, subtype, endpoint, parameter, entity_id, ... }]) for Z-Wave and others
  Future<List<Map<String, dynamic>>> _fetchDeviceAutomationActions(String deviceId) async {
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

      if (response != null && response['success'] == true) {
        final raw = response['result'] as List<dynamic>?;
        if (raw != null && raw.isNotEmpty) {
          final actions = <Map<String, dynamic>>[];
          for (final action in raw) {
            if (action is Map<String, dynamic>) {
              actions.add(Map<String, dynamic>.from(action));
            }
          }
          // Sort like frontend device_automation.ts sortDeviceAutomations: secondary last
          actions.sort((a, b) {
            final aSecondary = a['metadata'] is Map && (a['metadata'] as Map)['secondary'] == true;
            final bSecondary = b['metadata'] is Map && (b['metadata'] as Map)['secondary'] == true;
            if (aSecondary && !bSecondary) return 1;
            if (!aSecondary && bSecondary) return -1;
            return 0;
          });
          if (kDebugMode) {
            debugPrint(
              'ActionsScreen _fetchDeviceAutomationActions: deviceId=$deviceId count=${actions.length}',
            );
          }
          return actions;
        }
        return [];
      }
      return [];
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
  /// [actions] = full action objects (for Z-Wave: subtype/type or entity name used for label)
  String _getCurrentActionLabel(
    String actionKey,
    DeviceStateItem deviceState,
    List<Map<String, dynamic>>? actions,
    String domain,
    SelectDevicesViewModel viewModel,
  ) {
    final entityIdToName = deviceState.deviceId != null ? _entityIdToNameCache[deviceState.deviceId] : null;
    // Prefer label from full selected action (with entity name for refresh_value etc.)
    if (deviceState.selectedActionData != null) {
      return _getActionDisplayLabel(
        deviceState.selectedActionData!,
        deviceState.deviceId,
        viewModel,
        entityIdToName: entityIdToName,
      );
    }
    // Match by selection key and show label from actions list (with entity name when applicable)
    final selectedKey = _selectedActions[actionKey];
    if (selectedKey != null && actions != null && actions.isNotEmpty) {
      for (final a in actions) {
        if (_actionListKey(a) == selectedKey) {
          return _getActionDisplayLabel(a, deviceState.deviceId, viewModel, entityIdToName: entityIdToName);
        }
      }
    }
    final selectedAction = selectedKey ?? deviceState.actionType;
    if (selectedAction != null && selectedAction.isNotEmpty && !selectedAction.contains('_')) {
      return selectedAction.replaceAll('_', ' ').toUpperCase();
    }
    // Derive action types from full list for default logic
    final types = actions?.map((a) => a['type']?.toString()).whereType<String>().toList() ?? [];
    bool has(String t) => types.contains(t);
    if (domain == 'media_player') {
      if (has('media_play_pause')) return 'MEDIA PLAY PAUSE';
      if (has('media_play')) return 'MEDIA PLAY';
      if (has('media_pause')) return 'MEDIA PAUSE';
      return 'SELECT ACTION';
    }
    if (deviceState.state.toLowerCase() == 'on') {
      if (domain == 'light') {
        if (has('set_brightness')) return 'SET BRIGHTNESS';
        if (has('set_value')) return 'SET VALUE';
        if (has('brightness_increase')) return 'BRIGHTNESS INCREASE';
        if (has('brightness_decrease')) return 'BRIGHTNESS DECREASE';
      }
      if (has('toggle')) return 'TOGGLE';
      return 'TURN ON';
    } else {
      if (domain == 'light') {
        if (has('brightness_increase')) return 'BRIGHTNESS INCREASE';
        if (has('brightness_decrease')) return 'BRIGHTNESS DECREASE';
        if (has('set_value')) return 'SET VALUE';
      }
      if (has('toggle')) return 'TOGGLE';
      return 'TURN OFF';
    }
  }

  /// Shows a dialog to collect code_slot and usercode for set_lock_usercode. Returns params map or null if cancelled.
  Future<Map<String, dynamic>?> _showSetLockUsercodeParamDialog(
    BuildContext context, {
    String? initialCodeSlot,
    String? initialUsercode,
  }) async {
    return showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _SetLockUsercodeDialog(
        initialCodeSlot: initialCodeSlot,
        initialUsercode: initialUsercode,
      ),
    );
  }

  /// Unique key for an action (identifier keys from frontend device_automation.ts deviceAutomationIdentifiers) so we can match selection
  String _actionListKey(Map<String, dynamic> action) {
    final parts = <String>[];
    for (final key in _deviceAutomationIdentifierKeys) {
      if (action.containsKey(key) && action[key] != null) {
        parts.add('${action[key]}');
      }
    }
    return parts.isEmpty ? (action['type']?.toString() ?? '') : parts.join('_');
  }

  /// Fetch device_automation/action/capabilities for an action; returns { extra_fields: [ { name, type, required, ... } ] }
  Future<Map<String, dynamic>?> _fetchDeviceActionCapabilities(Map<String, dynamic> action) async {
    try {
      final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
      final tokenData = await loginViewModel.getStoredTokenData();
      if (tokenData == null) return null;
      final accessToken = tokenData['access_token'] as String;
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);
      if (!connected) return null;
      final response = await websocket.sendCommand(
        'device_automation/action/capabilities',
        {'action': action},
      );
      websocket.disconnect();
      if (response != null && response['success'] == true) {
        return response['result'] as Map<String, dynamic>?;
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('ActionsScreen _fetchDeviceActionCapabilities: $e');
      return null;
    }
  }

  /// Revert action selection to previous state when user cancels or provides no value
  void _revertActionSelection(
    DeviceStateItem deviceState,
    String actionKey,
    Map<String, dynamic>? previousSelectedActionData,
    String? previousActionType,
    Map<String, dynamic>? previousActionParams,
    String? previousSelectedKey,
  ) {
    deviceState.selectedActionData = previousSelectedActionData;
    deviceState.actionType = previousActionType;
    deviceState.actionParams = previousActionParams;
    if (previousSelectedKey != null) {
      _selectedActions[actionKey] = previousSelectedKey;
    } else {
      _selectedActions.remove(actionKey);
    }
  }

  /// Show dialog for extra_fields from capabilities; returns merged params or null if cancelled
  Future<Map<String, dynamic>?> _showExtraFieldsDialog(
    BuildContext context, {
    required List<dynamic> extraFields,
    required Map<String, dynamic> initialValues,
  }) async {
    return showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _ExtraFieldsDialog(
        extraFields: extraFields,
        initialValues: initialValues,
      ),
    );
  }

  /// Shows a dialog to collect code_slot for clear_lock_usercode. Returns params map or null if cancelled.
  Future<Map<String, dynamic>?> _showClearLockUsercodeParamDialog(
    BuildContext context, {
    String? initialCodeSlot,
  }) async {
    return showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _ClearLockUsercodeDialog(initialCodeSlot: initialCodeSlot),
    );
  }

  /// Fetch entity registry id -> display name for a device (config/entity_registry/list has id; list_for_display does not)
  Future<Map<String, String>> _getEntityIdToNameMap(String deviceId) async {
    if (deviceId.isEmpty) return {};
    if (_entityIdToNameCache.containsKey(deviceId)) {
      return _entityIdToNameCache[deviceId]!;
    }
    try {
      final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
      final tokenData = await loginViewModel.getStoredTokenData();
      if (tokenData == null) return {};
      final accessToken = tokenData['access_token'] as String;
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);
      if (!connected) return {};
      final response = await websocket.sendCommand(
        'config/entity_registry/list',
        {'id': DateTime.now().millisecondsSinceEpoch, 'type': 'config/entity_registry/list'},
      );
      websocket.disconnect();
      if (response == null || response['success'] != true) return {};
      final list = response['result'] as List<dynamic>?;
      if (list == null) return {};
      final map = <String, String>{};
      for (final e in list) {
        if (e is! Map<String, dynamic>) continue;
        if (e['device_id']?.toString() != deviceId) continue;
        final id = e['id']?.toString();
        if (id == null || id.isEmpty) continue;
        final name = e['name']?.toString() ?? e['original_name']?.toString() ?? e['entity_id']?.toString() ?? id;
        map[id] = name;
      }
      _entityIdToNameCache[deviceId] = map;
      return map;
    } catch (e) {
      if (kDebugMode) debugPrint('ActionsScreen _getEntityIdToNameMap: $e');
      return {};
    }
  }

  /// Build display label for an action (e.g. "REFRESH VALUE: Battery level" instead of duplicate "REFRESH VALUE")
  String _getActionDisplayLabel(
    Map<String, dynamic> actionMap,
    String? deviceId,
    SelectDevicesViewModel viewModel, {
    Map<String, String>? entityIdToName,
  }) {
    final typeStr = actionMap['type']?.toString() ?? '';
    final subtypeStr = actionMap['subtype']?.toString();
    final entityIdReg = actionMap['entity_id']?.toString();
    if (entityIdReg != null && entityIdReg.isNotEmpty) {
      String? name;
      if (entityIdToName != null) {
        name = entityIdToName[entityIdReg];
      }
      if (name == null && deviceId != null) {
        final cached = _entityIdToNameCache[deviceId];
        if (cached != null) name = cached[entityIdReg];
      }
      if (name == null && deviceId != null) {
        final allEntities = viewModel.getAllEntitiesForDevice(deviceId);
        for (final e in allEntities) {
          if (e['id']?.toString() == entityIdReg) {
            name = e['en']?.toString() ?? e['name']?.toString();
            break;
          }
        }
      }
      if (name != null && name.isNotEmpty) {
        final typeLabel = typeStr.replaceAll('_', ' ').toUpperCase();
        return '$typeLabel: $name';
      }
    }
    return (subtypeStr ?? typeStr).replaceAll('_', ' ').toUpperCase();
  }

  /// Show action selection dialog
  /// [entityIdToName] = registry id -> display name (from config/entity_registry/list) so refresh_value shows "REFRESH VALUE: Battery level"
  void _showActionSelectionDialog(
    BuildContext context, {
    required String actionKey,
    required DeviceStateItem deviceState,
    required List<Map<String, dynamic>> actions,
    required SelectDevicesViewModel viewModel,
    Map<String, String>? entityIdToName,
    required String domain,
    required double screenHeight,
    required double screenWidth,
    required bool isDarkMode,
  }) {
    if (kDebugMode) {
      debugPrint(
        'ActionsScreen _showActionSelectionDialog: actionKey=$actionKey actions.length=${actions.length}',
      );
    }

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
                child: actions.isEmpty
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
            ...actions.map((actionMap) {
              final actionType = actionMap['type']?.toString() ?? '';
              final label = _getActionDisplayLabel(
                actionMap,
                deviceState.deviceId,
                viewModel,
                entityIdToName: entityIdToName,
              );
              final isSelected = _selectedActions[actionKey] == _actionListKey(actionMap);
              return GestureDetector(
              onTap: () async {
                // Save previous state so we can revert if user cancels or provides no value
                final previousSelectedActionData = deviceState.selectedActionData != null
                    ? Map<String, dynamic>.from(deviceState.selectedActionData!)
                    : null;
                final previousActionType = deviceState.actionType;
                final previousActionParams = deviceState.actionParams != null
                    ? Map<String, dynamic>.from(deviceState.actionParams!)
                    : null;
                final previousSelectedKey = _selectedActions[actionKey];

                // Store full action and selection key (may be reverted below)
                deviceState.selectedActionData = Map<String, dynamic>.from(actionMap);
                deviceState.actionType = actionType;
                _selectedActions[actionKey] = _actionListKey(actionMap);

                // Generic approach (frontend device_automation.ts): fetch capabilities; if extra_fields present, show dynamic form
                final caps = await _fetchDeviceActionCapabilities(actionMap);
                final extraFields = caps?['extra_fields'] as List<dynamic>?;
                if (extraFields != null && extraFields.isNotEmpty) {
                  // When same action is already selected, show values from existing automation; otherwise use action + any existing params
                  final initial = <String, dynamic>{};
                  for (final f in extraFields) {
                    if (f is Map && f['name'] != null) {
                      final name = f['name'] as String;
                      initial[name] = isSelected
                          ? (deviceState.actionParams?[name] ?? actionMap[name])
                          : (actionMap[name] ?? deviceState.actionParams?[name]);
                    }
                  }
                  final params = await _showExtraFieldsDialog(context, extraFields: extraFields, initialValues: initial);
                  if (params == null || !mounted) {
                    _revertActionSelection(deviceState, actionKey, previousSelectedActionData, previousActionType, previousActionParams, previousSelectedKey);
                    setState(() {});
                    return;
                  }
                  // Revert if user confirmed but provided no value (e.g. no selection for required field)
                  if (params.isEmpty) {
                    _revertActionSelection(deviceState, actionKey, previousSelectedActionData, previousActionType, previousActionParams, previousSelectedKey);
                    setState(() {});
                    return;
                  }
                  deviceState.actionParams = params;
                } else {
                  deviceState.actionParams = null;
                }

                // Update state (toggle/on/off) from action type
                if (actionType == 'toggle') {
                  deviceState.state = deviceState.state.toLowerCase() == 'on' ? 'off' : 'on';
                  if (deviceState.state == 'off' && deviceState.deviceType == DeviceType.slider) {
                    deviceState.sliderValue = 0.0;
                  }
                } else if (actionType.contains('turn_on') || actionType.contains('set_brightness') || actionType.contains('set_value') ||
                             actionType.contains('brightness_increase') || actionType.contains('open')) {
                  deviceState.state = 'on';
                } else if (actionType.contains('turn_off') || actionType.contains('brightness_decrease') || actionType.contains('close') || actionType.contains('stop')) {
                  deviceState.state = 'off';
                  if (deviceState.deviceType == DeviceType.slider) deviceState.sliderValue = 0.0;
                }

                if (context.mounted) Navigator.pop(context);
                setState(() {});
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
                          label,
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

/// Dialog to collect code_slot and usercode for set_lock_usercode. Owns its controllers to avoid use-after-dispose.
class _SetLockUsercodeDialog extends StatefulWidget {
  final String? initialCodeSlot;
  final String? initialUsercode;

  const _SetLockUsercodeDialog({this.initialCodeSlot, this.initialUsercode});

  @override
  State<_SetLockUsercodeDialog> createState() => _SetLockUsercodeDialogState();
}

class _SetLockUsercodeDialogState extends State<_SetLockUsercodeDialog> {
  late final TextEditingController _codeSlotController;
  late final TextEditingController _usercodeController;

  @override
  void initState() {
    super.initState();
    _codeSlotController = TextEditingController(text: widget.initialCodeSlot ?? '');
    _usercodeController = TextEditingController(text: widget.initialUsercode ?? '');
  }

  @override
  void dispose() {
    _codeSlotController.dispose();
    _usercodeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titleColor = AppTheme.detailsPopupTextColor;
    final textColor = AppTheme.detailsPopupTextColor;
    final hintColor = AppTheme.createProfileHintColor;
    final inputBg = AppTheme.createProfileInputBgColor;
    final borderColor = AppTheme.detailsPopupInputBorder;
    final primaryBtn = AppTheme.splashButtonBackgroundColor;
    final spacing = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16);
    final inputDecoration = (String label) => InputDecoration(
      labelText: label,
      labelStyle: AppTextStyles.body(color: hintColor),
      fillColor: inputBg,
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
        borderSide: BorderSide(color: borderColor),
      ),
      contentPadding: EdgeInsets.symmetric(
        horizontal: spacing,
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
      ),
    );
    return Dialog(
      backgroundColor: AppTheme.detailsPopupBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Set user code', style: AppTextStyles.h4(color: titleColor)),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
            TextField(
              controller: _codeSlotController,
              decoration: inputDecoration('Code slot'),
              style: AppTextStyles.body(color: textColor),
              keyboardType: TextInputType.number,
            ),
            SizedBox(height: spacing),
            TextField(
              controller: _usercodeController,
              decoration: inputDecoration('User code'),
              style: AppTextStyles.body(color: textColor),
              obscureText: true,
            ),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16)),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(null),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: hintColor.withValues(alpha: 0.5)),
                      padding: EdgeInsets.symmetric(vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      ),
                    ),
                    child: Text('Cancel', style: AppTextStyles.body(color: textColor).copyWith(fontWeight: FontWeight.w600)),
                  ),
                ),
                SizedBox(width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop(<String, dynamic>{
                        'code_slot': _codeSlotController.text.trim(),
                        'usercode': _usercodeController.text,
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryBtn,
                      padding: EdgeInsets.symmetric(vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      ),
                      elevation: 0,
                    ),
                    child: Text('OK', style: AppTextStyles.body(color: AppTheme.textWhite).copyWith(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog to collect code_slot for clear_lock_usercode. Owns its controller to avoid use-after-dispose.
class _ClearLockUsercodeDialog extends StatefulWidget {
  final String? initialCodeSlot;

  const _ClearLockUsercodeDialog({this.initialCodeSlot});

  @override
  State<_ClearLockUsercodeDialog> createState() => _ClearLockUsercodeDialogState();
}

class _ClearLockUsercodeDialogState extends State<_ClearLockUsercodeDialog> {
  late final TextEditingController _codeSlotController;

  @override
  void initState() {
    super.initState();
    _codeSlotController = TextEditingController(text: widget.initialCodeSlot ?? '');
  }

  @override
  void dispose() {
    _codeSlotController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titleColor = AppTheme.detailsPopupTextColor;
    final textColor = AppTheme.detailsPopupTextColor;
    final hintColor = AppTheme.createProfileHintColor;
    final inputBg = AppTheme.createProfileInputBgColor;
    final borderColor = AppTheme.detailsPopupInputBorder;
    final primaryBtn = AppTheme.splashButtonBackgroundColor;
    final spacing = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16);
    final inputDecoration = InputDecoration(
      labelText: 'Code slot',
      labelStyle: AppTextStyles.body(color: hintColor),
      fillColor: inputBg,
      filled: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
        borderSide: BorderSide(color: borderColor),
      ),
      contentPadding: EdgeInsets.symmetric(
        horizontal: spacing,
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
      ),
    );
    return Dialog(
      backgroundColor: AppTheme.detailsPopupBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Clear user code', style: AppTextStyles.h4(color: titleColor)),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
            TextField(
              controller: _codeSlotController,
              decoration: inputDecoration,
              style: AppTextStyles.body(color: textColor),
              keyboardType: TextInputType.number,
            ),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16)),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(null),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: hintColor.withValues(alpha: 0.5)),
                      padding: EdgeInsets.symmetric(vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      ),
                    ),
                    child: Text('Cancel', style: AppTextStyles.body(color: textColor).copyWith(fontWeight: FontWeight.w600)),
                  ),
                ),
                SizedBox(width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop(<String, dynamic>{
                        'code_slot': _codeSlotController.text.trim(),
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryBtn,
                      padding: EdgeInsets.symmetric(vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      ),
                      elevation: 0,
                    ),
                    child: Text('OK', style: AppTextStyles.body(color: AppTheme.textWhite).copyWith(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Dynamic form dialog for device_automation extra_fields (from capabilities). Owns controllers.
class _ExtraFieldsDialog extends StatefulWidget {
  final List<dynamic> extraFields;
  final Map<String, dynamic> initialValues;

  const _ExtraFieldsDialog({required this.extraFields, required this.initialValues});

  @override
  State<_ExtraFieldsDialog> createState() => _ExtraFieldsDialogState();
}

class _ExtraFieldsDialogState extends State<_ExtraFieldsDialog> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, bool> _switchValues = {};
  /// For select/enum fields: field name -> selected value (payload value, not label).
  final Map<String, String?> _selectValues = {};
  /// For range (min/max) fields: field name -> current value (double for Slider; output int when type is integer).
  final Map<String, double> _rangeValues = {};

  /// Friendly display label when API only gives numeric value (payload stays numeric).
  static String _friendlyLabelForValue(String value) {
    final n = int.tryParse(value);
    if (n == null) return value;
    switch (n) {
      case 0: return 'Disable';
      case 1: return 'Enable';
      default: return 'Option $n';
    }
  }

  /// Returns true if [label] is numeric or same as [value] (so we should use friendly label).
  static bool _isNumericOrSameLabel(String? label, String value) {
    if (label == null || label.isEmpty) return true;
    if (label == value) return true;
    return int.tryParse(label) != null;
  }

  /// Normalize payload value for select: ensure numeric (0/1) for boolean-like keys (enable/disable, on/off).
  /// Returns the string to use as option key so payload gets 0/1.
  static String _normalizeSelectValueToNumeric(String key, int index) {
    if (key.isEmpty) return index.toString();
    if (int.tryParse(key) != null) return key;
    final lower = key.toLowerCase();
    if (lower == 'enable' || lower == 'on' || lower == 'true' || lower == 'yes') return '1';
    if (lower == 'disable' || lower == 'off' || lower == 'false' || lower == 'no') return '0';
    return index.toString();
  }

  /// Coerce select result to numeric for payload: "enable"/"disable" etc. -> 1/0, "0"/"1" -> int.
  static dynamic _coerceSelectResultToNumeric(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value is int ? value : value.toInt();
    final s = value.toString().trim();
    if (s.isEmpty) return null;
    final n = int.tryParse(s);
    if (n != null) return n;
    final lower = s.toLowerCase();
    if (lower == 'enable' || lower == 'on' || lower == 'true' || lower == 'yes') return 1;
    if (lower == 'disable' || lower == 'off' || lower == 'false' || lower == 'no') return 0;
    return value;
  }

  /// Returns options for a select field: list of (value, displayLabel). Value is always numeric (0/1) for boolean-like options so payload is numeric.
  static List<MapEntry<String, String>> _getSelectOptions(dynamic field) {
    if (field is! Map) return [];
    final options = field['options'] ?? field['values'] ?? field['value_options'];
    if (options == null) return [];
    final list = <MapEntry<String, String>>[];
    if (options is Map) {
      var i = 0;
      for (final e in options.entries) {
        final value = e.key?.toString();
        final rawLabel = e.value?.toString() ?? value ?? '';
        if (value != null && value.isNotEmpty) {
          final numericKey = _normalizeSelectValueToNumeric(value, i);
          final label = _isNumericOrSameLabel(rawLabel, value) ? _friendlyLabelForValue(numericKey) : rawLabel;
          list.add(MapEntry(numericKey, label));
          i++;
        }
      }
      return list;
    }
    if (options is List) {
      for (var i = 0; i < options.length; i++) {
        final o = options[i];
        if (o is Map) {
          final v = o['value']?.toString() ?? o['id']?.toString() ?? i.toString();
          final rawL = o['label']?.toString() ?? o['name']?.toString() ?? v ?? '';
          final numericKey = _normalizeSelectValueToNumeric(v, i);
          final label = _isNumericOrSameLabel(rawL, v) ? _friendlyLabelForValue(numericKey) : rawL;
          list.add(MapEntry(numericKey, label));
        } else if (o is List && o.length >= 2) {
          final v = o[1].toString();
          final rawL = o[0].toString();
          final numericKey = _normalizeSelectValueToNumeric(v, i);
          final label = _isNumericOrSameLabel(rawL, v) ? _friendlyLabelForValue(numericKey) : rawL;
          list.add(MapEntry(numericKey, label));
        } else if (o is String) {
          final numericKey = _normalizeSelectValueToNumeric(o, i);
          final label = int.tryParse(o) != null ? _friendlyLabelForValue(o) : o;
          list.add(MapEntry(numericKey, label));
        } else if (o is int || o is num) {
          final v = o.toString();
          list.add(MapEntry(v, _friendlyLabelForValue(v)));
        }
      }
      return list;
    }
    return [];
  }

  static bool _isSelectField(dynamic field) {
    if (field is! Map) return false;
    final type = (field['type'] as String?)?.toLowerCase();
    if (type == 'select') return true;
    final options = field['options'] ?? field['values'] ?? field['value_options'];
    if (options is List) return options.isNotEmpty;
    if (options is Map) return options.isNotEmpty;
    return false;
  }

  /// Range field: number/integer with min/max (slider). Also treat numeric "value" field as range with default 0-255 when API omits min/max (e.g. Motor resistance).
  static bool _isRangeField(dynamic field) {
    if (field is! Map) return false;
    final type = (field['type'] as String?)?.toLowerCase();
    if (type != 'number' && type != 'integer') return false;
    final name = field['name'] as String?;
    final minN = _rangeMin(field);
    final maxN = _rangeMax(field);
    if (minN != null && maxN != null && maxN > minN) return true;
    // No min/max in schema: use slider for "value" (e.g. config parameter value, Motor resistance)
    if (name == 'value') return true;
    return false;
  }

  static double? _rangeMin(dynamic field) {
    if (field is! Map) return null;
    final min = field['min'] ?? field['minimum'];
    if (min == null) return null;
    return (min is num) ? min.toDouble() : double.tryParse(min.toString());
  }

  static double? _rangeMax(dynamic field) {
    if (field is! Map) return null;
    final max = field['max'] ?? field['maximum'];
    if (max == null) return null;
    return (max is num) ? max.toDouble() : double.tryParse(max.toString());
  }

  static double? _rangeStep(dynamic field) {
    if (field is! Map) return null;
    final step = field['step'];
    if (step == null) return null;
    return (step is num) ? step.toDouble() : double.tryParse(step.toString());
  }

  /// Default max when schema has no min/max (e.g. "value" for Motor resistance / config parameter).
  static double _rangeDefaultMax(dynamic field) {
    final type = (field['type'] as String?)?.toLowerCase();
    return type == 'number' ? 100.0 : 255.0;
  }

  @override
  void initState() {
    super.initState();
    for (final f in widget.extraFields) {
      if (f is Map) {
        final name = f['name'] as String?;
        if (name == null) continue;
        final type = (f['type'] as String?)?.toLowerCase();
        final initial = widget.initialValues[name];
        if (type == 'boolean') {
          _switchValues[name] = initial == true || initial == 'true' || (initial is String && initial.toLowerCase() == 'true');
        } else if (_isSelectField(f)) {
          final options = _getSelectOptions(f);
          if (options.isNotEmpty) {
            final initialStr = initial?.toString();
            // Normalize so "enable"/"disable" or 0/1 from payload matches option key ("0"/"1")
            final normalizedStr = initialStr != null ? _coerceSelectResultToNumeric(initialStr)?.toString() : null;
            final matchStr = (normalizedStr != null ? normalizedStr : initialStr);
            if (matchStr != null && options.any((e) => e.key == matchStr)) {
              _selectValues[name] = matchStr;
            } else if (initialStr != null && options.any((e) => e.key == initialStr)) {
              _selectValues[name] = initialStr;
            } else {
              _selectValues[name] = null; // no selection yet
            }
          } else {
            // Select type but no options (e.g. API format mismatch): fall back to text input
            _controllers[name] = TextEditingController(text: initial?.toString() ?? '');
          }
        } else if (_isRangeField(f)) {
          final minV = _rangeMin(f) ?? 0.0;
          final maxV = _rangeMax(f) ?? _rangeDefaultMax(f);
          final initialNum = initial is num ? initial.toDouble() : double.tryParse(initial?.toString() ?? '');
          _rangeValues[name] = initialNum != null && initialNum >= minV && initialNum <= maxV
              ? initialNum
              : minV;
        } else {
          _controllers[name] = TextEditingController(text: initial?.toString() ?? '');
        }
      }
    }
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, dynamic> _collectValues() {
    final result = <String, dynamic>{};
    for (final f in widget.extraFields) {
      if (f is! Map) continue;
      final name = f['name'] as String?;
      if (name == null) continue;
      final type = (f['type'] as String?)?.toLowerCase();
      if (type == 'boolean') {
        result[name] = _switchValues[name] ?? false;
      } else if (_isSelectField(f)) {
        final options = _getSelectOptions(f);
        if (options.isNotEmpty) {
          final selected = _selectValues[name];
          if (selected != null) {
            // Ensure payload value is numeric (0/1 for enable/disable; int for other numeric options)
            result[name] = _coerceSelectResultToNumeric(selected);
          }
        } else {
          final text = _controllers[name]?.text?.trim() ?? '';
          result[name] = text.isEmpty ? null : text;
        }
      } else if (_isRangeField(f)) {
        final v = _rangeValues[name];
        if (v != null) {
          result[name] = type == 'integer' ? v.round() : v;
        }
      } else {
        final text = _controllers[name]?.text?.trim() ?? '';
        if (type == 'integer' || type == 'number') {
          result[name] = int.tryParse(text);
        } else {
          result[name] = text;
        }
      }
    }
    return result;
  }

  /// Build display label (title-case) with optional required asterisk for form fields.
  String _fieldDisplayLabel(dynamic f, String name) {
    final label = (f['name'] as String?)?.replaceAll('_', ' ') ?? name;
    final base = name == 'refresh_all_values'
        ? 'Refresh all'
        : label.split(' ').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1).toLowerCase()).join(' ');
    final required = f is Map && (f['required'] == true || f['required'] == 'true');
    return required ? '$base*' : base;
  }

  @override
  Widget build(BuildContext context) {
    final titleColor = AppTheme.detailsPopupTextColor;
    final textColor = AppTheme.detailsPopupTextColor;
    final hintColor = AppTheme.createProfileHintColor;
    final inputBg = AppTheme.createProfileInputBgColor;
    final borderColor = AppTheme.detailsPopupInputBorder;
    final primaryBtn = AppTheme.splashButtonBackgroundColor;
    final spacing = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16);
    final children = <Widget>[];
    for (final f in widget.extraFields) {
      if (f is! Map) continue;
      final name = f['name'] as String?;
      if (name == null) continue;
      final type = (f['type'] as String?)?.toLowerCase();
      final displayLabel = _fieldDisplayLabel(f, name);
      final inputDecoration = InputDecoration(
        labelText: displayLabel,
        labelStyle: AppTextStyles.body(color: hintColor),
        fillColor: inputBg,
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
          borderSide: BorderSide(color: borderColor),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: spacing,
          vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
      );
      if (type == 'boolean') {
        children.add(Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(displayLabel, style: AppTextStyles.body(color: textColor)),
            Switch(
              value: _switchValues[name] ?? false,
              onChanged: (v) => setState(() => _switchValues[name] = v),
              activeColor: primaryBtn,
            ),
          ],
        ));
        children.add(SizedBox(height: spacing));
      } else if (_isSelectField(f)) {
        final options = _getSelectOptions(f);
        if (options.isNotEmpty) {
          children.add(Text(displayLabel, style: AppTextStyles.h6(color: textColor)));
          children.add(SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)));
          for (final opt in options) {
            children.add(RadioListTile<String>(
              title: Text(opt.value, style: AppTextStyles.body(color: textColor)),
              value: opt.key,
              groupValue: _selectValues[name],
              onChanged: (v) => setState(() => _selectValues[name] = v),
              activeColor: primaryBtn,
            ));
          }
        } else {
          children.add(TextField(
            controller: _controllers[name],
            decoration: inputDecoration,
            style: AppTextStyles.body(color: textColor),
          ));
        }
        children.add(SizedBox(height: spacing));
      } else if (_isRangeField(f)) {
        final minV = _rangeMin(f) ?? 0.0;
        final maxV = _rangeMax(f) ?? _rangeDefaultMax(f);
        final step = _rangeStep(f);
        final value = (_rangeValues[name] ?? minV).clamp(minV, maxV);
        final isInt = (f['type'] as String?)?.toLowerCase() == 'integer';
        final divisions = step != null && step > 0
            ? ((maxV - minV) / step).round().clamp(1, 500)
            : (maxV - minV).abs() > 0 ? (maxV - minV).round().clamp(1, 500) : 1;
        children.add(Text(displayLabel, style: AppTextStyles.h6(color: textColor)));
        children.add(SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)));
        children.add(Row(
          children: [
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: primaryBtn,
                  inactiveTrackColor: hintColor.withValues(alpha: 0.5),
                  thumbColor: primaryBtn,
                ),
                child: Slider(
                  value: value,
                  min: minV,
                  max: maxV,
                  divisions: divisions,
                  onChanged: (v) => setState(() => _rangeValues[name] = v),
                ),
              ),
            ),
            SizedBox(width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
            Text(
              isInt ? value.round().toString() : value.toStringAsFixed(step != null && step < 1 ? 1 : 0),
              style: AppTextStyles.body(color: textColor).copyWith(fontWeight: FontWeight.w500),
            ),
          ],
        ));
        children.add(SizedBox(height: spacing));
      } else {
        children.add(TextField(
          controller: _controllers[name],
          decoration: inputDecoration,
          style: AppTextStyles.body(color: textColor),
          keyboardType: type == 'integer' || type == 'number' ? TextInputType.number : null,
        ));
        children.add(SizedBox(height: spacing));
      }
    }
    return Dialog(
      backgroundColor: AppTheme.detailsPopupBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
      ),
      child: Padding(
        padding: EdgeInsets.all(spacing),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Action parameters',
              style: AppTextStyles.h4(color: titleColor),
            ),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.55,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
            ),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16)),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(null),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: hintColor.withValues(alpha: 0.5)),
                      padding: EdgeInsets.symmetric(vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: AppTextStyles.body(color: textColor).copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                SizedBox(width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(_collectValues()),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryBtn,
                      padding: EdgeInsets.symmetric(vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'OK',
                      style: AppTextStyles.body(color: AppTheme.textWhite).copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

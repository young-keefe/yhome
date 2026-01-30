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
  
  // Store fetched device automation actions per device (full action objects with entity_id, type, domain, device_id)
  final Map<String, List<Map<String, dynamic>>> _deviceAutomationActions = {};

  /// Map full entity_id (e.g. light.xxx_light_1) -> entity registry UUID (from device_automation/action/list API).
  /// Home Assistant returns entity_id as registry UUID in actions; we match using this map.
  final Map<String, String> _entityIdToRegistryId = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.updateStatusBarStyle();

      final viewModel = Provider.of<SelectDevicesViewModel>(context, listen: false);
      // Keep websocket connected so _fetchEntityRegistryMap and _prefetchDeviceAutomationActions can reuse it
      viewModel.fetchEntities(disconnectAfter: false).then((_) async {
        if (!mounted) return;
        await _fetchEntityRegistryMap();
        if (!mounted) return;
        if (widget.isEditMode && widget.editAutomationId != null) {
          _loadExistingActions();
        }
        // Pre-fetch device automation actions for every device we show (so Light 1, etc. have actions when tapped)
        await _prefetchDeviceAutomationActions(HomeAssistantWebSocket());
        if (!mounted) return;
        HomeAssistantWebSocket().disconnect();
      });
    });
  }

  /// Fetch config/entity_registry/list to build entity_id (full) -> id (registry UUID) map
  /// so we can match device_automation actions (API returns entity_id as registry UUID).
  /// Uses existing websocket connection when available (e.g. after fetchEntities(disconnectAfter: false)).
  Future<void> _fetchEntityRegistryMap() async {
    try {
      final websocket = HomeAssistantWebSocket();
      bool shouldDisconnect = false;
      if (!websocket.isConnected) {
        final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
        final tokenData = await loginViewModel.getStoredTokenData();
        if (tokenData == null) {
          if (kDebugMode) debugPrint('ActionsScreen _fetchEntityRegistryMap: no token');
          return;
        }
        final connected = await websocket.connect(tokenData['access_token'] as String);
        if (!connected) {
          if (kDebugMode) debugPrint('ActionsScreen _fetchEntityRegistryMap: websocket not connected');
          return;
        }
        shouldDisconnect = true;
      }

      final response = await websocket.sendCommand('config/entity_registry/list', {});

      if (kDebugMode) {
        debugPrint(
          'ActionsScreen _fetchEntityRegistryMap: response=${response != null}, '
          'success=${response?['success']}, resultType=${response?['result']?.runtimeType}',
        );
      }

      if (response != null && response['success'] == true) {
        final rawResult = response['result'];
        List<dynamic>? list;
        if (rawResult is List<dynamic>) {
          list = rawResult;
        } else if (rawResult is Map<String, dynamic> && rawResult.containsKey('entities')) {
          list = rawResult['entities'] as List<dynamic>?;
        }

        if (list != null && list.isNotEmpty) {
          _entityIdToRegistryId.clear();
          for (final e in list) {
            if (e is! Map<String, dynamic>) continue;
            // API may use entity_id/id (full) or ei (abbrev for entity_id); id is registry UUID
            final entityId = e['entity_id']?.toString() ?? e['ei']?.toString();
            final id = e['id']?.toString();
            if (entityId != null && id != null && entityId.isNotEmpty && id.isNotEmpty) {
              _entityIdToRegistryId[entityId] = id;
            }
          }
        } else if (kDebugMode) {
          debugPrint(
            'ActionsScreen _fetchEntityRegistryMap: empty list, rawResult keys=${rawResult is Map ? (rawResult as Map).keys.toList() : "not map"}',
          );
        }
      }

      if (_entityIdToRegistryId.isEmpty && mounted) {
        await _fetchEntityRegistryMapViaGetEntries(websocket);
      }

      if (shouldDisconnect) {
        websocket.disconnect();
      }

      if (kDebugMode) {
        final sample = _entityIdToRegistryId.entries.take(2).map((e) => '${e.key}=>${e.value}').join(', ');
        debugPrint(
          'ActionsScreen _fetchEntityRegistryMap: loaded ${_entityIdToRegistryId.length} mappings sample=$sample',
        );
      }
      if (mounted) setState(() {});
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('ActionsScreen _fetchEntityRegistryMap: error=$e\n$st');
      }
    }
  }

  /// Fallback: build map via config/entity_registry/get_entries for entity ids we need.
  /// Caller must have websocket connected; we do not disconnect.
  Future<void> _fetchEntityRegistryMapViaGetEntries(HomeAssistantWebSocket websocket) async {
    try {
      final viewModel = Provider.of<SelectDevicesViewModel>(context, listen: false);
      final devices = widget.selectedDevices.isNotEmpty
          ? viewModel.devices.where((d) => widget.selectedDevices.any((s) => s.id == d.id)).toList()
          : viewModel.devices;
      final Set<String> entityIds = {};
      for (final device in devices) {
        for (final entity in viewModel.getEntitiesForDevice(device.id)) {
          final ei = entity['ei']?.toString();
          if (ei != null && ei.isNotEmpty) entityIds.add(ei);
        }
      }
      if (entityIds.isEmpty) return;

      final response = await websocket.sendCommand(
        'config/entity_registry/get_entries',
        {'entity_ids': entityIds.toList()},
      );
      if (response == null || response['success'] != true) return;

      final result = response['result'];
      if (result is! Map<String, dynamic>) return;

      for (final entry in result.entries) {
        final entityId = entry.key;
        final value = entry.value;
        if (value is Map<String, dynamic>) {
          final id = value['id']?.toString();
          if (id != null && id.isNotEmpty) {
            _entityIdToRegistryId[entityId] = id;
          }
        }
      }
      if (kDebugMode) {
        debugPrint(
          'ActionsScreen _fetchEntityRegistryMapViaGetEntries: loaded ${_entityIdToRegistryId.length} from get_entries',
        );
      }
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('ActionsScreen _fetchEntityRegistryMapViaGetEntries: error=$e\n$st');
      }
    }
  }

  /// Pre-fetch device automation actions for every device we display (same list as _buildActionsList).
  /// Fetches actions per device_id so each device (including 3-Load Relay lights) has actions ready.
  /// [websocket] when non-null and connected is reused (e.g. from fetchEntities(disconnectAfter: false)).
  Future<void> _prefetchDeviceAutomationActions([HomeAssistantWebSocket? websocket]) async {
    final viewModel = Provider.of<SelectDevicesViewModel>(context, listen: false);
    final allDevices = viewModel.devices;
    final devices = widget.selectedDevices.isNotEmpty
        ? allDevices.where((d) => widget.selectedDevices.any((s) => s.id == d.id)).toList()
        : allDevices;

    final ws = websocket ?? HomeAssistantWebSocket();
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
        if (kDebugMode) {
          debugPrint(
            'ActionsScreen _prefetchDeviceAutomationActions: fetching deviceId=$deviceId deviceName="${device.name}"',
          );
        }
        final actions = await _fetchDeviceAutomationActions(deviceId, ws);
        _deviceAutomationActions[deviceId] = actions;
        if (kDebugMode) {
          final entityIds = actions.map((a) => a['entity_id']?.toString() ?? '').where((s) => s.isNotEmpty).toSet().toList();
          final sample = entityIds.take(10).join(', ');
          debugPrint(
            'ActionsScreen _prefetchDeviceAutomationActions: deviceId=$deviceId count=${actions.length} '
            'entity_ids=(${entityIds.length}) $sample${entityIds.length > 10 ? "..." : ""}',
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
        return;
      }

      // API returns 'actions' (plural), but also support 'action' for backward compatibility
      final actions = result['actions'] as List<dynamic>? ?? result['action'] as List<dynamic>? ?? [];
      // Get SelectDevicesViewModel to access device entities for matching
      final viewModel = Provider.of<SelectDevicesViewModel>(context, listen: false);
      
      // Build device states map from actions
      for (var i = 0; i < actions.length; i++) {
        final action = actions[i];
        
        if (action is Map<String, dynamic>) {
          // New format: type, device_id, entity_id (registry ID), domain
          
          if (action.containsKey('type') && action.containsKey('entity_id')) {
            final actionType = action['type']?.toString() ?? 'toggle';
            final entityRegistryId = action['entity_id']?.toString(); // Registry ID
            final deviceId = action['device_id']?.toString();
            final domain = action['domain']?.toString() ?? 'light';
            // Special handling for TV Remote devices (domain == 'remote')
            // TV Remote actions are saved with remote entity, but UI uses media_player entity
            // We need to find the media_player entity for this device to match correctly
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
                // Fallback: construct from domain if registry ID doesn't look like full ID
                if (!fullEntityId.contains('.')) {
                  fullEntityId = '$domain.$entityRegistryId';
                }
              }
            } else {
              // For other domains, try to construct full entity ID from domain if registry ID doesn't look like full ID
              if (!fullEntityId.contains('.')) {
                // Registry ID format - we'll need to look it up from entity registry
                // For now, store it and match later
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
            if (existingState != null) {
              // Update the existing device state's actionType
              existingState.actionType = actionType;
              existingState.state = state;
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

        // Expand devices with multiple light entities into one row per light (same as device conditions)
        final rows = <Map<String, dynamic>>[];
        for (final device in devices) {
          final entities = viewModel.getEntitiesForDevice(device.id);
          if (entities.isEmpty) continue;
          final lightEntities = entities
              .where((e) => (e['ei']?.toString() ?? '').startsWith('light.'))
              .toList();
          if (lightEntities.length > 1) {
            if (kDebugMode) {
              debugPrint(
                'ActionsScreen _buildActionsList: multi-light device "${device.name}" '
                'lightCount=${lightEntities.length} entityIds=${lightEntities.map((e) => e['ei']).join(",")}',
              );
            }
            for (final entity in lightEntities) {
              final entityId = entity['ei']?.toString() ?? '';
              if (entityId.isEmpty) continue;
              final rawName = entity['en']?.toString() ?? entityId.split('.').last.replaceAll('_', ' ');
              final displayName = (rawName.isEmpty) ? device.name : rawName;
              rows.add({
                'device': device,
                'entity': entity,
                'entityId': entityId,
                'displayName': displayName,
              });
            }
          } else {
            rows.add({'device': device, 'entity': null, 'entityId': null, 'displayName': null});
          }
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
    
    // Get supported actions for this device/entity from device_automation/action/list API.
    // Filter by entity_id so each light row (Light 1, Light 2, Light 3) shows only its actions.
    List<Map<String, dynamic>> filteredActionObjects = [];
    
    // Get device_id from entity data (di = device_id in abbreviated format)
    final deviceId = primaryEntity?['di']?.toString();
    final entityRegistryId = primaryEntity?['id']?.toString();
    
    // Check if this device has a remote entity (Android TV Remote)
    final hasRemoteEntity = deviceId != null && 
        viewModel.getEntitiesForDevice(device.id).any((e) => 
          (e['ei']?.toString() ?? '').startsWith('remote.')
        );
    
    if (deviceId != null && _deviceAutomationActions.containsKey(deviceId)) {
      final allActions = _deviceAutomationActions[deviceId]!;
      // Resolve registry id: API returns entity_id as registry UUID; we have full entity_id (primaryEntityId).
      final registryId = _entityIdToRegistryId[primaryEntityId] ?? entityRegistryId;
      // Filter: match full entity_id, registry UUID, or device-level actions (null/empty entity_id)
      filteredActionObjects = allActions.where((action) {
        final actionEntityId = action['entity_id']?.toString() ?? '';
        final matches = actionEntityId.isEmpty ||
            actionEntityId == primaryEntityId ||
            (registryId != null && registryId.isNotEmpty && actionEntityId == registryId);
        if (domain == 'media_player' && hasRemoteEntity) {
          return matches && (action['type'] == 'turn_on' || action['type'] == 'turn_off' || action['type'] == 'toggle');
        }
        return matches;
      }).toList();
      if (kDebugMode) {
        final apiEntityIds = allActions.map((a) => a['entity_id']?.toString()).take(5).join(',');
        debugPrint(
          'ActionsScreen _buildDeviceActionItem: device="${device.name}" displayName=$displayName '
          'primaryEntityId=$primaryEntityId registryId=$registryId deviceId=$deviceId '
          'allActions=${allActions.length} filtered=${filteredActionObjects.length} '
          'api_entity_ids=$apiEntityIds',
        );
        if (allActions.isNotEmpty && filteredActionObjects.isEmpty) {
          debugPrint(
            'ActionsScreen _buildDeviceActionItem: WARNING no actions matched entity - '
            'check primaryEntityId/registryId vs API entity_id format',
          );
        }
      }
    } else {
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
                        // Use filtered actions for this entity (e.g. Light 1 only for that row)
                        List<Map<String, dynamic>> latestActionObjects = filteredActionObjects;
                        final deviceId = primaryEntity?['di']?.toString();
                        if (deviceId != null && _deviceAutomationActions.containsKey(deviceId)) {
                          final allActions = _deviceAutomationActions[deviceId]!;
                          final registryId = _entityIdToRegistryId[primaryEntityId!] ?? primaryEntity?['id']?.toString();
                          latestActionObjects = allActions.where((action) {
                            final actionEntityId = action['entity_id']?.toString() ?? '';
                            return actionEntityId.isEmpty ||
                                actionEntityId == primaryEntityId ||
                                (registryId != null && registryId.isNotEmpty && actionEntityId == registryId);
                          }).toList();
                          if (domain == 'media_player' && hasRemoteEntity) {
                            latestActionObjects = latestActionObjects
                                .where((a) => a['type'] == 'turn_on' || a['type'] == 'turn_off' || a['type'] == 'toggle')
                                .toList();
                          }
                        }
                        if (latestActionObjects.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No actions available for this device')),
                          );
                          return;
                        }
                        _showActionSelectionDialog(
                          context,
                          actionKey: primaryEntityId!,
                          deviceState: deviceState,
                          actionObjects: latestActionObjects,
                          displayName: displayName,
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
                                List<Map<String, dynamic>> latestActionObjects = filteredActionObjects;
                                final deviceId = primaryEntity?['di']?.toString();
                                if (deviceId != null && _deviceAutomationActions.containsKey(deviceId)) {
                                  final allActions = _deviceAutomationActions[deviceId]!;
                                  final registryId = _entityIdToRegistryId[primaryEntityId!] ?? primaryEntity?['id']?.toString();
                                  latestActionObjects = allActions.where((action) {
                                    final actionEntityId = action['entity_id']?.toString() ?? '';
                                    return actionEntityId.isEmpty ||
                                        actionEntityId == primaryEntityId ||
                                        (registryId != null && registryId.isNotEmpty && actionEntityId == registryId);
                                  }).toList();
                                }
                                return Text(
                                  _getCurrentActionLabel(primaryEntityId!, deviceState, latestActionObjects, displayName, domain),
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
                        List<Map<String, dynamic>> latestActionObjects = filteredActionObjects;
                        final deviceId = primaryEntity?['di']?.toString();
                        if (deviceId != null && _deviceAutomationActions.containsKey(deviceId)) {
                          final allActions = _deviceAutomationActions[deviceId]!;
                          final registryId = _entityIdToRegistryId[primaryEntityId!] ?? primaryEntity?['id']?.toString();
                          latestActionObjects = allActions.where((action) {
                            final actionEntityId = action['entity_id']?.toString() ?? '';
                            return actionEntityId.isEmpty ||
                                actionEntityId == primaryEntityId ||
                                (registryId != null && registryId.isNotEmpty && actionEntityId == registryId);
                          }).toList();
                          if (hasRemoteEntity) {
                            latestActionObjects = latestActionObjects
                                .where((a) => a['type'] == 'turn_on' || a['type'] == 'turn_off' || a['type'] == 'toggle')
                                .toList();
                          }
                        }
                        if (latestActionObjects.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('No actions available for this device')),
                          );
                          return;
                        }
                        _showActionSelectionDialog(
                          context,
                          actionKey: primaryEntityId!,
                          deviceState: deviceState,
                          actionObjects: latestActionObjects,
                          displayName: displayName,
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
                                List<Map<String, dynamic>> latestActionObjects = filteredActionObjects;
                                final deviceId = primaryEntity?['di']?.toString();
                                if (deviceId != null && _deviceAutomationActions.containsKey(deviceId)) {
                                  final allActions = _deviceAutomationActions[deviceId]!;
                                  final registryId = _entityIdToRegistryId[primaryEntityId!] ?? primaryEntity?['id']?.toString();
                                  latestActionObjects = allActions.where((action) {
                                    final actionEntityId = action['entity_id']?.toString() ?? '';
                                    return actionEntityId.isEmpty ||
                                        actionEntityId == primaryEntityId ||
                                        (registryId != null && registryId.isNotEmpty && actionEntityId == registryId);
                                  }).toList();
                                }
                                return Text(
                                  _getCurrentActionLabel(primaryEntityId!, deviceState, latestActionObjects, displayName, domain),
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

  /// Fetch device automation actions from Home Assistant backend API.
  /// Returns full action objects (entity_id, type, domain, device_id) so we can filter by entity
  /// and show labels like "Turn off Light 1" per light (frontend: localizeDeviceAutomationAction).
  /// When [websocket] is non-null and connected, it is reused and not disconnected.
  Future<List<Map<String, dynamic>>> _fetchDeviceAutomationActions(String deviceId, [HomeAssistantWebSocket? websocket]) async {
    try {
      final ws = websocket ?? HomeAssistantWebSocket();
      bool shouldDisconnect = false;
      if (!ws.isConnected) {
        final loginViewModel = Provider.of<LoginViewModel>(
          context,
          listen: false,
        );
        final tokenData = await loginViewModel.getStoredTokenData();
        if (tokenData == null) {
          return [];
        }
        final accessToken = tokenData['access_token'] as String;
        final connected = await ws.connect(accessToken);
        if (!connected) {
          return [];
        }
        shouldDisconnect = true;
      }

      // Fetch device automation actions using device_automation/action/list
      // Frontend returns DeviceAction[] with entity_id, type, domain, device_id per action
      final response = await ws.sendCommand(
        'device_automation/action/list',
        {
          'device_id': deviceId,
        },
      );

      if (shouldDisconnect) {
        ws.disconnect();
      }
      
      if (response != null && response['success'] == true) {
        final actions = response['result'] as List<dynamic>?;
        if (actions != null && actions.isNotEmpty) {
          final list = <Map<String, dynamic>>[];
          for (final action in actions) {
            if (action is Map<String, dynamic> &&
                action['type'] != null &&
                action['type'].toString().isNotEmpty) {
              list.add(Map<String, dynamic>.from(action));
            }
          }
          if (kDebugMode) {
            final sample = list.take(5).map((a) => '${a['entity_id']}:${a['type']}').join(', ');
            debugPrint(
              'ActionsScreen _fetchDeviceAutomationActions: deviceId=$deviceId total=${list.length} '
              'sample=$sample',
            );
          }
          return list;
        }
        if (kDebugMode) {
          debugPrint('ActionsScreen _fetchDeviceAutomationActions: deviceId=$deviceId result empty or null');
        }
        return [];
      }
      if (kDebugMode) {
        debugPrint(
          'ActionsScreen _fetchDeviceAutomationActions: deviceId=$deviceId success=false or null '
          'response=${response != null ? response['success'] : "null"}',
        );
      }
      return [];
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('ActionsScreen _fetchDeviceAutomationActions: deviceId=$deviceId error=$e\n$st');
      }
      return [];
    }
  }

  /// Format action label for display (e.g. "Turn off Light 1") matching frontend localizeDeviceAutomationAction.
  String _formatActionLabel(String actionType, String displayName) {
    final words = actionType.replaceAll('_', ' ').split(' ');
    final label = words.map((w) {
      if (w.isEmpty) return w;
      return w.length > 1 ? '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}' : w.toUpperCase();
    }).join(' ');
    return '$label $displayName';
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

  /// Get current action label to display (e.g. "Turn off Light 1").
  /// [actionKey] must be primaryEntityId so selection is keyed per-entity.
  String _getCurrentActionLabel(
    String actionKey,
    DeviceStateItem deviceState,
    List<Map<String, dynamic>> actionObjects,
    String displayName,
    String domain,
  ) {
    final selectedActionFromMap = _selectedActions[actionKey];
    final selectedAction = selectedActionFromMap ?? deviceState.actionType;
    if (selectedAction != null && selectedAction.isNotEmpty) {
      final matching = actionObjects.where((a) => (a['type']?.toString() ?? '') == selectedAction).toList();
      if (matching.isNotEmpty) {
        return _formatActionLabel(selectedAction, displayName);
      }
      return selectedAction.replaceAll('_', ' ').toUpperCase();
    }
    if (actionObjects.isNotEmpty) {
      return _formatActionLabel(actionObjects.first['type']?.toString() ?? 'toggle', displayName);
    }
    return 'SELECT ACTION';
  }

  /// Show action selection dialog with entity-specific labels (e.g. "Turn off Light 1").
  /// [actionKey] must be primaryEntityId so selection is stored per-entity.
  void _showActionSelectionDialog(
    BuildContext context, {
    required String actionKey,
    required DeviceStateItem deviceState,
    required List<Map<String, dynamic>> actionObjects,
    required String displayName,
    required String domain,
    required double screenHeight,
    required double screenWidth,
    required bool isDarkMode,
  }) {
    if (kDebugMode) {
      final labels = actionObjects.map((a) => _formatActionLabel(a['type']?.toString() ?? '', displayName)).toList();
      debugPrint(
        'ActionsScreen _showActionSelectionDialog: actionKey=$actionKey displayName=$displayName '
        'actionObjects=${actionObjects.length} selected=${_selectedActions[actionKey]} labels=$labels',
      );
    }
    // Deduplicate by type while preserving order
    final seen = <String>{};
    final uniqueActionObjects = actionObjects.where((a) {
      final t = a['type']?.toString() ?? '';
      return t.isNotEmpty && seen.add(t);
    }).toList();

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
                child: uniqueActionObjects.isEmpty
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
            ...uniqueActionObjects.map((actionMap) {
              final action = actionMap['type']?.toString() ?? 'toggle';
              final isSelected = _selectedActions[actionKey] == action;
              final label = _formatActionLabel(action, displayName);
              return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedActions[actionKey] = action;
                  deviceState.actionType = action;
                  if (kDebugMode) {
                    debugPrint(
                      'ActionsScreen action selected: actionKey=$actionKey action=$action '
                      '_selectedActions.keys=${_selectedActions.keys.toList()}',
                    );
                  }
                  if (action == 'toggle') {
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
                // Convert device states map to list and set action types
                final deviceStatesList = _deviceStatesMap.values.map((deviceState) {
                  // Set the action type from selected actions
                  final selectedAction = _selectedActions[deviceState.id];
                  if (selectedAction != null) {
                    deviceState.actionType = selectedAction;
                  }
                  return deviceState;
                }).toList();
                if (kDebugMode) {
                  debugPrint(
                    'ActionsScreen Next: deviceStatesList=${deviceStatesList.length} '
                    'items=${deviceStatesList.map((s) => "${s.id}:${s.actionType}").join("; ")}',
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

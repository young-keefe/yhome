import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'select_devices_viewmodel.dart';
import '../models/discovered_server.dart';
import '../services/server_manager.dart';
import '../services/home_assistant_websocket.dart';

enum DeviceType {
  toggle,
  slider,
}

class DeviceStateItem {
  final String id;
  final String name;
  final String location;
  final String entityId; // Actual entity ID from Home Assistant (e.g., "light.xxx")
  final String domain; // Entity domain
  final String? deviceId; // Device registry ID
  final String? entityRegistryId; // Entity registry ID (UUID format for API)
  String? actionType; // Selected action type (e.g., "toggle", "turn_on", "turn_off")
  String state;
  double sliderValue;
  DeviceType deviceType;
  /// Extra parameters for actions that need them (e.g. set_lock_usercode: code_slot, usercode; clear_lock_usercode: code_slot)
  Map<String, dynamic>? actionParams;
  /// Full action object from device_automation/action/list (for Z-Wave etc.) so we can send exact payload and call capabilities
  Map<String, dynamic>? selectedActionData;

  DeviceStateItem({
    required this.id,
    required this.name,
    required this.location,
    required this.entityId,
    required this.domain,
    this.deviceId,
    this.entityRegistryId,
    this.actionType,
    this.state = 'off',
    this.sliderValue = 0.0,
    this.deviceType = DeviceType.toggle,
    this.actionParams,
    this.selectedActionData,
  });
}

class SelectStatesViewModel extends ChangeNotifier {
  final List<DeviceStateItem> _deviceStates = [];
  bool _isLoading = false;
  String? _error;
  final bool isEditMode;
  final String? editSceneId;
  final String? editAutomationId;
  final dynamic automateViewModel; // AutomateViewModel, but using dynamic to avoid circular dependency

  List<DeviceStateItem> get deviceStates => _deviceStates;
  bool get isLoading => _isLoading;
  String? get error => _error;

  SelectStatesViewModel({
    required List<DeviceItem> selectedDevices,
    this.isEditMode = false,
    this.editSceneId,
    this.editAutomationId,
    this.automateViewModel,
  }) {
    // Initialize asynchronously
    _initializeDeviceStates(selectedDevices);
  }

  Future<String?> _getAccessToken() async {
    try {
      final serverManager = ServerManager();
      final selectedServer = serverManager.selectedServer;
      if (selectedServer == null) return null;

      final prefs = await SharedPreferences.getInstance();
      final serverKey = _getServerKey(selectedServer);
      return prefs.getString('${serverKey}_access_token');
    } catch (e) {
      return null;
    }
  }

  String _getServerKey(DiscoveredServer server) {
    return '${server.ipAddress}_${server.port ?? 8123}';
  }

  String _getBaseUrl() {
    final serverManager = ServerManager();
    return serverManager.getApiBaseUrl();
  }

  /// Initialize device states and fetch current states from Home Assistant
  /// For each selected device, get its controllable entities and their current states
  Future<void> _initializeDeviceStates(List<DeviceItem> selectedDevices) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        _error = 'No access token available';
        _isLoading = false;
        notifyListeners();
        return;
      }

      // Use WebSocket to fetch entity registry and states
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);
      
      if (!connected) {
        _error = 'Failed to connect to WebSocket';
        _isLoading = false;
        notifyListeners();
        return;
      }

      // Get entity registry for display (optimized for scene editor, filters disabled entities)
      final entityResponse = await websocket.sendCommand(
        'config/entity_registry/list_for_display',
        {'id': DateTime.now().millisecondsSinceEpoch, 'type': 'config/entity_registry/list_for_display'},
      );

      // Get current states using WebSocket get_states command
      final statesResponse = await websocket.sendCommand(
        'get_states',
        {'id': DateTime.now().millisecondsSinceEpoch + 1, 'type': 'get_states'},
      );
      
      if (statesResponse == null || statesResponse['success'] != true) {
        _error = 'Failed to fetch entity states: ${statesResponse?['error'] ?? 'Unknown error'}';
        websocket.disconnect();
        _isLoading = false;
        notifyListeners();
        return;
      }

      final List<dynamic> allStates = statesResponse['result'] as List<dynamic>? ?? [];
      final statesMap = <String, Map<String, dynamic>>{};
      
      // Create a map of entity_id -> state for quick lookup
      for (var state in allStates) {
        if (state is Map<String, dynamic>) {
          final entityId = state['entity_id']?.toString();
          if (entityId != null) {
            statesMap[entityId] = state;
          }
        }
      }

      // Controllable domains for scenes
      final controllableDomains = [
        'light', 'switch', 'fan', 'cover', 'climate', 'lock',
        'input_boolean', 'media_player', 'vacuum', 'humidifier',
        'water_heater', 'valve', 'remote',
      ];
      
      // Excluded domains
      final excludedDomains = [
        'sensor', 'binary_sensor', 'device_tracker', 'person',
        'sun', 'weather', 'zone', 'automation', 'scene', 'script',
      ];

      // Build map of device_id -> list of controllable entities
      // list_for_display already filters disabled entities, so we just need to filter by domain
      final Map<String, List<Map<String, dynamic>>> deviceEntitiesMap = {};
      int totalEntitiesProcessed = 0;
      int lightEntitiesFound = 0;
      int entitiesSkippedExcluded = 0;
      int entitiesSkippedNotControllable = 0;
      int entitiesSkippedConfig = 0;
      int entitiesSkippedNoDeviceId = 0;
      
      // Track which devices have remote entities (for Android TV Remote detection)
      final Map<String, bool> deviceHasRemoteEntity = {};
      
      if (entityResponse != null && entityResponse['success'] == true) {
        final result = entityResponse['result'] as Map<String, dynamic>?;
        if (result != null) {
          final entitiesList = result['entities'] as List<dynamic>?;
          final categoryMap = result['entity_categories'] as Map<String, dynamic>?;
          
          if (entitiesList != null) {
            // First pass: identify devices that have remote entities
            for (var entity in entitiesList) {
              if (entity is! Map<String, dynamic>) continue;
              
              final entityId = entity['ei']?.toString() ?? '';
              if (entityId.isEmpty) continue;
              
              final domain = entityId.split('.').first;
              final deviceId = entity['di']?.toString();
              
              if (deviceId != null && deviceId.isNotEmpty && domain == 'remote') {
                deviceHasRemoteEntity[deviceId] = true;
              }
            }
            
            // Second pass: filter entities based on rules
            // list_for_display uses abbreviated keys: ei=entity_id, pl=platform, di=device_id, ec=entity_category
            for (var entity in entitiesList) {
              if (entity is! Map<String, dynamic>) continue;
              
              totalEntitiesProcessed++;
              // ei = entity_id
              final entityId = entity['ei']?.toString() ?? '';
              if (entityId.isEmpty) continue;
              
              final domain = entityId.split('.').first;
              
              // Skip excluded domains
              if (excludedDomains.contains(domain)) {
                entitiesSkippedExcluded++;
                continue;
              }
              
              // Skip entities that start with media_player UNLESS the device also has remote entities
              // This allows Android TV Remote devices (which have both) but excludes regular Google Cast devices
              if (entityId.startsWith('media_player.')) {
                final deviceId = entity['di']?.toString();
                // Only include media_player entities if device has remote entities (Android TV Remote)
                if (deviceId == null || !deviceHasRemoteEntity.containsKey(deviceId) || !deviceHasRemoteEntity[deviceId]!) {
                  entitiesSkippedExcluded++;
                  continue;
                }
                // Device has remote entities, so include this media_player entity
              }
              
              // Only include controllable domains
              if (!controllableDomains.contains(domain)) {
                entitiesSkippedNotControllable++;
                continue;
              }
              
              // Skip config/diagnostic entities
              // ec = entity_category (number that maps to categoryMap)
              final entityCategoryKey = entity['ec']?.toString();
              if (entityCategoryKey != null && categoryMap != null) {
                final categoryValue = categoryMap[entityCategoryKey];
                if (categoryValue == 'config' || categoryValue == 'diagnostic') {
                  entitiesSkippedConfig++;
                  continue;
                }
              }
              
              // di = device_id
              final deviceId = entity['di']?.toString();
              if (deviceId != null && deviceId.isNotEmpty) {
                if (!deviceEntitiesMap.containsKey(deviceId)) {
                  deviceEntitiesMap[deviceId] = [];
                }
                deviceEntitiesMap[deviceId]!.add(entity);
                
                if (domain == 'light') {
                  lightEntitiesFound++;
                }
              } else {
                entitiesSkippedNoDeviceId++;
              }
            }
          }
        }
      }

      _deviceStates.clear();

      // For each selected device, get its entities and create DeviceStateItems
      for (var device in selectedDevices) {
        final deviceEntities = deviceEntitiesMap[device.id] ?? [];
        
        // If device has no controllable entities, skip it
        if (deviceEntities.isEmpty) {
          continue;
        }
        
        // For each entity in the device, create a DeviceStateItem
        for (var entity in deviceEntities) {
          // ei = entity_id
          final entityId = entity['ei']?.toString() ?? '';
          if (entityId.isEmpty) {
            continue;
          }
          
          final domain = entityId.split('.').first;
          
          // Get friendly name
          // en = name, hn = has_entity_name
          final entityState = statesMap[entityId];
          final attributes = entityState?['attributes'] as Map<String, dynamic>? ?? {};
          final friendlyName = attributes['friendly_name']?.toString() ?? 
                              entity['en']?.toString() ?? 
                              entityId;
          
          // Determine device type based on domain
          DeviceType type;
          double sliderValue = 0.0;
          String state = 'off'; // Default state

          if (domain == 'light') {
            // Lights can have brightness (slider)
            type = DeviceType.slider;
            
            // When editing a scene, don't use current device state - use default and let pre-fill set it from scene
            if (isEditMode && editSceneId != null) {
              // Default values - will be overridden by _preFillStatesForEdit
              sliderValue = 0.0;
              state = 'off';
            } else {
              // For new scenes, use current device state
              final currentState = entityState?['state']?.toString().toLowerCase() ?? 'off';
              final effectiveState = (currentState == 'unavailable') ? 'off' : currentState;
            final brightness = attributes['brightness'] as int? ?? 0;
            sliderValue = (brightness / 255 * 100).clamp(0.0, 100.0);
            // If brightness is 0 or unavailable, state should be 'off'
            if (brightness == 0 || effectiveState == 'off') {
              state = 'off';
            } else {
              state = 'on';
              }
            }
          } else if (domain == 'remote') {
            // Remote entities send commands, not states - they're not suitable for scenes
            // Skip remote entities in scene state selection (they're used in automations as actions)
            continue;
          } else {
            // Switches, fans, media_player, etc. are toggles
            type = DeviceType.toggle;
            
            // When editing a scene, don't use current device state - use default and let pre-fill set it from scene
            if (isEditMode && editSceneId != null) {
              // Default values - will be overridden by _preFillStatesForEdit
              state = 'off';
            } else {
              // For new scenes, use current device state
              final currentState = entityState?['state']?.toString().toLowerCase() ?? 'off';
              final effectiveState = (currentState == 'unavailable') ? 'off' : currentState;
            state = effectiveState;
            }
          }

          // Get device_id from entity data (di = device_id in abbreviated format)
          final deviceId = entity['di']?.toString();

          _deviceStates.add(
            DeviceStateItem(
              id: entityId, // Use entity_id as id for DeviceStateItem
              name: friendlyName,
              location: device.location,
              entityId: entityId,
              domain: domain,
              deviceId: deviceId,
              state: state,
              sliderValue: sliderValue,
              deviceType: type,
            ),
          );
        }
      }
      
      websocket.disconnect();
      
      if (_deviceStates.isEmpty) {
        _error = 'No controllable entities found for selected devices';
      } else {
        // Pre-fill states if in edit mode
        // This will override any default states set above with values from scene/automation
        if (isEditMode) {
          await _preFillStatesForEdit();
        } else {
        }
      }
    } catch (e, stackTrace) {
      _error = 'Error fetching entity states: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void updateSliderValue(String deviceId, double value) {
    // value is between 0.0 and 1.0 from Slider, convert to percentage (0-100)
    final index = _deviceStates.indexWhere((state) => state.id == deviceId);
    if (index != -1) {
      _deviceStates[index].sliderValue = value * 100;
      // Update state to 'on' when brightness > 0
      if (_deviceStates[index].sliderValue > 0) {
        _deviceStates[index].state = 'on';
      } else {
        _deviceStates[index].state = 'off';
      }
      notifyListeners();
    }
  }

  void updateToggleState(String deviceId, String newState) {
    final index = _deviceStates.indexWhere((state) => state.id == deviceId);
    if (index != -1) {
      final deviceState = _deviceStates[index];
      deviceState.state = newState.toLowerCase();
      // If turning off a slider device, set brightness to 0
      if (deviceState.deviceType == DeviceType.slider && newState.toLowerCase() == 'off') {
        deviceState.sliderValue = 0.0;
      }
      notifyListeners();
    } else {
    }
  }

  /// Pre-fill device states from scene/automation entities in edit mode
  /// This sets device states from the scene/automation data instead of current device state
  Future<void> _preFillStatesForEdit() async {
    if (automateViewModel == null) {
      return;
    }

    try {
      Map<String, dynamic>? sceneData;
      
      if (editSceneId != null) {
        // Call getSceneFromServer method
        final result = await (automateViewModel as dynamic).getSceneFromServer(editSceneId!);
        if (result != null && !result.containsKey('error')) {
          sceneData = result;
        } else {
        }
      } else if (editAutomationId != null) {
        // Get automation data
        final result = await (automateViewModel as dynamic).getAutomationFromServer(editAutomationId!);
        if (result != null && !result.containsKey('error')) {
          sceneData = result; // Reuse sceneData variable for automation data
        } else {
          return;
        }
      }

      if (sceneData == null) {
        return;
      }

      Map<String, dynamic>? entityStates = {};
      
      if (editSceneId != null) {
        // For scenes, get entities map
        if (!sceneData.containsKey('entities')) {
          return;
        }
        final entities = sceneData['entities'] as Map<String, dynamic>?;
        if (entities == null || entities.isEmpty) {
          return;
        }
        
        // Convert scene entities format to entityStates format with action types
        // Scene entities format: { "entity_id": "on" } or { "entity_id": { "state": "on", "brightness": 255 } }
        for (var entry in entities.entries) {
          final entityId = entry.key;
          final entityValue = entry.value;
          
          String state = 'off';
          int? brightness;
          String? actionType;
          
          if (entityValue is Map<String, dynamic>) {
            // New format: { "state": "on", "brightness": 255 } or { "state": "on", "action_type": "toggle" }
            state = entityValue['state']?.toString().toLowerCase() ?? 'off';
            brightness = entityValue['brightness'] as int?;
            
            // Check if action_type is stored (for toggle actions)
            final storedActionType = entityValue['action_type']?.toString();
            
            if (storedActionType != null) {
              actionType = storedActionType;
            }
          } else if (entityValue is String) {
            // Old format: "on" or "off"
            state = entityValue.toLowerCase();
          }
          
          // Infer action type from state and brightness only if not already set
          if (actionType == null) {
          if (brightness != null && brightness > 0) {
            actionType = 'set_brightness';
          } else if (state == 'on') {
            // Check if device supports toggle, otherwise use turn_on
            // For now, default to turn_on, but we'll check domain later
            actionType = 'turn_on';
          } else if (state == 'off') {
            actionType = 'turn_off';
            }
          }
          
          entityStates![entityId] = {
            'state': state,
            'brightness': brightness,
            'actionType': actionType,
          };
        }
      } else if (editAutomationId != null) {
        // For automations, check if this is for conditions (device triggers) or actions
        // If we're in SelectStatesScreen with automation flow, it's for conditions/triggers
        // If we're in ActionsScreen, it's for actions
        // We'll check triggers first (for device triggers), then conditions, then actions
        
        // First, try to extract from triggers (for device triggers)
        // Support both old format (platform) and new format (trigger: "device", type: "turned_on"/"turned_off")
        final triggers = sceneData['triggers'] as List<dynamic>? ?? sceneData['trigger'] as List<dynamic>? ?? [];
        
        // Build entity states map from device triggers
        // Match by device_id first (more reliable), then by entity_id (registry ID or full ID)
        for (var trigger in triggers) {
          if (trigger is Map<String, dynamic>) {
            final platform = trigger['platform']?.toString();
            final triggerType = trigger['trigger']?.toString();
            final type = trigger['type']?.toString();
            
            // Check for device triggers in both formats
            bool isDeviceTrigger = false;
            if (platform == 'device' || platform == 'state') {
              isDeviceTrigger = true;
            } else if (triggerType == 'device' && type != null) {
              // New format: trigger: "device", type: "turned_on"/"turned_off"
              isDeviceTrigger = true;
            }
            
            if (isDeviceTrigger) {
              final deviceId = trigger['device_id']?.toString();
              final entityRegistryId = trigger['entity_id']?.toString(); // This might be registry ID (UUID) or full entity ID
              
              // Map trigger type to state
              String state = 'off';
              if (type == 'turned_on' || type == 'turn_on') {
                state = 'on';
              } else if (type == 'turned_off' || type == 'turn_off') {
                state = 'off';
              }
              
              // Try to match by device_id first (most reliable)
              if (deviceId != null && deviceId.isNotEmpty) {
                // Find entities for this device in our device states
                for (var deviceState in _deviceStates) {
                  if (deviceState.deviceId == deviceId) {
                    // Match found by device_id
                    entityStates![deviceState.entityId] = {
                      'state': state,
                      'brightness': null,
                    };
                    break; // Found match, no need to check other entities
                  }
                }
              } else if (entityRegistryId != null) {
                // Fallback: match by entity_id (might be registry ID or full entity ID)
                // Try direct match first
                if (_deviceStates.any((ds) => ds.entityId == entityRegistryId || ds.entityRegistryId == entityRegistryId)) {
                  // Find the matching device state
                  for (var deviceState in _deviceStates) {
                    if (deviceState.entityId == entityRegistryId || deviceState.entityRegistryId == entityRegistryId) {
                      entityStates![deviceState.entityId] = {
                        'state': state,
                        'brightness': null,
                      };
                      break;
                    }
                  }
                } else {
                  // Store with registry ID, will be matched later when we have entity registry data
                  entityStates![entityRegistryId] = {
                    'state': state,
                    'brightness': null,
                  };
                }
              }
            }
          }
        }
        
        // If no triggers found, try conditions (for state conditions)
        if (entityStates.isEmpty) {
          final conditions = sceneData['condition'] as List<dynamic>? ?? [];
          
          // Build entity states map from conditions (state conditions)
          for (var condition in conditions) {
            if (condition is Map<String, dynamic>) {
              final conditionType = condition['condition']?.toString() ?? condition['platform']?.toString();
              if (conditionType == 'state') {
                final entityId = condition['entity_id']?.toString();
                if (entityId != null) {
                  final state = condition['state']?.toString() ?? condition['to']?.toString() ?? 'off';
                  final attribute = condition['attribute']?.toString();
                  
                  // If it's a brightness attribute, extract brightness value
                  int? brightness;
                  if (attribute == 'brightness' && condition.containsKey('above')) {
                    brightness = condition['above'] as int?;
                  } else if (attribute == 'brightness' && condition.containsKey('below')) {
                    brightness = condition['below'] as int?;
                  }
                  
                  entityStates![entityId] = {
                    'state': state.toLowerCase(),
                    'brightness': brightness,
                  };
                }
              }
            }
          }
        }
        
        // If still no states found, fall back to actions (for ActionsScreen)
        if (entityStates.isEmpty) {
          final actions = sceneData['action'] as List<dynamic>? ?? [];
          
          // Build entity states map from actions
          for (var action in actions) {
            if (action is Map<String, dynamic>) {
              // Support both old format (entity_id directly) and new format (target.entity_id)
              String? entityId;
              if (action.containsKey('entity_id')) {
                // Old format
                entityId = action['entity_id']?.toString();
              } else if (action.containsKey('target')) {
                // New format: target.entity_id
                final target = action['target'] as Map<String, dynamic>?;
                if (target != null) {
                  entityId = target['entity_id']?.toString();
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
                if (service.contains('turn_on')) {
                  state = 'on';
                } else if (service.contains('turn_off')) {
                  state = 'off';
                }
                
                entityStates![entityId] = {
                  'state': state,
                  'brightness': brightness,
                };
              }
            }
          }
        }
      }
      
      if (entityStates == null || entityStates.isEmpty) {
        return;
      }
      
      // Update device states with entity data from scene
      // Match by entityId (full entity ID) or entityRegistryId
      int updatedCount = 0;
      for (var deviceState in _deviceStates) {
        final entityId = deviceState.entityId;
        final entityRegistryId = deviceState.entityRegistryId;
        
        // Try to find matching entity state
        Map<String, dynamic>? entityData;
        
        // First try direct entityId match
        if (entityStates.containsKey(entityId)) {
          entityData = entityStates[entityId] as Map<String, dynamic>?;
        }
        // Then try entityRegistryId match
        else if (entityRegistryId != null && entityStates.containsKey(entityRegistryId)) {
          entityData = entityStates[entityRegistryId] as Map<String, dynamic>?;
        }
        // Finally, check if any key in entityStates matches (for registry ID matching)
        else {
          for (var key in entityStates.keys) {
            if (key == entityId || key == entityRegistryId) {
              entityData = entityStates[key] as Map<String, dynamic>?;
              break;
            }
          }
        }
        
        if (entityData != null) {
          // Update state from scene data (not current device state)
          final state = entityData['state']?.toString().toLowerCase() ?? 'off';
          deviceState.state = state;
          
          // Update brightness for slider devices from scene data
          if (deviceState.deviceType == DeviceType.slider) {
            final brightness = entityData['brightness'] as int?;
            if (brightness != null) {
              final newSliderValue = (brightness / 255 * 100).clamp(0.0, 100.0);
              deviceState.sliderValue = newSliderValue;
              // Ensure state is 'on' if brightness > 0
              if (brightness > 0 && state == 'off') {
                deviceState.state = 'on';
              }
            } else if (state == 'off') {
              deviceState.sliderValue = 0.0;
            }
          }
          
          // Update action type if available
          final actionType = entityData['actionType']?.toString();
          
          if (actionType != null) {
            deviceState.actionType = actionType;
          } else {
            // Infer action type from state and domain if not provided
            if (deviceState.domain == 'light') {
              if (deviceState.sliderValue > 0) {
                deviceState.actionType = 'set_brightness';
              } else if (state == 'on') {
                deviceState.actionType = 'turn_on';
              } else {
                deviceState.actionType = 'turn_off';
              }
            } else {
              if (state == 'on') {
                deviceState.actionType = 'turn_on';
              } else {
                deviceState.actionType = 'turn_off';
              }
            }
          }
          updatedCount++;
        } else {
        }
      }
      notifyListeners();
    } catch (e) {
      // Error pre-filling states
    }
  }
}

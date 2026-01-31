import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/automation.dart';
import '../models/discovered_server.dart';
import '../models/scene.dart';
import '../screens/select_devices_screen.dart';
import '../screens/select_triggers_screen.dart';
import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../viewmodels/select_states_viewmodel.dart';

class AutomateViewModel extends ChangeNotifier {
  bool _showCreatePopup = false;
  bool _showDetailsPopup = false;
  String? _selectedItemId;
  bool _isSelectedItemScene = true; // true for scene, false for automation
  final List<Scene> _scenes = [];
  final List<Automation> _automations = [];
  bool _isLoadingScenes = false;
  bool _isLoadingAutomations = false;
  String? _scenesError;
  String? _automationsError;

  // Schedule trigger data for automation creation
  TimeOfDay? _scheduleTime;
  bool? _scheduleIsAm;
  List<String>?
  _scheduleWeekdays; // Two-letter codes: Su, Mo, Tu, We, Th, Fr, Sa

  // Device trigger data (for device-based triggers)
  List<DeviceStateItem>?
  _deviceTriggerStates; // Device states for triggers/conditions

  bool get showCreatePopup => _showCreatePopup;
  bool get showDetailsPopup => _showDetailsPopup;
  String? get selectedItemId => _selectedItemId;
  bool get isSelectedItemScene => _isSelectedItemScene;
  List<Scene> get scenes => List.unmodifiable(_scenes);
  List<Automation> get automations => List.unmodifiable(_automations);
  bool get isLoadingScenes => _isLoadingScenes;
  bool get isLoadingAutomations => _isLoadingAutomations;
  String? get scenesError => _scenesError;
  String? get automationsError => _automationsError;

  // Schedule trigger data getters
  TimeOfDay? get scheduleTime => _scheduleTime;
  bool? get scheduleIsAm => _scheduleIsAm;
  List<String>? get scheduleWeekdays => _scheduleWeekdays;

  // Device trigger data getters
  List<DeviceStateItem>? get deviceTriggerStates => _deviceTriggerStates;

  // Store schedule trigger data
  void setScheduleTriggerData(
    TimeOfDay time,
    bool isAm,
    List<String> weekdays,
  ) {
    _scheduleTime = time;
    _scheduleIsAm = isAm;
    _scheduleWeekdays = List<String>.from(weekdays);
    notifyListeners();
  }

  // Clear schedule trigger data
  void clearScheduleTriggerData() {
    _scheduleTime = null;
    _scheduleIsAm = null;
    _scheduleWeekdays = null;
    notifyListeners();
  }

  // Store device trigger data (device states for triggers/conditions)
  void setDeviceTriggerStates(List<DeviceStateItem> deviceStates) {
    _deviceTriggerStates = List.from(deviceStates);
    notifyListeners();
  }

  // Clear device trigger data
  void clearDeviceTriggerStates() {
    _deviceTriggerStates = null;
    notifyListeners();
  }

  // Build device triggers from stored device states
  List<Map<String, dynamic>> buildDeviceTriggers() {
    if (_deviceTriggerStates == null || _deviceTriggerStates!.isEmpty) {
      return [];
    }

    final List<Map<String, dynamic>> triggers = [];

    for (var deviceState in _deviceTriggerStates!) {
      final deviceId = deviceState.deviceId ?? '';
      final entityRegistryId =
          deviceState.entityRegistryId ?? deviceState.entityId;
      final domain = deviceState.domain;
      final state = deviceState.state.toLowerCase();

      // Map state to trigger type
      // "on" -> "turned_on", "off" -> "turned_off", etc.
      String triggerType = 'turned_on'; // Default
      if (state == 'off') {
        triggerType = 'turned_off';
      } else if (state == 'on') {
        triggerType = 'turned_on';
      }

      triggers.add({
        'type': triggerType,
        'device_id': deviceId,
        'entity_id': entityRegistryId,
        'domain': domain,
        'trigger': 'device',
      });
    }

    return triggers;
  }

  // Build trigger from stored schedule data
  List<Map<String, dynamic>> buildScheduleTrigger() {
    if (_scheduleTime == null ||
        _scheduleWeekdays == null ||
        _scheduleWeekdays!.isEmpty) {
      return [];
    }

    // TimeOfDay stores hours in 24-hour format (0-23)
    // showTimePicker returns 24-hour format, so we can use it directly
    int hour = _scheduleTime!.hour;
    int minute = _scheduleTime!.minute;

    // Format time as HH:MM:SS (API expects HH:MM or HH:MM:SS)
    final timeStr =
        '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}:00';

    // Convert two-letter day codes to lowercase abbreviations
    final dayMap = {
      'Su': 'sun',
      'Mo': 'mon',
      'Tu': 'tue',
      'We': 'wed',
      'Th': 'thu',
      'Fr': 'fri',
      'Sa': 'sat',
    };

    // Filter and map only valid two-letter codes, ignore any invalid values
    final weekdays = _scheduleWeekdays!
        .where(
          (day) => dayMap.containsKey(day),
        ) // Only keep valid two-letter codes
        .map((day) => dayMap[day]!)
        .toList();

    return [
      {
        'trigger': 'time', // API expects 'trigger' not 'platform'
        'at': timeStr,
        'weekday': weekdays,
      },
    ];
  }

  // Build all triggers (device triggers take priority over schedule triggers)
  List<Map<String, dynamic>> buildTriggers() {
    // If device triggers exist, use them (don't include schedule triggers)
    final deviceTriggers = buildDeviceTriggers();
    if (deviceTriggers.isNotEmpty) {
      return deviceTriggers;
    }

    // Otherwise, use schedule triggers
    final scheduleTriggers = buildScheduleTrigger();
    return scheduleTriggers;
  }

  AutomateViewModel() {
    // Fetch scenes and automations from server
    fetchScenes();
    fetchAutomations();
  }

  void showCreateNewPopup() {
    _showCreatePopup = true;
    notifyListeners();
  }

  void hideCreateNewPopup() {
    _showCreatePopup = false;
    notifyListeners();
  }

  void openDetailsPopup(String itemId, bool isScene) {
    _selectedItemId = itemId;
    _isSelectedItemScene = isScene;
    _showDetailsPopup = true;
    notifyListeners();
  }

  void hideDetailsPopup() {
    _showDetailsPopup = false;
    _selectedItemId = null;
    notifyListeners();
  }

  Scene? getSelectedScene() {
    if (_selectedItemId == null || !_isSelectedItemScene) return null;
    return _scenes.firstWhere(
      (scene) => scene.id == _selectedItemId,
      orElse: () => _scenes.first,
    );
  }

  Automation? getSelectedAutomation() {
    if (_selectedItemId == null || _isSelectedItemScene) return null;
    return _automations.firstWhere(
      (automation) => automation.id == _selectedItemId,
      orElse: () => _automations.first,
    );
  }

  void createNewScene(BuildContext context) {
    _showCreatePopup = false;
    notifyListeners();
    // Pass this AutomateViewModel instance to SelectDevicesScreen
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SelectDevicesScreen(automateViewModel: this),
      ),
    );
  }

  void createNewAutomation(BuildContext context) {
    _showCreatePopup = false;
    notifyListeners();
    // Pass this AutomateViewModel instance to SelectTriggersScreen
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SelectTriggersScreen(automateViewModel: this),
      ),
    );
  }

  void addScene(Scene scene) {
    _scenes.add(scene);
    notifyListeners();
  }

  void addAutomation(Automation automation) {
    _automations.add(automation);
    notifyListeners();
  }

  // Note: deleteScene and deleteAutomation are now handled directly via API calls
  // in the UI layer. These methods are kept for backward compatibility but
  // the UI should call deleteSceneFromServer/deleteAutomationFromServer directly.
  void deleteScene(String sceneId) async {
    // Delete from server first
    final success = await deleteSceneFromServer(sceneId);
    if (success) {
      // Remove from local list and refresh
      _scenes.removeWhere((scene) => scene.id == sceneId);
      await fetchScenes(); // Refresh from server
      notifyListeners();
    }
  }

  void deleteAutomation(String automationId) async {
    // Delete from server first
    final success = await deleteAutomationFromServer(automationId);
    if (success) {
      // Remove from local list and refresh
      _automations.removeWhere((automation) => automation.id == automationId);
      await fetchAutomations(); // Refresh from server
      notifyListeners();
    }
  }

  void updateScene(Scene updatedScene) {
    final index = _scenes.indexWhere((scene) => scene.id == updatedScene.id);
    if (index != -1) {
      _scenes[index] = updatedScene;
      notifyListeners();
    }
  }

  void updateAutomation(Automation updatedAutomation) {
    final index = _automations.indexWhere(
      (automation) => automation.id == updatedAutomation.id,
    );
    if (index != -1) {
      _automations[index] = updatedAutomation;
      notifyListeners();
    }
  }

  // ==================== Helper Methods ====================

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

  // ==================== Scene CRUD APIs ====================

  /// Create a new scene on the server
  ///
  /// [sceneId] - Unique identifier for the scene
  /// [name] - Display name for the scene
  /// [entities] - Dictionary mapping entity IDs to their desired states
  /// [icon] - Optional icon for the scene (e.g., "mdi:lightbulb")
  Future<Map<String, dynamic>?> createSceneOnServer(
    String sceneId,
    String name,
    Map<String, dynamic> entities, {
    String? icon,
  }) async {
    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        return {'error': 'No access token available'};
      }

      final baseUrl = _getBaseUrl();
      final url = Uri.parse('$baseUrl/api/config/scene/config/$sceneId');

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final data = {'id': sceneId, 'name': name, 'entities': entities};

      if (icon != null) {
        data['icon'] = icon;
      }

      final response = await http
          .post(url, headers: headers, body: jsonEncode(data))
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        // Refresh scenes list after successful creation
        await fetchScenes();
        return jsonDecode(response.body);
      } else {
        final errorData = jsonDecode(response.body);
        return {'error': errorData['message'] ?? 'Failed to create scene'};
      }
    } catch (e) {
      return {'error': 'Error creating scene: $e'};
    }
  }

  /// Get a scene by ID from the server
  Future<Map<String, dynamic>?> getSceneFromServer(String sceneId) async {
    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        return {'error': 'No access token available'};
      }

      final baseUrl = _getBaseUrl();
      final url = Uri.parse('$baseUrl/api/config/scene/config/$sceneId');
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 30));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        return decoded;
      } else if (response.statusCode == 404) {
        return null; // Scene not found
      } else {
        final errorData = jsonDecode(response.body);
        return {'error': errorData['message'] ?? 'Failed to get scene'};
      }
    } catch (e, stackTrace) {
      return {'error': 'Error getting scene: $e'};
    }
  }

  /// Update an existing scene on the server
  Future<Map<String, dynamic>?> updateSceneOnServer(
    String sceneId,
    String name,
    Map<String, dynamic> entities, {
    String? icon,
  }) async {
    try {
      // First get current scene
      final current = await getSceneFromServer(sceneId);
      if (current == null || current.containsKey('error')) {
        return {'error': 'Scene not found'};
      }

      // Merge updates
      current['name'] = name;
      current['entities'] = entities;
      if (icon != null) {
        current['icon'] = icon;
      }

      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        return {'error': 'No access token available'};
      }

      final baseUrl = _getBaseUrl();
      final url = Uri.parse('$baseUrl/api/config/scene/config/$sceneId');

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final response = await http
          .post(url, headers: headers, body: jsonEncode(current))
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        // Refresh scenes list after successful update
        await fetchScenes();
        return jsonDecode(response.body);
      } else {
        final errorData = jsonDecode(response.body);
        return {'error': errorData['message'] ?? 'Failed to update scene'};
      }
    } catch (e) {
      return {'error': 'Error updating scene: $e'};
    }
  }

  /// Delete a scene from the server
  Future<bool> deleteSceneFromServer(String sceneId) async {
    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        return false;
      }

      final baseUrl = _getBaseUrl();
      final url = Uri.parse('$baseUrl/api/config/scene/config/$sceneId');

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final response = await http
          .delete(url, headers: headers)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        // Refresh scenes list after successful deletion
        await fetchScenes();
        return true;
      } else {
        return false; // Scene not found or error
      }
    } catch (e) {
      return false;
    }
  }

  /// Activate a scene using service call
  ///
  /// [sceneId] - Scene identifier
  /// [transition] - Optional transition time in seconds (0-300)
  Future<Map<String, dynamic>?> activateSceneOnServer(
    String sceneId, {
    int? transition,
  }) async {
    try {
      // First, get the scene data to see what entities it contains
      final sceneData = await getSceneFromServer(sceneId);

      if (sceneData != null && !sceneData.containsKey('error')) {
        final entities = sceneData['entities'] as Map<String, dynamic>?;

        // Check if any entities have action_type: 'toggle' in metadata
        // This is the proper way to detect toggle scenes - using capabilities/metadata
        // Supports both switch.* and light.* entities
        bool hasToggleAction = false;
        List<String> toggleEntityIds = [];
        Map<String, String> entityDomains =
            {}; // Track domain ('switch' or 'light') for each entity

        if (entities != null) {
          entities.forEach((entityId, entityValue) {
            // Check if entity has action_type: 'toggle' in metadata
            // This is stored when scene is created with toggle action
            if (entityValue is Map<String, dynamic>) {
              final actionType = entityValue['action_type']?.toString();

              if (actionType == 'toggle') {
                // Extract domain from entity_id (e.g., 'switch.entity' or 'light.entity')
                final domain = entityId.split('.').first;

                // Only handle entities that support toggle (switch, light, fan, etc.)
                if (domain == 'switch' ||
                    domain == 'light' ||
                    domain == 'fan') {
                  hasToggleAction = true;
                  toggleEntityIds.add(entityId);
                  entityDomains[entityId] = domain;
                }
              }
            }
          });
        }

        // If we found toggle actions in scene entities, handle them
        if (hasToggleAction && toggleEntityIds.isNotEmpty) {
          final accessToken = await _getAccessToken();
          if (accessToken == null || accessToken.isEmpty) {
            return {'error': 'No access token available'};
          }

          try {
            final websocket = HomeAssistantWebSocket();
            final connected = await websocket.connect(accessToken);

            if (!connected) {
              // Fall through to normal scene apply
            } else {
              // Get current states first
              final statesResponse = await websocket.sendCommand('get_states', {
                'id': DateTime.now().millisecondsSinceEpoch + 4000,
                'type': 'get_states',
              });

              Map<String, String> currentEntityStates = {};
              if (statesResponse != null && statesResponse['success'] == true) {
                final allStates =
                    statesResponse['result'] as List<dynamic>? ?? [];

                for (var state in allStates) {
                  if (state is Map<String, dynamic>) {
                    final entityId = state['entity_id']?.toString();
                    if (entityId != null &&
                        toggleEntityIds.contains(entityId)) {
                      final stateValue = state['state']?.toString();
                      currentEntityStates[entityId] =
                          (stateValue?.toLowerCase() ?? 'off');
                    }
                  }
                }
              }

              // Toggle each entity (switch or light)
              // Domain is correctly set to 'switch' for switch.* entities and 'light' for light.* entities
              for (var entityId in toggleEntityIds) {
                final currentState = currentEntityStates[entityId] ?? 'off';
                final newState = currentState == 'on' ? 'off' : 'on';
                final domain =
                    entityDomains[entityId] ??
                    'switch'; // Default to 'switch' for safety

                final serviceData = <String, dynamic>{'entity_id': entityId};

                final service = newState == 'on' ? 'turn_on' : 'turn_off';

                // Call the appropriate service: switch.turn_on/turn_off or light.turn_on/turn_off
                await websocket.callService(domain, service, serviceData);
              }

              // Wait a bit and verify states changed
              await Future.delayed(const Duration(milliseconds: 500));

              final verifyResponse = await websocket.sendCommand('get_states', {
                'id': DateTime.now().millisecondsSinceEpoch + 5000,
                'type': 'get_states',
              });

              if (verifyResponse != null && verifyResponse['success'] == true) {
                final allStatesAfter =
                    verifyResponse['result'] as List<dynamic>? ?? [];
                Map<String, String> statesAfterMap = {};

                for (var state in allStatesAfter) {
                  if (state is Map<String, dynamic>) {
                    final entityId = state['entity_id']?.toString();
                    if (entityId != null &&
                        toggleEntityIds.contains(entityId)) {
                      final stateValue = state['state']?.toString();
                      statesAfterMap[entityId] =
                          (stateValue?.toLowerCase() ?? 'unknown');
                    }
                  }
                }
              }

              websocket.disconnect();
              return {'success': true};
            }
          } catch (e, stackTrace) {
            // Fall through to normal scene apply
          }
        }

        // Log each entity in the scene and check current states for switches
        if (entities != null) {
          // Get current states before applying scene
          final accessTokenForStates = await _getAccessToken();
          Map<String, dynamic> currentStatesMap = {};

          if (accessTokenForStates != null && accessTokenForStates.isNotEmpty) {
            try {
              final websocket = HomeAssistantWebSocket();
              final connected = await websocket.connect(accessTokenForStates);

              if (connected) {
                final statesResponse = await websocket.sendCommand(
                  'get_states',
                  {
                    'id': DateTime.now().millisecondsSinceEpoch,
                    'type': 'get_states',
                  },
                );

                if (statesResponse != null &&
                    statesResponse['success'] == true) {
                  final allStates =
                      statesResponse['result'] as List<dynamic>? ?? [];
                  for (var state in allStates) {
                    if (state is Map<String, dynamic>) {
                      final entityId = state['entity_id']?.toString();
                      if (entityId != null) {
                        currentStatesMap[entityId] = state;
                      }
                    }
                  }
                }

                websocket.disconnect();
              }
            } catch (e) {}
          }

          entities.forEach((entityId, targetState) {
            // Check if this is a switch entity
            if (entityId.startsWith('switch.')) {
              // Get current state
              final currentStateData = currentStatesMap[entityId];
              if (currentStateData != null) {
                final currentState =
                    currentStateData['state']?.toString().toLowerCase() ??
                    'unknown';
                if (currentState == targetState.toString().toLowerCase()) {
                } else {}
              } else {}
            }
          });
        }
      } else {}

      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        return {'error': 'No access token available'};
      }

      final baseUrl = _getBaseUrl();
      final url = Uri.parse('$baseUrl/api/services/scene/turn_on');

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final Map<String, dynamic> data = {'entity_id': 'scene.$sceneId'};

      if (transition != null) {
        data['transition'] = transition;
      }

      final response = await http
          .post(url, headers: headers, body: jsonEncode(data))
          .timeout(const Duration(seconds: 30));

      // After applying scene, check switch states and handle toggle behavior
      if (response.statusCode == 200) {
        await Future.delayed(const Duration(milliseconds: 500));
        try {
          final websocketAfter = HomeAssistantWebSocket();
          final connectedAfter = await websocketAfter.connect(accessToken);

          if (connectedAfter) {
            final statesResponseAfter = await websocketAfter
                .sendCommand('get_states', {
                  'id': DateTime.now().millisecondsSinceEpoch + 1000,
                  'type': 'get_states',
                });

            if (statesResponseAfter != null &&
                statesResponseAfter['success'] == true) {
              final allStatesAfter =
                  statesResponseAfter['result'] as List<dynamic>? ?? [];
              Map<String, dynamic> statesAfterMap = {};

              for (var state in allStatesAfter) {
                if (state is Map<String, dynamic>) {
                  final entityId = state['entity_id']?.toString();
                  if (entityId != null) {
                    statesAfterMap[entityId] = state;
                  }
                }
              }

              // Check switch states after scene apply
              // If scene config was available, check against target states
              if (sceneData != null && !sceneData.containsKey('error')) {
                final entities = sceneData['entities'] as Map<String, dynamic>?;
                if (entities != null) {
                  entities.forEach((entityId, targetState) {
                    if (entityId.startsWith('switch.')) {
                      final stateAfterData = statesAfterMap[entityId];
                      if (stateAfterData != null) {
                        final stateAfter =
                            stateAfterData['state']?.toString().toLowerCase() ??
                            'unknown';
                        if (stateAfter ==
                            targetState.toString().toLowerCase()) {
                        } else {}
                      } else {}
                    }
                  });
                }
              } else {
                // Scene config not available, check scene entity attributes for affected switches
                final sceneEntityData = statesAfterMap['scene.$sceneId'];
                if (sceneEntityData != null) {
                  final attributes =
                      sceneEntityData['attributes'] as Map<String, dynamic>?;
                  final entityIds = attributes?['entity_id'] as List<dynamic>?;

                  if (entityIds != null) {
                    for (var entityId in entityIds) {
                      final switchId = entityId.toString();
                      if (switchId.startsWith('switch.')) {
                        final stateAfterData = statesAfterMap[switchId];
                        if (stateAfterData != null) {
                          final stateAfter =
                              stateAfterData['state']
                                  ?.toString()
                                  .toLowerCase() ??
                              'unknown';
                          // Check if state changed - if not, this might be a toggle scenario
                          // where current state matches target state, so no change occurred
                        } else {}
                      }
                    }
                  }
                }
              }
            }

            websocketAfter.disconnect();
          }
        } catch (e) {}
      }

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);

        // Home Assistant API may return a List or Map
        if (decoded is List) {
          // Empty list or list response means success
          return {'success': true};
        } else if (decoded is Map<String, dynamic>) {
          return decoded;
        } else {
          // Unknown response type, but status is 200, so consider it success
          return {'success': true};
        }
      } else {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final errorMsg = decoded['message'] ?? 'Failed to activate scene';
          return {'error': errorMsg};
        } else {
          return {'error': 'Failed to activate scene'};
        }
      }
    } catch (e, stackTrace) {
      return {'error': 'Error activating scene: $e'};
    }
  }

  /// Apply a scene using WebSocket API
  ///
  /// [sceneId] - Scene identifier (without "scene." prefix)
  /// [transition] - Optional transition time in seconds (0-6553)
  /// Returns true if successful, false otherwise
  Future<bool> applyScene(String sceneId, {int? transition}) async {
    try {
      // First, verify the scene exists and has entities
      final sceneData = await getSceneFromServer(sceneId);
      if (sceneData == null || sceneData.containsKey('error')) {
        return false;
      }

      // Check if scene has entities
      final entities = sceneData['entities'] as Map<String, dynamic>?;
      if (entities == null || entities.isEmpty) {
        return false;
      }

      // Log each entity that will be applied
      entities.forEach((entityId, state) {});

      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        return false;
      }

      // Use WebSocket to apply scene
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) {
        return false;
      }

      // Try scene/apply WebSocket command first (preferred method per documentation)
      final entityId = 'scene.$sceneId';
      // Build scene/apply command payload as per documentation
      final commandPayload = <String, dynamic>{'entity_id': entityId};

      // Add transition if provided (0-6553 seconds per documentation)
      if (transition != null && transition >= 0 && transition <= 6553) {
        commandPayload['transition'] = transition;
      }
      // Try scene/apply command first (as per SCENE_APPLY_WEBSOCKET_API.md)
      Map<String, dynamic>? response = await websocket.sendCommand(
        'scene/apply',
        commandPayload,
      );
      // If scene/apply is not supported (unknown_command), fall back to call_service
      if (response != null &&
          response['success'] == false &&
          response['error'] != null &&
          response['error']['code'] == 'unknown_command') {
        // Fall back to call_service with scene.turn_on
        final serviceData = <String, dynamic>{'entity_id': entityId};

        if (transition != null && transition >= 0 && transition <= 6553) {
          serviceData['transition'] = transition;
        }

        response = await websocket.callService('scene', 'turn_on', serviceData);
      }

      // Wait a moment for the scene to actually apply (scene activation is async)
      await Future.delayed(const Duration(milliseconds: 500));

      websocket.disconnect();

      // Check if successful
      final success = response != null && response['success'] == true;
      if (success) {
        return true;
      } else {
        return false;
      }
    } catch (e, stackTrace) {
      return false;
    }
  }

  // ==================== Automation CRUD APIs ====================

  /// Create a new automation on the server
  ///
  /// [automationId] - Unique identifier for the automation
  /// [alias] - Display name for the automation
  /// [trigger] - List of trigger conditions
  /// [action] - List of actions to execute
  /// [condition] - Optional list of conditions that must be met
  /// [mode] - Execution mode ("single", "restart", "queued", "parallel")
  /// [description] - Optional description of what the automation does
  /// [initialState] - Optional initial state (true or false)
  Future<Map<String, dynamic>?> createAutomationOnServer(
    String automationId,
    String alias,
    List<Map<String, dynamic>> trigger,
    List<Map<String, dynamic>> action, {
    List<Map<String, dynamic>>? condition,
    String mode = 'single',
    String? description,
    bool? initialState,
  }) async {
    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        return {'error': 'No access token available'};
      }

      final baseUrl = _getBaseUrl();
      final url = Uri.parse(
        '$baseUrl/api/config/automation/config/$automationId',
      );

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final data = {
        'id': automationId,
        'alias': alias,
        'triggers': trigger, // API expects 'triggers' (plural)
        'actions': action.map((a) => _sanitizeAutomationAction(Map<String, dynamic>.from(a))).toList(),
        'mode': mode,
      };

      if (condition != null) {
        data['condition'] = condition;
      }
      if (description != null) {
        data['description'] = description;
      }
      if (initialState != null) {
        data['initial_state'] = initialState;
      }

      final body = jsonEncode(data);
      if (kDebugMode) {
        debugPrint('AutomateViewModel createAutomationOnServer payload: $body');
        final actions = data['actions'] as List?;
        if (actions != null) {
          for (var i = 0; i < actions.length; i++) {
            debugPrint('AutomateViewModel createAutomationOnServer actions[$i]: ${actions[i]}');
          }
        }
      }

      final response = await http
          .post(url, headers: headers, body: body)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        final errorData = jsonDecode(response.body);
        final errorMsg = errorData['message'] ?? 'Failed to create automation';
        if (kDebugMode) {
          debugPrint(
            'AutomateViewModel createAutomationOnServer API error: statusCode=${response.statusCode} '
            'body=${response.body} message=$errorMsg',
          );
        }
        return {'error': errorMsg};
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('AutomateViewModel createAutomationOnServer exception: $e');
        debugPrint('AutomateViewModel createAutomationOnServer stackTrace: $stackTrace');
      }
      return {'error': 'Error creating automation: $e'};
    }
  }

  /// Get an automation by ID from the server
  Future<Map<String, dynamic>?> getAutomationFromServer(
    String automationId,
  ) async {
    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        return {'error': 'No access token available'};
      }

      final baseUrl = _getBaseUrl();
      final url = Uri.parse(
        '$baseUrl/api/config/automation/config/$automationId',
      );

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 404) {
        return null; // Automation not found
      } else {
        final errorData = jsonDecode(response.body);
        return {'error': errorData['message'] ?? 'Failed to get automation'};
      }
    } catch (e) {
      return {'error': 'Error getting automation: $e'};
    }
  }

  /// Sanitize a single automation action so the API accepts it.
  /// Device actions: ensure platform, coerce types, only keep whitelisted keys.
  /// Other actions: coerce type to string.
  static Map<String, dynamic> _sanitizeAutomationAction(Map<String, dynamic> a) {
    final hasDeviceId = a.containsKey('device_id') && a['device_id'] != null && a['device_id'].toString().isNotEmpty;
    final hasDomain = a.containsKey('domain') && a['domain'] != null;
    final hasType = a.containsKey('type') && a['type'] != null;
    if (hasDeviceId && hasDomain && hasType) {
      // Device action: only whitelisted keys, correct types
      final out = <String, dynamic>{};
      // out['platform'] = (a['platform']?.toString().trim().isNotEmpty == true) ? a['platform'].toString().trim() : 'device';
      out['device_id'] = a['device_id'].toString();
      out['domain'] = a['domain'].toString().trim();
      out['type'] = a['type'].toString().trim();
      if (a.containsKey('entity_id') && a['entity_id'] != null && a['entity_id'].toString().isNotEmpty) {
        out['entity_id'] = a['entity_id'].toString();
      }
      if (a.containsKey('endpoint')) {
        final v = a['endpoint'];
        out['endpoint'] = v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '') ?? 0);
      }
      if (a.containsKey('parameter')) {
        final v = a['parameter'];
        out['parameter'] = v is num ? v.toInt() : (int.tryParse(v?.toString() ?? '') ?? 0);
      }
      if (a.containsKey('bitmask')) {
        final v = a['bitmask'];
        if (v != null) {
        out['bitmask'] = v is num ? v.toInt() : (int.tryParse(v.toString()) ?? 0);
        }else{
          out['bitmask'] = null;
        }
      }
      if (a.containsKey('subtype') && a['subtype'] != null && a['subtype'].toString().trim().isNotEmpty) {
        out['subtype'] = a['subtype'].toString().trim();
      }
      if (a.containsKey('value') && a['value'] != null) {
        final v = a['value'];
        final numVal = v is num ? v : (int.tryParse(v.toString()) ?? double.tryParse(v.toString()));
        if (numVal != null) out['value'] = numVal;
      }
      if (a.containsKey('code_slot') && a['code_slot'] != null && a['code_slot'].toString().isNotEmpty) {
        out['code_slot'] = a['code_slot'].toString();
      }
      if (a.containsKey('usercode') && a['usercode'] != null && a['usercode'].toString().isNotEmpty) {
        out['usercode'] = a['usercode'].toString();
      }
      return out;
    }
    // Non-device action: coerce type to string, pass through
    final map = Map<String, dynamic>.from(a);
    if (map.containsKey('type') && map['type'] != null) {
      map['type'] = map['type'].toString().trim();
    }
    return map;
  }

  /// Update an existing automation on the server
  Future<Map<String, dynamic>?> updateAutomationOnServer(
    String automationId, {
    String? alias,
    List<Map<String, dynamic>>? trigger,
    List<Map<String, dynamic>>? action,
    List<Map<String, dynamic>>? condition,
    String? mode,
    String? description,
    bool? initialState,
  }) async {
    try {
      // First get current automation
      final current = await getAutomationFromServer(automationId);
      if (current == null || current.containsKey('error')) {
        return {'error': 'Automation not found'};
      }

      // Merge updates
      if (alias != null) {
        current['alias'] = alias;
      }
      if (trigger != null) {
        current['triggers'] = trigger; // API expects 'triggers' (plural)
      }
      if (action != null) {
        // Sanitize actions so API accepts them: device actions need platform + correct types; only whitelisted keys
        final sanitized = <Map<String, dynamic>>[];
        for (final a in action) {
          sanitized.add(_sanitizeAutomationAction(Map<String, dynamic>.from(a)));
        }
        current['actions'] = sanitized; // API expects 'actions' (plural)
      }
      if (condition != null) {
        current['condition'] = condition;
      }
      if (mode != null) {
        current['mode'] = mode;
      }
      if (description != null) {
        current['description'] = description;
      }
      if (initialState != null) {
        current['initial_state'] = initialState;
      }

      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        return {'error': 'No access token available'};
      }

      final baseUrl = _getBaseUrl();
      final url = Uri.parse(
        '$baseUrl/api/config/automation/config/$automationId',
      );

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final body = jsonEncode(current);
      if (kDebugMode) {
        debugPrint('AutomateViewModel updateAutomationOnServer payload: $body');
        final actions = current['actions'] as List?;
        if (actions != null) {
          for (var i = 0; i < actions.length; i++) {
            debugPrint('AutomateViewModel updateAutomationOnServer actions[$i]: ${actions[i]}');
          }
        }
      }

      final response = await http
          .post(url, headers: headers, body: body)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        final errorData = jsonDecode(response.body);
        final errorMsg = errorData['message'] ?? 'Failed to update automation';
        if (kDebugMode) {
          debugPrint(
            'AutomateViewModel updateAutomationOnServer API error: statusCode=${response.statusCode} '
            'body=${response.body} message=$errorMsg',
          );
        }
        return {'error': errorMsg};
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('AutomateViewModel updateAutomationOnServer exception: $e');
        debugPrint('AutomateViewModel updateAutomationOnServer stackTrace: $stackTrace');
      }
      return {'error': 'Error updating automation: $e'};
    }
  }

  /// Delete an automation from the server
  Future<bool> deleteAutomationFromServer(String automationId) async {
    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        return false;
      }

      final baseUrl = _getBaseUrl();
      final url = Uri.parse(
        '$baseUrl/api/config/automation/config/$automationId',
      );

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final response = await http
          .delete(url, headers: headers)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return true;
      } else {
        return false; // Automation not found or error
      }
    } catch (e, stackTrace) {
      return false;
    }
  }

  // ==================== Fetch All Scenes and Automations ====================

  /// Fetch all scenes from Home Assistant
  Future<void> fetchScenes() async {
    try {
      _isLoadingScenes = true;
      _scenesError = null;
      notifyListeners();
    } catch (e) {
      return;
    }

    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        _scenesError = 'No access token available';
        _isLoadingScenes = false;
        try {
          notifyListeners();
        } catch (e) {
          // Error calling notifyListeners
        }
        return;
      }

      // Use WebSocket get_states command to fetch scenes
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) {
        _scenesError = 'Failed to connect to WebSocket';
        _isLoadingScenes = false;
        try {
          notifyListeners();
        } catch (e) {
          // Error calling notifyListeners
        }
        return;
      }

      // Get all entity states using WebSocket
      final statesResponse = await websocket.sendCommand('get_states', {
        'id': DateTime.now().millisecondsSinceEpoch,
        'type': 'get_states',
      });

      websocket.disconnect();

      if (statesResponse != null && statesResponse['success'] == true) {
        final List<dynamic> states =
            statesResponse['result'] as List<dynamic>? ?? [];

        // Filter for scene entities (entity_id starts with "scene.")
        final sceneStates = states.where((state) {
          if (state is! Map<String, dynamic>) return false;
          final entityId = state['entity_id']?.toString() ?? '';
          return entityId.startsWith('scene.');
        }).toList();

        // Convert to Scene objects
        _scenes.clear();
        for (var sceneState in sceneStates) {
          if (sceneState is! Map<String, dynamic>) continue;

          final entityId = sceneState['entity_id']?.toString() ?? '';
          final sceneId = entityId.replaceFirst('scene.', '');
          final attributes =
              sceneState['attributes'] as Map<String, dynamic>? ?? {};
          final friendlyName =
              attributes['friendly_name']?.toString() ?? sceneId;
          final id = attributes['id']?.toString() ?? sceneId;
          final icon = attributes['icon']?.toString();

          // Get timestamps from scene state
          // Scene state value is the last activation timestamp (ISO string) or null
          DateTime? createdAt;
          DateTime? updatedAt;
          DateTime? lastActivated;

          // Parse last activation timestamp from state (scene.state is ISO timestamp or null)
          final stateValue = sceneState['state'];
          if (stateValue != null && stateValue.toString() != 'null') {
            try {
              lastActivated = DateTime.parse(stateValue.toString());
            } catch (e) {
              // Ignore parse errors
            }
          }

          // Use last_changed as created_at (when scene was created)
          if (sceneState.containsKey('last_changed')) {
            try {
              createdAt = DateTime.parse(sceneState['last_changed'].toString());
            } catch (e) {
              // Ignore parse errors
            }
          }

          // Use last_updated as updated_at
          if (sceneState.containsKey('last_updated')) {
            try {
              updatedAt = DateTime.parse(sceneState['last_updated'].toString());
            } catch (e) {
              // Ignore parse errors
            }
          }

          // If no last_changed, use current time as fallback
          createdAt ??= DateTime.now();

          _scenes.add(
            Scene(
              id: id,
              sceneId: sceneId,
              name: friendlyName,
              description: attributes['description']?.toString(),
              iconPath: icon,
              createdAt: createdAt,
              updatedAt: updatedAt ?? lastActivated,
            ),
          );
        }

        // Sort by creation date (newest first)
        _scenes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      } else {
        final errorMessage =
            statesResponse?['error']?.toString() ??
            statesResponse?['message']?.toString() ??
            'Failed to fetch scenes';
        _scenesError = errorMessage;
      }

      _isLoadingScenes = false;
      try {
        notifyListeners();
      } catch (e) {
        // Error calling notifyListeners
      }
    } catch (e) {
      _scenesError = 'Error fetching scenes: $e';
      _isLoadingScenes = false;
      try {
        notifyListeners();
      } catch (notifyError) {
        // Error calling notifyListeners
      }
    }
  }

  /// Fetch all automations from Home Assistant
  Future<void> fetchAutomations() async {
    _isLoadingAutomations = true;
    _automationsError = null;
    notifyListeners();

    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        _automationsError = 'No access token available';
        _isLoadingAutomations = false;
        notifyListeners();
        return;
      }

      final baseUrl = _getBaseUrl();
      final url = Uri.parse('$baseUrl/api/states');

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final response = await http
          .get(url, headers: headers)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final List<dynamic> states = jsonDecode(response.body);

        // Filter for automation entities (entity_id starts with "automation.")
        final automationStates = states.where((state) {
          final entityId = state['entity_id']?.toString() ?? '';
          return entityId.startsWith('automation.');
        }).toList();

        // Convert to Automation objects
        _automations.clear();
        for (var automationState in automationStates) {
          if (automationState is! Map<String, dynamic>) continue;

          final entityId = automationState['entity_id']?.toString() ?? '';
          final automationId = entityId.replaceFirst('automation.', '');
          final attributes =
              automationState['attributes'] as Map<String, dynamic>? ?? {};
          final friendlyName =
              attributes['friendly_name']?.toString() ?? automationId;
          // Use id from attributes if available (same as scenes), otherwise use automationId
          final id = attributes['id']?.toString() ?? automationId;
          final icon = attributes['icon']?.toString();
          final state = automationState['state']?.toString() ?? 'unknown';
          final isEnabled = state == 'on';

          // Try to get created/updated dates from attributes or use current time
          DateTime? createdAt;
          DateTime? updatedAt;

          if (attributes.containsKey('created_at')) {
            try {
              createdAt = DateTime.parse(attributes['created_at'].toString());
            } catch (e) {
              // Ignore parse errors
            }
          }

          if (attributes.containsKey('updated_at')) {
            try {
              updatedAt = DateTime.parse(attributes['updated_at'].toString());
            } catch (e) {
              // Ignore parse errors
            }
          }

          _automations.add(
            Automation(
              id: id, // Use id from attributes if available
              name: friendlyName,
              description: attributes['description']?.toString(),
              iconPath: icon,
              createdAt: createdAt ?? DateTime.now(),
              updatedAt: updatedAt,
              isEnabled: isEnabled,
            ),
          );
        }

        // Sort by creation date (newest first)
        _automations.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        _isLoadingAutomations = false;
        notifyListeners();
      } else {
        _automationsError =
            'Failed to fetch automations: ${response.statusCode}';
        _isLoadingAutomations = false;
        notifyListeners();
      }
    } catch (e) {
      _automationsError = 'Error fetching automations: $e';
      _isLoadingAutomations = false;
      notifyListeners();
    }
  }

  /// Refresh both scenes and automations
  Future<void> refreshAll() async {
    await Future.wait([fetchScenes(), fetchAutomations()]);
  }
}

import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/discovered_server.dart';
import '../services/areas_service.dart';
import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import 'login_viewmodel.dart';

class DashboardViewModel extends ChangeNotifier {
  int _selectedBottomNavIndex = 2; // Home is selected by default
  bool _isMediaPlaying = false;
  double _mediaProgress = 0.3; // 30% progress

  // Disposed flag to prevent using ViewModel after disposal
  bool _disposed = false;
  bool _notifyScheduled = false;
  int _notifyDeferredCount = 0;

  @override
  void notifyListeners() {
    if (_disposed) return;

    // WebSocket/network callbacks may arrive during the render pipeline (including semantics).
    // Notifying listeners during those phases can trigger "needs layout" / "never laid out"
    // assertions in debug mode. Defer the notification to the next frame when needed.
    final phase = SchedulerBinding.instance.schedulerPhase;
    final shouldDefer = phase == SchedulerPhase.transientCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks ||
        phase == SchedulerPhase.persistentCallbacks;

    if (shouldDefer) {
      if (_notifyScheduled) return;
      _notifyScheduled = true;
      _notifyDeferredCount++;
      if (kDebugMode &&
          (_notifyDeferredCount <= 5 || _notifyDeferredCount % 50 == 0)) {
        developer.log(
          'notifyListeners deferred (phase=$phase)',
          name: 'dashboard_vm',
          error: null,
          stackTrace: _notifyDeferredCount <= 3 ? StackTrace.current : null,
          time: DateTime.now(),
        );
      }
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _notifyScheduled = false;
        if (_disposed) return;
        super.notifyListeners();
      });
      return;
    }

    super.notifyListeners();
  }

  void _notifyListenersSafely() {
    if (_disposed) return;

    // WebSocket callbacks can arrive during the render pipeline (including semantics flush).
    // Calling notifyListeners() during those phases can trigger "needs layout" assertions
    // in debug mode. Defer the notification to the next frame in those cases.
    final phase = SchedulerBinding.instance.schedulerPhase;
    final shouldDefer = phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.transientCallbacks;

    if (shouldDefer) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (_disposed) return;
        notifyListeners();
      });
      return;
    }

    notifyListeners();
  }

  static const List<String> fanModeTexts = [
    'Fan Off',
    'Auto Low',
    'Auto High',
    'On High',
    'On Low',
  ];

  static const List<String> modeTexts = [
    'Auto',
    'Heat/Cool',
    'Heat',
    'Cool',
    'Dry',
    'Fan Only',
  ];

  static const List<String> opModeTexts = ['Eco', 'Away', 'Home'];

  static const List<String> swingModeTexts = [
    'Auto',
    'Mode 1',
    'Mode 2',
    'Mode 3',
    'Off',
  ];

  // SVG file paths for fan modes
  static const List<String> fanModeSvgPaths = [
    'assets/images/fan_mode_off.svg',
    'assets/images/fan_mode_auto_low.svg',
    'assets/images/fan_mode_auto_high.svg',
    'assets/images/fan_mode_on_high.svg',
    'assets/images/fan_mode_on_low.svg',
  ];

  // SVG file paths for modes
  static const List<String> modeSvgPaths = [
    'assets/images/mode_auto.svg',
    'assets/images/mode_heat_cool.svg',
    'assets/images/mode_heat.svg',
    'assets/images/mode_ac.svg',
    'assets/images/mode_cool_dry.svg',
    'assets/images/mode_fan.svg',
  ];

  // SVG file paths for operation modes
  static const List<String> opModeSvgPaths = [
    'assets/images/opmode_eco.svg',
    'assets/images/opmode_away.svg',
    'assets/images/opmode_gite.svg',
  ];

  // SVG file paths for swing modes
  static const List<String> swingModeSvgPaths = [
    'assets/images/swingmode_on.svg',
    'assets/images/swingmode_1.svg',
    'assets/images/swingmode_2.svg',
    'assets/images/swingmode_3.svg',
    'assets/images/swingmode_off.svg',
  ];

  // WebSocket related properties
  HomeAssistantWebSocket? _websocket;
  bool _isWebSocketConnected = false;
  String? _connectionError;

  // Entity related properties
  List<Map<String, dynamic>> _entities = [];
  List<Map<String, dynamic>> _entityStates = [];
  bool _isLoadingEntities = false;
  String? _entityError;

  // States related properties
  bool _isLoadingStates = false;
  String? _statesError;
  int? _entitySubscriptionId;
  int? _stateChangedSubscriptionId;

  // Device related properties
  List<Map<String, dynamic>> _devices = [];
  Map<String, List<Map<String, dynamic>>> _devicesByArea = {};
  bool _isLoadingDevices = false;
  String? _devicesError;

  // Integration related properties
  List<Map<String, dynamic>> _integrations = [];
  bool _isLoadingIntegrations = false;
  String? _integrationsError;

  // Session expired flag
  bool _sessionExpired = false;

  // Current indices for rotating through SVG paths
  int _currentModeIndex = 0;
  int _currentFanModeIndex = 0;
  int _currentOpModeIndex = 0;
  int _currentSwingModeIndex = 0;

  int get currentModeIndex => _currentModeIndex;
  int get currentFanModeIndex => _currentFanModeIndex;
  int get currentOpModeIndex => _currentOpModeIndex;
  int get currentSwingModeIndex => _currentSwingModeIndex;

  void rotateMode() {
    _currentModeIndex = (_currentModeIndex + 1) % modeSvgPaths.length;
    _notifyListenersSafely();
  }

  void rotateFanMode() {
    _currentFanModeIndex = (_currentFanModeIndex + 1) % fanModeSvgPaths.length;
    _notifyListenersSafely();
  }

  void rotateOpMode() {
    _currentOpModeIndex = (_currentOpModeIndex + 1) % opModeSvgPaths.length;
    _notifyListenersSafely();
  }

  void rotateSwingMode() {
    _currentSwingModeIndex =
        (_currentSwingModeIndex + 1) % swingModeSvgPaths.length;
    _notifyListenersSafely();
  }

  int get selectedBottomNavIndex => _selectedBottomNavIndex;
  bool get isMediaPlaying => _isMediaPlaying;
  double get mediaProgress => _mediaProgress;
  bool get isWebSocketConnected => _isWebSocketConnected;
  String? get connectionError => _connectionError;
  List<Map<String, dynamic>> get entities => _entities;
  List<Map<String, dynamic>> get entityStates => _entityStates;
  bool get isLoadingEntities => _isLoadingEntities;
  String? get entityError => _entityError;
  bool get isLoadingStates => _isLoadingStates;
  String? get statesError => _statesError;
  List<Map<String, dynamic>> get devices => _devices;
  Map<String, List<Map<String, dynamic>>> get devicesByArea => _devicesByArea;
  bool get isLoadingDevices => _isLoadingDevices;
  String? get devicesError => _devicesError;
  bool get sessionExpired => _sessionExpired;

  // Integration getters
  List<Map<String, dynamic>> get integrations => _integrations;
  bool get isLoadingIntegrations => _isLoadingIntegrations;
  String? get integrationsError => _integrationsError;

  void setBottomNavIndex(int index) {
    _selectedBottomNavIndex = index;
    _notifyListenersSafely();
  }

  void toggleMediaPlayPause() {
    _isMediaPlaying = !_isMediaPlaying;
    _notifyListenersSafely();
  }

  void setMediaProgress(double progress) {
    _mediaProgress = progress;
    _notifyListenersSafely();
  }

  void skipToNext() {
    // Simulate skipping to next track
    _mediaProgress = 0.0;
    _notifyListenersSafely();
  }

  void skipToPrevious() {
    // Simulate skipping to previous track
    _mediaProgress = 0.0;
    _notifyListenersSafely();
  }

  // WebSocket connection methods
  Future<void> initializeWebSocketConnection() async {
    // Check if ViewModel is disposed before proceeding
    if (_disposed) {
      return;
    }

    try {
      // If already connected, verify the connection is still alive
      if (_isWebSocketConnected && _websocket != null) {
        // Check if WebSocket channel is still open
        final channel = _websocket!.getChannel();
        if (channel != null) {
          return;
        } else {
          _isWebSocketConnected = false;
          _websocket = null;
        }
      }

      // If WebSocket exists but is disconnected, clean it up first
      if (_websocket != null && !_isWebSocketConnected) {
        _websocket!.disconnect();
        _websocket = null;
      }

      final serverManager = ServerManager();
      final selectedServer = serverManager.selectedServer;

      if (selectedServer == null) {
        if (_disposed) return;
        _connectionError = 'No server selected';
        notifyListeners();
        return;
      }

      // Get access token from SharedPreferences
      final accessToken = await _getAccessToken(selectedServer);
      if (_disposed) return;

      if (accessToken == null || accessToken.isEmpty) {
        _connectionError = 'No access token found. Please log in again.';
        notifyListeners();
        return;
      }

      // Initialize WebSocket connection
      _websocket = HomeAssistantWebSocket();
      _connectionError = null;
      notifyListeners();

      // Check and refresh token before connecting
      final tokenValid = await _checkAndRefreshToken();
      if (!tokenValid) {
        if (_disposed) return;
        _connectionError = 'Authentication failed. Please log in again.';
        notifyListeners();
        return;
      }

      // Get refreshed access token
      final refreshedAccessToken = await _getAccessToken(selectedServer);
      if (refreshedAccessToken == null || refreshedAccessToken.isEmpty) {
        if (_disposed) return;
        _connectionError = 'No access token found. Please log in again.';
        notifyListeners();
        return;
      }

      final connected = await _websocket!.connect(refreshedAccessToken);

      if (_disposed) return; // Check again after async operation

      if (connected) {
        _isWebSocketConnected = true;
        _connectionError = null;

        // Fetch entities and states separately after successful connection
        await _fetchAllEntities();
        if (_disposed) return;

        await _fetchAllStates();
        if (_disposed) return;

        // Fetch areas from Home Assistant
        await _fetchAreas(refreshedAccessToken);
        if (_disposed) return;

        // After areas are fetched, fetch devices for all areas
        await fetchDevicesForAllAreas();
        if (_disposed) return;

        // Subscribe to entity state changes for real-time updates AFTER initial data is loaded
        // Reset subscription ID to ensure fresh subscription
        _entitySubscriptionId = null;
        await _subscribeToEntityStates();
      } else {
        _isWebSocketConnected = false;
        _connectionError = 'Failed to connect to WebSocket';
      }

      if (!_disposed) notifyListeners();
    } catch (e) {
      if (_disposed) return;
      _isWebSocketConnected = false;
      _connectionError = 'WebSocket connection error: $e';
      notifyListeners();
    }
  }

  Future<String?> _getAccessToken(DiscoveredServer server) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serverKey = _getServerKey(server);
      return prefs.getString('${serverKey}_access_token');
    } catch (e) {
      return null;
    }
  }

  String _getServerKey(DiscoveredServer server) {
    return '${server.ipAddress}_${server.port ?? 8123}';
  }

  void disconnectWebSocket() {
    if (_websocket != null) {
      _websocket!.disconnect();
      _websocket = null;
      _isWebSocketConnected = false;
      _connectionError = null;
      notifyListeners();
    }
  }

  // Send WebSocket command
  Future<Map<String, dynamic>?> sendWebSocketCommand(
    String type,
    Map<String, dynamic> data,
  ) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return null;
    }

    try {
      final response = await _websocket!.sendCommand(type, data);

      // Check if response indicates authentication error
      if (response != null && response['type'] == 'auth_invalid') {
        // Token is invalid, try to refresh and retry
        final tokenValid = await _checkAndRefreshToken();
        if (tokenValid) {
          // Reconnect with new token
          final serverManager = ServerManager();
          final selectedServer = serverManager.selectedServer;
          if (selectedServer != null) {
            final refreshedAccessToken = await _getAccessToken(selectedServer);
            if (refreshedAccessToken != null &&
                refreshedAccessToken.isNotEmpty) {
              // Disconnect and reconnect with new token
              _websocket!.disconnect();
              _websocket = HomeAssistantWebSocket();
              final reconnected = await _websocket!.connect(
                refreshedAccessToken,
              );
              if (reconnected) {
                _isWebSocketConnected = true;
                // Retry the command with new connection
                return await _websocket!.sendCommand(type, data);
              }
            }
          }
        }
        return null;
      }

      return response;
    } catch (e) {
      return null;
    }
  }

  // Fetch all entities and their states from Home Assistant
  Future<void> _fetchAllEntities() async {
    if (_websocket == null || !_isWebSocketConnected) {
      return;
    }

    try {
      _isLoadingEntities = true;
      _entityError = null;
      _notifyListenersSafely();

      // Get entity registry list
      final entityResponse = await sendWebSocketCommand(
        'config/entity_registry/list',
        {},
      );

      if (entityResponse != null && entityResponse['success'] == true) {
        final entities = entityResponse['result'] as List<dynamic>?;
        if (entities != null) {
          _entities = entities.cast<Map<String, dynamic>>();
        } else {
          _entityError = 'No entities found in response';
        }
      } else {
        _entityError =
            'Failed to fetch entities: ${entityResponse?['error'] ?? 'Unknown error'}';
      }
    } catch (e) {
      _entityError = 'Error fetching entities: $e';
    } finally {
      _isLoadingEntities = false;
      _notifyListenersSafely();
    }
  }

  // Fetch all states separately using the new payload format
  Future<void> _fetchAllStates() async {
    if (_websocket == null || !_isWebSocketConnected) {
      return;
    }

    try {
      _isLoadingStates = true;
      _statesError = null;
      _notifyListenersSafely();

      // Get current entity states using the new payload format
      final statesResponse = await sendWebSocketCommand('get_states', {
        'id': 2,
        'type': 'get_states',
      });

      if (statesResponse != null && statesResponse['success'] == true) {
        final states = statesResponse['result'] as List<dynamic>?;
        if (states != null) {
          _entityStates = states.cast<Map<String, dynamic>>();
          
          // Log media player states
          final mediaPlayerStates = _entityStates.where((state) {
            final entityId = state['entity_id']?.toString() ?? '';
            return entityId.startsWith('media_player.');
          }).toList();
          for (final state in mediaPlayerStates) {
            final entityId = state['entity_id']?.toString() ?? '';
            final currentState = state['state']?.toString() ?? '';
            final attributes = state['attributes'] as Map<String, dynamic>? ?? {};
            final mediaTitle = attributes['media_title']?.toString() ?? '';
            final appName = attributes['app_name']?.toString() ?? '';
          }
          
          // Force notify listeners to update UI with new states
          _notifyListenersSafely();
        } else {
          _statesError = 'No states found in response';
        }
      } else {
        _statesError =
            'Failed to fetch states: ${statesResponse?['error'] ?? 'Unknown error'}';
      }
    } catch (e) {
      _statesError = 'Error fetching states: $e';
    } finally {
      _isLoadingStates = false;
      _notifyListenersSafely();
    }
  }

  // Subscribe to entity state changes for real-time updates
  // Following frontend approach: uses subscribe_entities WebSocket command
  // This subscribes to all entity state changes, including media player and climate (thermostat) updates
  // When thermostat state changes from web or other sources, the UI will automatically update
  Future<void> _subscribeToEntityStates() async {
    if (_websocket == null || !_isWebSocketConnected) {
      return;
    }

    try {
      // Set subscription ID BEFORE subscribing so events can be processed immediately
      // The subscription ID in events matches the ID we send in the request
      _entitySubscriptionId = 3;

      // Set up callback to handle entity state updates BEFORE subscribing
      // This ensures we don't miss any events
      _websocket!.setEntityStateUpdateCallback((eventData) {
        _handleEntityStateUpdate(eventData);
      });

        // Subscribe to entity states using subscribe_entities command
        // This is the same approach used by the frontend's subscribeEntities function
        // Format: { "id": message_id, "type": "subscribe_entities" }
        // Note: subscribe_entities without entity_ids subscribes to ALL entities
        final subscribeResponse = await sendWebSocketCommand(
          'subscribe_entities',
          {'id': 3, 'type': 'subscribe_entities'},
        );

      if (subscribeResponse != null && subscribeResponse['success'] == true) {
        // Subscription successful - entity state updates will come through the callback
        // The initial state event will come through the callback as a separate event
        // The response just confirms the subscription was successful
        // Note: The subscription ID in events should match the request ID (3)
        // but sometimes the response might have a different ID - use the request ID
        
        // Also subscribe to state_changed events as a backup method
        // This ensures we catch all entity state changes
        _stateChangedSubscriptionId = 4;
        final stateChangedResponse = await sendWebSocketCommand(
          'subscribe_events',
          {'id': 4, 'type': 'subscribe_events', 'event_type': 'state_changed'},
        );
        
        if (stateChangedResponse == null || stateChangedResponse['success'] != true) {
          _stateChangedSubscriptionId = null;
        }
      } else {
        // Subscription failed - reset subscription ID
        _entitySubscriptionId = null;
      }
    } catch (e) {
      // Error subscribing - reset subscription ID
      _entitySubscriptionId = null;
    }
  }

  // Handle entity state update events
  void _handleEntityStateUpdate(Map<String, dynamic> eventData) {
    try {
      // The event structure from subscribe_entities has 'a' (attributes) at the top level
      // Format: {"id": subscription_id, "type": "event", "a": {entity_id: {s: state, a: attrs, ...}}}
      Map<String, dynamic>? stateUpdates;

      // Check if this is the subscription ID we're listening to
      // Note: The event ID might match the subscription request ID (3) or the response ID
      // For subscribe_entities, events come with the subscription ID
      final eventId = eventData['id'];
      
      // Accept entity state events if:
      // 1. We have a subscription active AND
      // 2. Either the event ID matches our subscription ID OR we have entity state data ('a' key)
      // This ensures we process all entity state updates even if ID matching is slightly off
      // Note: Some events may have different IDs but still contain entity state updates
      if (_entitySubscriptionId != null) {
        // Check if this event has entity state data (either at top level or nested)
        final hasEntityData = eventData.containsKey('a') || 
            (eventData.containsKey('event') && 
             eventData['event'] is Map && 
             (eventData['event'] as Map).containsKey('a'));
        
        if (eventId != null && eventId != _entitySubscriptionId) {
          // If event has entity state data, accept it anyway (might be from our subscription with different ID)
          if (!hasEntityData) {
            // No entity state data and ID doesn't match - skip this event (likely a different subscription)
            return;
          }
        }
      } else {
        // No subscription active - skip this event
        return;
      }

      if (eventData.containsKey('a') && eventData['a'] is Map) {
        stateUpdates = eventData['a'] as Map<String, dynamic>;
      } else if (eventData.containsKey('event') &&
          eventData['event'] is Map &&
          (eventData['event'] as Map).containsKey('a')) {
        final event = eventData['event'] as Map<String, dynamic>;
        stateUpdates = event['a'] as Map<String, dynamic>?;
      }

      if (stateUpdates != null) {
        bool hasUpdates = false;
        bool isInitialLoad = _entityStates.isEmpty;

        // If this is the initial load and we have many states, replace the list
        if (isInitialLoad && stateUpdates.length > 10) {
          _entityStates.clear();
          for (final entry in stateUpdates.entries) {
            final entityId = entry.key;
            final updateData = entry.value;

            if (updateData is Map<String, dynamic>) {
              final newState = <String, dynamic>{
                'entity_id': entityId,
                'state': updateData['s'] ?? '',
                'attributes': updateData['a'] ?? {},
                'context': updateData['c'],
                'last_changed': updateData['lc'],
              };
              _entityStates.add(newState);
            }
          }
          hasUpdates = true;
        } else {
          // Update entity states with the new values (incremental updates)
          for (final entry in stateUpdates.entries) {
            final entityId = entry.key;
            final updateData = entry.value;

            if (updateData is Map<String, dynamic>) {
              // Find existing state or create new one
              final existingIndex = _entityStates.indexWhere(
                (state) => state['entity_id']?.toString() == entityId,
              );

              if (existingIndex >= 0) {
                // Update existing state
                final existingState = _entityStates[existingIndex];

                // Merge the update (incremental updates only send changed fields)
                if (updateData.containsKey('s')) {
                  existingState['state'] = updateData['s'];
                  hasUpdates = true;
                }
                if (updateData.containsKey('a')) {
                  // Merge attributes
                  final newAttrs = updateData['a'] as Map<String, dynamic>?;
                  if (newAttrs != null) {
                    final currentAttrs =
                        existingState['attributes'] as Map<String, dynamic>? ??
                        {};
                    existingState['attributes'] = {
                      ...currentAttrs,
                      ...newAttrs,
                    };
                    hasUpdates = true;
                  }
                }
                if (updateData.containsKey('c')) {
                  existingState['context'] = updateData['c'];
                }
                if (updateData.containsKey('lc')) {
                  existingState['last_changed'] = updateData['lc'];
                }
              } else {
                // New entity state - construct from update
                final newState = <String, dynamic>{
                  'entity_id': entityId,
                  'state': updateData['s'] ?? '',
                  'attributes': updateData['a'] ?? {},
                  'context': updateData['c'],
                  'last_changed': updateData['lc'],
                };
                _entityStates.add(newState);
                hasUpdates = true;
              }
            }
          }
        }

        // Always notify listeners when we receive state updates (even if values appear unchanged)
        // This ensures UI stays in sync with backend, especially for media player and climate updates
        if (stateUpdates.isNotEmpty) {
          // Check if any media player states were updated for logging/debugging
          final mediaPlayerUpdates = stateUpdates.keys.where((key) => 
            key.toString().startsWith('media_player.')
          ).toList();
          
          // Force notify listeners to update UI with latest entity states
          // This is critical for media player and climate controls to reflect current state
          // The Consumer<DashboardViewModel> in the thermostat widget will rebuild automatically
          // When notifyListeners() is called, the _buildThermostatSection() will be called again,
          // which will call viewModel.getEntityState(climateEntityId) to get the updated state
          // and the widget will display the latest thermostat values
          _notifyListenersSafely();
        }
      }
    } catch (e) {
      // Error handling entity state update
    }
  }

  // Refresh entities manually
  Future<void> refreshEntities() async {
    await _fetchAllEntities();
  }

  // Refresh states manually
  Future<void> refreshStates() async {
    // Ensure WebSocket is connected before fetching states
    if (_websocket == null || !_isWebSocketConnected) {
      await initializeWebSocketConnection();
      if (_websocket == null || !_isWebSocketConnected) {
        return;
      }
    }

    await _fetchAllStates();
    // Re-subscribe to entity state changes to ensure real-time updates continue
    if (_websocket != null && _isWebSocketConnected) {
      await _subscribeToEntityStates();
    }
  }

  // Get climate entities (thermostats)
  List<Map<String, dynamic>> getClimateEntities() {
    return _entities.where((entity) {
      final entityId = entity['entity_id']?.toString().toLowerCase() ?? '';
      return entityId.contains('climate');
    }).toList();
  }

  // Get YH-specific entities
  List<Map<String, dynamic>> getYHEntities() {
    return _entities.where((entity) {
      final entityId = entity['entity_id']?.toString().toLowerCase() ?? '';
      final name = entity['name']?.toString().toLowerCase() ?? '';
      return entityId.contains('yh') ||
          name.contains('yh') ||
          entityId.contains('thermostat') ||
          name.contains('thermostat');
    }).toList();
  }

  // Check specifically for YH Thermostat in states
  List<Map<String, dynamic>> getYHThermostatStates() {
    return _entityStates.where((state) {
      final entityId = state['entity_id']?.toString().toLowerCase() ?? '';
      final entityName =
          state['attributes']?['friendly_name']?.toString().toLowerCase() ?? '';

      // Check for YH Thermostat specifically
      return (entityId.contains('yh') && entityId.contains('thermostat')) ||
          (entityName.contains('yh') && entityName.contains('thermostat')) ||
          entityId.contains('yh_thermostat') ||
          entityName.contains('yh thermostat');
    }).toList();
  }

  // Get all YH Thermostat information including entity and state
  List<Map<String, dynamic>> getYHThermostatInfo() {
    final yhThermostatStates = getYHThermostatStates();
    return yhThermostatStates.map((state) {
      final entityId = state['entity_id'];
      final entity = _entities.firstWhere(
        (e) => e['entity_id'] == entityId,
        orElse: () => <String, dynamic>{},
      );

      return {
        'entity': entity,
        'state': state,
        'entity_id': entityId,
        'friendly_name': state['attributes']?['friendly_name'],
        'current_temp': state['attributes']?['current_temperature'],
        'target_temp': state['attributes']?['temperature'],
        'hvac_mode': state['state'],
        'hvac_modes': state['attributes']?['hvac_modes'],
        'is_yh_thermostat': true,
      };
    }).toList();
  }

  // Get all states without relying on entities (pure states API)
  List<Map<String, dynamic>> getAllStates() {
    return List.unmodifiable(_entityStates);
  }

  // Get states by domain (e.g., 'climate', 'light', 'switch')
  List<Map<String, dynamic>> getStatesByDomain(String domain) {
    return _entityStates.where((state) {
      final entityId = state['entity_id']?.toString() ?? '';
      return entityId.startsWith('$domain.');
    }).toList();
  }

  // Get states by entity ID pattern
  List<Map<String, dynamic>> getStatesByPattern(String pattern) {
    return _entityStates.where((state) {
      final entityId = state['entity_id']?.toString().toLowerCase() ?? '';
      final friendlyName =
          state['attributes']?['friendly_name']?.toString().toLowerCase() ?? '';
      return entityId.contains(pattern.toLowerCase()) ||
          friendlyName.contains(pattern.toLowerCase());
    }).toList();
  }

  // Get YH Thermostat states only (from states API, no entities needed)
  List<Map<String, dynamic>> getYHThermostatStatesOnly() {
    return _entityStates.where((state) {
      final entityId = state['entity_id']?.toString().toLowerCase() ?? '';
      final friendlyName =
          state['attributes']?['friendly_name']?.toString().toLowerCase() ?? '';

      return (entityId.contains('yh') && entityId.contains('thermostat')) ||
          (friendlyName.contains('yh') &&
              friendlyName.contains('thermostat')) ||
          entityId.contains('yh_thermostat') ||
          friendlyName.contains('yh thermostat');
    }).toList();
  }

  // Get current state for a specific entity
  Map<String, dynamic>? getEntityState(String entityId) {
    try {
      final result = _entityStates.firstWhere(
        (state) => state['entity_id']?.toString() == entityId,
        orElse: () => <String, dynamic>{},
      );
      if (entityId.startsWith('media_player.')) {
        final stateValue = result.isEmpty ? 'null' : result['state']?.toString() ?? 'null';
        final attributes = result.isEmpty ? {} : result['attributes'] as Map<String, dynamic>? ?? {};
        final mediaTitle = attributes['media_title']?.toString() ?? '';
        final appName = attributes['app_name']?.toString() ?? '';
      }
      return result.isEmpty ? null : result;
    } catch (e) {
      if (entityId.startsWith('media_player.')) {
      }
      return null;
    }
  }

  // Get climate entity states with current temperature and target
  List<Map<String, dynamic>> getClimateEntityStates() {
    final climateEntities = getClimateEntities();
    return climateEntities.map((entity) {
      final entityId = entity['entity_id'];
      final state = getEntityState(entityId);
      return {
        'entity': entity,
        'state': state,
        'current_temp': state?['attributes']?['current_temperature'],
        'target_temp': state?['attributes']?['temperature'],
        'hvac_mode': state?['state'],
        'hvac_modes': state?['attributes']?['hvac_modes'],
      };
    }).toList();
  }

  // Fetch areas from Home Assistant using existing WebSocket connection
  Future<void> _fetchAreas(String accessToken) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return;
    }

    // Check and refresh token before fetching
    final tokenValid = await _checkAndRefreshToken();
    if (!tokenValid) {
      return;
    }

    // If token was refreshed, reconnect WebSocket with new token
    if (!_isWebSocketConnected || _websocket == null) {
      await initializeWebSocketConnection();
      if (_websocket == null || !_isWebSocketConnected) {
        return;
      }
    }

    try {
      // Fetch areas using existing WebSocket connection
      final areaResponse = await sendWebSocketCommand(
        'config/area_registry/list',
        {'id': 1, 'type': 'config/area_registry/list'},
      );

      if (areaResponse != null && areaResponse['success'] == true) {
        final areasList = areaResponse['result'] as List<dynamic>?;
        if (areasList != null) {
          // Update AreasService with fetched areas
          final areasService = AreasService();
          areasService.setAreasFromData(areasList);

          // Check and create missing default areas (garage and office)
          await _ensureDefaultAreas(areasList);
        }
      }
    } catch (e) {
      // Error fetching areas
    }
  }

  // Ensure default areas (garage and office) exist, create them if missing
  Future<void> _ensureDefaultAreas(List<dynamic> currentAreas) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return;
    }

    try {
      final areasService = AreasService();
      final areaNames = areasService.getAreaNames();
      final normalizedAreaNames = areaNames
          .map((name) => name.toLowerCase())
          .toList();

      bool areasCreated = false;

      // Check for garage
      if (!normalizedAreaNames.contains('garage')) {
        final created = await _createArea('Garage');
        if (created) {
          areasCreated = true;
        }
      }

      // Check for office
      if (!normalizedAreaNames.contains('office')) {
        final created = await _createArea('Office');
        if (created) {
          areasCreated = true;
        }
      }

      // If we created any areas, reload the areas list
      if (areasCreated) {
        final areaResponse = await sendWebSocketCommand(
          'config/area_registry/list',
          {'id': 2, 'type': 'config/area_registry/list'},
        );

        if (areaResponse != null && areaResponse['success'] == true) {
          final areasList = areaResponse['result'] as List<dynamic>?;
          if (areasList != null) {
            // Update AreasService with refreshed areas
            final areasService = AreasService();
            areasService.setAreasFromData(areasList);
          }
        }
      }
    } catch (e) {
      // Error ensuring default areas
    }
  }

  // Create a new area in Home Assistant
  Future<bool> _createArea(String areaName) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return false;
    }

    try {
      final response = await sendWebSocketCommand(
        'config/area_registry/create',
        {'id': 3, 'type': 'config/area_registry/create', 'name': areaName},
      );

      if (response != null && response['success'] == true) {
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // Check and refresh token if expired or invalid
  Future<bool> _checkAndRefreshToken() async {
    try {
      final loginViewModel = LoginViewModel();
      final tokenValid = await loginViewModel.checkLoginStatusAndRefresh();
      if (!tokenValid) {
        _sessionExpired = true;
        notifyListeners();
      }
      return tokenValid;
    } catch (e) {
      _sessionExpired = true;
      notifyListeners();
      return false;
    }
  }

  // Reset session expired flag
  void resetSessionExpired() {
    _sessionExpired = false;
    notifyListeners();
  }

  // Fetch devices for all areas
  Future<void> fetchDevicesForAllAreas() async {
    if (_websocket == null || !_isWebSocketConnected) {
      return;
    }

    // Check and refresh token before fetching
    final tokenValid = await _checkAndRefreshToken();
    if (!tokenValid) {
      _devicesError = 'Authentication failed. Please log in again.';
      _isLoadingDevices = false;
      notifyListeners();
      return;
    }

    // If token was refreshed, reconnect WebSocket with new token
    if (!_isWebSocketConnected || _websocket == null) {
      await initializeWebSocketConnection();
      if (_websocket == null || !_isWebSocketConnected) {
        _devicesError = 'Failed to reconnect after token refresh';
        _isLoadingDevices = false;
        notifyListeners();
        return;
      }
    }

    try {
      _isLoadingDevices = true;
      _devicesError = null;
      notifyListeners();

      // Get all devices from device registry
      final deviceResponse = await sendWebSocketCommand(
        'config/device_registry/list',
        {'id': 1, 'type': 'config/device_registry/list'},
      );

      if (deviceResponse != null && deviceResponse['success'] == true) {
        final devicesList = deviceResponse['result'] as List<dynamic>?;
        if (devicesList != null) {
          _devices = devicesList.cast<Map<String, dynamic>>();


          // Get areas to filter devices
          final areasService = AreasService();
          final areas = areasService.areas;

          // Group devices by area_id
          _devicesByArea = {};
          for (final area in areas) {
            final areaId = area.areaId;
            final devicesInArea = _devices.where((device) {
              final deviceAreaId = device['area_id']?.toString();
              final compareAreaId = areaId.toString();
              return deviceAreaId == compareAreaId;
            }).toList();
            _devicesByArea[areaId] = devicesInArea;
          }

          // Also track devices without area assignment
          final unassignedDevices = _devices
              .where((device) => device['area_id'] == null)
              .toList();
          if (unassignedDevices.isNotEmpty) {
            _devicesByArea['unassigned'] = unassignedDevices;
          }

          // Ensure subscription is active for real-time updates
          if (_entitySubscriptionId == null) {
            await _subscribeToEntityStates();
          }
        }
      } else {
        _devicesError = 'No devices found in response';
      }
    } catch (e) {
      _devicesError = 'Error fetching devices: $e';
    } finally {
      _isLoadingDevices = false;
      notifyListeners();
    }
  }

  // Get devices for a specific area
  List<Map<String, dynamic>> getDevicesForArea(String areaId) {
    final fromCache = _devicesByArea[areaId];
    if (fromCache != null) return fromCache;

    // Fallback: `_devicesByArea` can be stale/empty if areas haven't loaded yet
    // when `refreshDevices()` ran. Derive from `_devices` so screens don't show 0.
    final computed = <Map<String, dynamic>>[];
    for (final d in _devices) {
      final deviceAreaId = d['area_id']?.toString();
      if (deviceAreaId == areaId.toString()) {
        computed.add(d);
        continue;
      }

      // Some setups assign areas at the entity level (entity registry) while the
      // device itself has no area_id. Include those devices too so area screens
      // don't miss devices (e.g., Kitchen/Office mismatch).
      final deviceId = d['id']?.toString() ?? '';
      if (deviceId.isEmpty) continue;

      final exposed = getExposedEntitiesForDevice(deviceId);
      if (exposed.isEmpty) continue;

      bool entityMatchesArea = false;
      for (final e in exposed) {
        final entityId = e['entity_id']?.toString() ?? '';
        if (entityId.isEmpty) continue;
        var entityAreaId = e['area_id']?.toString();
        if (entityAreaId == null || entityAreaId.isEmpty) {
          entityAreaId = getEntityAreaId(entityId);
        }
        if (entityAreaId != null && entityAreaId.toString() == areaId.toString()) {
          entityMatchesArea = true;
          break;
        }
      }
      if (entityMatchesArea) {
        computed.add(d);
      }
    }

    if (computed.isNotEmpty) {
      _devicesByArea[areaId] = computed;
    }

    if (kDebugMode) {
      developer.log(
        computed.isEmpty
            ? 'getDevicesForArea: empty (areaId=$areaId, devices=${_devices.length}, cacheKeys=${_devicesByArea.keys.length})'
            : 'getDevicesForArea: fallback computed=${computed.length} (areaId=$areaId, devices=${_devices.length}, cacheKeys=${_devicesByArea.keys.length})',
        name: 'dashboard_vm',
      );
    }

    return computed;
  }

  // Get devices for multiple areas
  List<Map<String, dynamic>> getDevicesForAreas(List<String> areaIds) {
    final allDevices = <Map<String, dynamic>>[];
    final addedDeviceIds = <String>{};

    // If no areas selected, show weather devices and devices with should_expose from all areas
    // If areas are selected, ONLY show devices from those selected areas (plus weather devices)
    if (areaIds.isEmpty) {
      // Show weather devices and devices with should_expose from all areas
      for (final device in _devices) {
        final deviceId = device['id']?.toString();
        if (deviceId != null) {
          final manufacturer =
              device['manufacturer']?.toString().toLowerCase() ?? '';
          final name = device['name']?.toString().toLowerCase() ?? '';

          final isWeatherDevice =
              manufacturer.contains('met.no') || name == 'forecast';

          // Exclude default Home Assistant devices (backup, etc.)
          final isBackupDevice = name == 'backup';

          // Check if device has any entities with should_expose flag
          final hasExposedEntities = _deviceHasExposedEntities(deviceId);

          // Include weather devices or devices with should_expose flag, but exclude backup devices
          if ((isWeatherDevice || hasExposedEntities) &&
              !isBackupDevice &&
              !addedDeviceIds.contains(deviceId)) {
            allDevices.add(device);
            addedDeviceIds.add(deviceId);
          }
        }
      }
    } else {
      // Areas are selected - ONLY show devices from selected areas
      // First, add weather devices (they appear in all areas)
      for (final device in _devices) {
        final deviceId = device['id']?.toString();
        if (deviceId != null) {
          final manufacturer =
              device['manufacturer']?.toString().toLowerCase() ?? '';
          final name = device['name']?.toString().toLowerCase() ?? '';

          final isWeatherDevice =
              manufacturer.contains('met.no') || name == 'forecast';

          // Exclude default Home Assistant devices (backup, etc.)
          final isBackupDevice = name == 'backup';

          // Only add weather devices (not other exposed devices from other areas)
          if (isWeatherDevice &&
              !isBackupDevice &&
              !addedDeviceIds.contains(deviceId)) {
            allDevices.add(device);
            addedDeviceIds.add(deviceId);
          }
        }
      }

      // Then add devices ONLY from selected areas
      for (final areaId in areaIds) {
        final devices = _devicesByArea[areaId];
        if (devices != null) {
          for (final device in devices) {
            final deviceId = device['id']?.toString();
            if (deviceId != null && !addedDeviceIds.contains(deviceId)) {
              final name = device['name']?.toString() ?? 'Unknown';
              final nameLower = name.toLowerCase();
              final hasExposedEntities = _deviceHasExposedEntities(deviceId);

              // Exclude default Home Assistant devices (backup, etc.)
              final isBackupDevice = nameLower == 'backup';

              // Include devices that have exposed entities, but exclude backup devices
              if (hasExposedEntities && !isBackupDevice) {
                allDevices.add(device);
                addedDeviceIds.add(deviceId);
              }
            }
          }
        }
      }
    }

    // Sort devices: Met.no/Forecast devices first, then others
    allDevices.sort((a, b) {
      final aManufacturer = a['manufacturer']?.toString().toLowerCase() ?? '';
      final aName = a['name']?.toString().toLowerCase() ?? '';
      final bManufacturer = b['manufacturer']?.toString().toLowerCase() ?? '';
      final bName = b['name']?.toString().toLowerCase() ?? '';

      // Check if device is Met.no/Forecast
      final aIsForecast =
          aManufacturer.contains('met.no') || aName == 'forecast';
      final bIsForecast =
          bManufacturer.contains('met.no') || bName == 'forecast';

      // Forecast devices come first
      if (aIsForecast && !bIsForecast) return -1;
      if (!aIsForecast && bIsForecast) return 1;

      // Otherwise maintain original order
      return 0;
    });

    return allDevices;
  }

  // Get entities for a specific device
  List<Map<String, dynamic>> getEntitiesForDevice(String deviceId) {
    return _entities.where((entity) {
      final entityDeviceId = entity['device_id']?.toString();
      return entityDeviceId == deviceId;
    }).toList();
  }

  // Get device ID from entity ID
  String? getDeviceIdFromEntityId(String entityId) {
    try {
      final entity = _entities.firstWhere(
        (e) => e['entity_id']?.toString() == entityId,
        orElse: () => <String, dynamic>{},
      );
      return entity.isEmpty ? null : entity['device_id']?.toString();
    } catch (e) {
      return null;
    }
  }

  // Get device entry type
  String? getDeviceEntryType(String deviceId) {
    final device = _devices.firstWhere(
      (d) => d['id']?.toString() == deviceId,
      orElse: () => <String, dynamic>{},
    );
    return device['entry_type']?.toString();
  }

  // Get device capabilities grouped by domain (using should_expose)
  Map<String, List<Map<String, dynamic>>> getDeviceCapabilitiesByDomain(
    String deviceId,
  ) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    final capabilitiesByDomain = <String, List<Map<String, dynamic>>>{};

    for (final entity in exposedEntities) {
      final domain = entity['domain']?.toString() ?? 'unknown';
      final entityId = entity['entity_id']?.toString() ?? '';

      // Extract domain from entity_id if domain field is empty or 'unknown'
      final actualDomain =
          (domain.isEmpty || domain == 'unknown') && entityId.isNotEmpty
          ? entityId.split('.').first
          : domain;

      if (!capabilitiesByDomain.containsKey(actualDomain)) {
        capabilitiesByDomain[actualDomain] = [];
      }
      capabilitiesByDomain[actualDomain]!.add(entity);
    }

    return capabilitiesByDomain;
  }

  // Check if entity should be exposed (displayed on dashboard)
  bool _shouldExposeEntity(Map<String, dynamic> entity) {
    // Check capabilities for should_expose parameter
    final capabilities = entity['capabilities'];
    if (capabilities != null && capabilities is Map<String, dynamic>) {
      final shouldExpose = capabilities['should_expose'];
      if (shouldExpose is bool) {
        return shouldExpose;
      }
    }

    // Fallback: if no should_expose in capabilities, check entity_category
    // Primary entities (null category) should be exposed by default
    final entityCategory = entity['entity_category'];
    return entityCategory == null;
  }

  // Get entities that should be exposed for a device
  List<Map<String, dynamic>> getExposedEntitiesForDevice(String deviceId) {
    final deviceEntities = getEntitiesForDevice(deviceId);
    return deviceEntities.where((entity) {
      return _shouldExposeEntity(entity);
    }).toList();
  }

  // Check if a device has any entities with should_expose flag
  bool _deviceHasExposedEntities(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    return exposedEntities.isNotEmpty;
  }

  // Get sensor entities for a device (using should_expose - no hard-coded domain checks)
  List<Map<String, dynamic>> getSensorEntitiesForDevice(String deviceId) {
    // Return all exposed entities - should_expose determines what to display
    // No hard-coded domain or type checks
    return getExposedEntitiesForDevice(deviceId);
  }

  // Get all device capabilities (entities grouped by domain, using should_expose)
  Map<String, List<Map<String, dynamic>>> getDeviceCapabilities(
    String deviceId,
  ) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    final capabilities = <String, List<Map<String, dynamic>>>{};

    for (final entity in exposedEntities) {
      final domain = entity['domain']?.toString() ?? 'unknown';
      final entityId = entity['entity_id']?.toString() ?? '';

      // Extract domain from entity_id if domain field is empty
      final actualDomain = domain.isEmpty && entityId.isNotEmpty
          ? entityId.split('.').first
          : domain;

      if (!capabilities.containsKey(actualDomain)) {
        capabilities[actualDomain] = [];
      }
      capabilities[actualDomain]!.add(entity);
    }

    return capabilities;
  }

  // Get primary capability type for a device (dynamic, no hard-coded checks)
  String? getPrimaryDeviceCapability(String deviceId) {
    final capabilities = getDeviceCapabilities(deviceId);

    // Return the first capability domain found (no hard-coded priority)
    // The order is determined by what's exposed, not by hard-coded preferences
    if (capabilities.isNotEmpty) {
      return capabilities.keys.first;
    }

    return null;
  }

  // Get exposed entity values (state + unit) for a device (using should_expose)
  List<Map<String, dynamic>> getSensorValuesForDevice(String deviceId) {
    // Get all exposed entities (not just sensors - dynamic based on should_expose)
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    final entityValues = <Map<String, dynamic>>[];

    for (final entity in exposedEntities) {
      final entityId = entity['entity_id']?.toString();
      if (entityId != null) {
        final state = getEntityState(entityId);
        // Check if state exists and has a valid state value (not empty map)
        if (state != null &&
            state.isNotEmpty &&
            state.containsKey('state') &&
            state['state'] != null) {
          final deviceClass = entity['device_class']?.toString() ?? '';
          final unitOfMeasurement =
              entity['unit_of_measurement']?.toString() ?? '';
          final name =
              entity['name']?.toString() ??
              entity['original_name']?.toString() ??
              '';

          // Get domain
          final domain = entity['domain']?.toString() ?? '';
          final actualDomain =
              (domain.isEmpty || domain == 'unknown') && entityId.isNotEmpty
              ? entityId.split('.').first
              : domain;

          // For weather entities, extract weather-specific attributes
          if (actualDomain == 'weather') {
            final attributes =
                state['attributes'] as Map<String, dynamic>? ?? {};
            final temperature = attributes['temperature'];
            final condition =
                attributes['condition']?.toString() ??
                state['state']?.toString() ??
                '';
            final humidity = attributes['humidity'];
            final pressure = attributes['pressure'];
            final windSpeed = attributes['wind_speed'];
            final windBearing = attributes['wind_bearing'];

            // Add temperature FIRST (highest priority) if available
            if (temperature != null) {
              entityValues.insert(0, {
                'entity_id': entityId,
                'name': 'Temperature',
                'device_class': 'temperature',
                'domain': actualDomain,
                'value': temperature.toString(),
                'unit': attributes['temperature_unit']?.toString() ?? '°C',
                'attributes': attributes,
              });
            }

            // Add condition
            if (condition.isNotEmpty) {
              entityValues.add({
                'entity_id': entityId,
                'name': 'Condition',
                'device_class': '',
                'domain': actualDomain,
                'value': condition,
                'unit': '',
                'attributes': attributes,
              });
            }

            // Add humidity if available
            if (humidity != null) {
              entityValues.add({
                'entity_id': entityId,
                'name': 'Humidity',
                'device_class': 'humidity',
                'domain': actualDomain,
                'value': humidity.toString(),
                'unit': '%',
                'attributes': attributes,
              });
            }

            // Add pressure if available
            if (pressure != null) {
              entityValues.add({
                'entity_id': entityId,
                'name': 'Pressure',
                'device_class': 'pressure',
                'domain': actualDomain,
                'value': pressure.toString(),
                'unit': attributes['pressure_unit']?.toString() ?? 'hPa',
                'attributes': attributes,
              });
            }

            // Add wind speed if available
            if (windSpeed != null) {
              entityValues.add({
                'entity_id': entityId,
                'name': 'Wind Speed',
                'device_class': '',
                'domain': actualDomain,
                'value': windSpeed.toString(),
                'unit': attributes['wind_speed_unit']?.toString() ?? 'km/h',
                'attributes': attributes,
              });
            }
          } else {
            // For non-weather entities, use standard display
            entityValues.add({
              'entity_id': entityId,
              'name': name,
              'device_class': deviceClass,
              'domain': actualDomain,
              'value': state['state'],
              'unit': unitOfMeasurement,
              'attributes': state['attributes'],
            });
          }
        }
      }
    }

    return entityValues;
  }

  // Get weather condition for a device (for weather entities)
  String? getWeatherCondition(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    for (final entity in exposedEntities) {
      final entityId = entity['entity_id']?.toString();
      if (entityId != null && entityId.startsWith('weather.')) {
        final state = getEntityState(entityId);
        if (state != null) {
          // Try condition from attributes first, then state
          final attributes = state['attributes'] as Map<String, dynamic>? ?? {};
          return attributes['condition']?.toString() ??
              state['state']?.toString();
        }
      }
    }
    return null;
  }

  // Get primary weather entity name for a device
  String? getWeatherEntityName(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    for (final entity in exposedEntities) {
      final entityId = entity['entity_id']?.toString();
      if (entityId != null && entityId.startsWith('weather.')) {
        final name =
            entity['name']?.toString() ?? entity['original_name']?.toString();
        if (name != null && name.isNotEmpty) {
          return name;
        }
      }
    }
    return null;
  }

  // Check if device is a weather device (Met.no/Forecast)
  bool isWeatherDevice(String deviceId) {
    final device = _devices.firstWhere(
      (d) => d['id']?.toString() == deviceId,
      orElse: () => <String, dynamic>{},
    );
    if (device.isEmpty) return false;

    final manufacturer = device['manufacturer']?.toString().toLowerCase() ?? '';
    final name = device['name']?.toString().toLowerCase() ?? '';
    return manufacturer.contains('met.no') || name == 'forecast';
  }

  // Check if device is a switch (has switch domain entities)
  bool isSwitchDevice(String deviceId) {
    final capabilities = getDeviceCapabilities(deviceId);
    // Check if device has switch domain entities
    return capabilities.containsKey('switch');
  }

  // Check if device is a climate device (thermostat - has climate domain entities)
  bool isClimateDevice(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    final hasClimate = exposedEntities.any((entity) {
      final entityId = entity['entity_id']?.toString() ?? '';
      return entityId.startsWith('climate.');
    });
    
    if (kDebugMode && hasClimate) {
      final climateEntities = exposedEntities.where((entity) {
        final entityId = entity['entity_id']?.toString() ?? '';
        return entityId.startsWith('climate.');
      }).toList();
    }
    
    return hasClimate;
  }

  // Get first climate entity ID for a device
  String? getFirstClimateEntityId(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    final climateEntities = exposedEntities.where((entity) {
      final entityId = entity['entity_id']?.toString() ?? '';
      return entityId.startsWith('climate.');
    }).toList();
    
    if (climateEntities.isNotEmpty) {
      final entityId = climateEntities.first['entity_id']?.toString();
      if (kDebugMode) {
      }
      return entityId;
    }
    
    if (kDebugMode) {
    }
    return null;
  }

  // Refresh devices manually
  Future<void> refreshDevices() async {
    await fetchDevicesForAllAreas();
  }

  // Fetch integrations (config entries)
  Future<void> fetchIntegrations() async {
    try {
      // Show loader immediately
      _isLoadingIntegrations = true;
      _integrationsError = null;
      notifyListeners();

      // Check if WebSocket is connected, if not, connect it
      if (_websocket == null || !_isWebSocketConnected) {
        // Try to reconnect WebSocket
        final serverManager = ServerManager();
        final selectedServer = serverManager.selectedServer;

        if (selectedServer == null) {
          _integrationsError = 'No server selected';
          _isLoadingIntegrations = false;
          notifyListeners();
          return;
        }

        // Get access token
        final accessToken = await _getAccessToken(selectedServer);
        if (accessToken == null || accessToken.isEmpty) {
          _integrationsError = 'No access token found. Please log in again.';
          _isLoadingIntegrations = false;
          notifyListeners();
          return;
        }

        // Check and refresh token before connecting
        final tokenValid = await _checkAndRefreshToken();
        if (!tokenValid) {
          _integrationsError = 'Authentication failed. Please log in again.';
          _isLoadingIntegrations = false;
          notifyListeners();
          return;
        }

        // Get refreshed access token
        final refreshedAccessToken = await _getAccessToken(selectedServer);
        if (refreshedAccessToken == null || refreshedAccessToken.isEmpty) {
          _integrationsError = 'No access token found. Please log in again.';
          _isLoadingIntegrations = false;
          notifyListeners();
          return;
        }

        // If WebSocket exists but is disconnected, clean it up first
        if (_websocket != null && !_isWebSocketConnected) {
          _websocket!.disconnect();
          _websocket = null;
        }

        // Initialize WebSocket connection
        if (_websocket == null) {
          _websocket = HomeAssistantWebSocket();
        }

        final connected = await _websocket!.connect(refreshedAccessToken);

        if (!connected) {
          _integrationsError = 'Failed to connect to WebSocket';
          _isLoadingIntegrations = false;
          notifyListeners();
          return;
        }

        _isWebSocketConnected = true;
        _connectionError = null;
      }

      // Use WebSocket API to get config entries
      final response = await sendWebSocketCommand('config_entries/get', {
        'id': DateTime.now().millisecondsSinceEpoch,
        'type': 'config_entries/get',
      });

      if (response != null && response['success'] == true) {
        final result = response['result'] as List<dynamic>?;
        if (result != null) {
          _integrations = result.cast<Map<String, dynamic>>();
        } else {
          _integrations = [];
        }
        _integrationsError = null;
      } else {
        final error = response?['error'];
        _integrationsError =
            error?['message']?.toString() ?? 'Failed to fetch integrations';
        _integrations = [];
      }
    } catch (e) {
      _integrationsError = 'Error fetching integrations: $e';
      _integrations = [];
    } finally {
      _isLoadingIntegrations = false;
      notifyListeners();
    }
  }

  // Update integration (config entry) title
  Future<bool> updateIntegration(String entryId, String newTitle) async {
    if (_websocket == null || !_isWebSocketConnected) {
      // Try to reconnect if not connected
      await fetchIntegrations();
      if (_websocket == null || !_isWebSocketConnected) {
        return false;
      }
    }

    try {
      // Use WebSocket API to update config entry
      final response = await sendWebSocketCommand('config_entries/update', {
        'id': DateTime.now().millisecondsSinceEpoch,
        'type': 'config_entries/update',
        'entry_id': entryId,
        'title': newTitle,
      });

      if (response != null && response['success'] == true) {
        // Update local state
        final index = _integrations.indexWhere(
          (integration) => integration['entry_id']?.toString() == entryId,
        );
        if (index != -1) {
          _integrations[index] = {..._integrations[index], 'title': newTitle};
          notifyListeners();
        }
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // Delete integration (config entry)
  Future<bool> deleteIntegration(String entryId) async {
    try {
      final serverManager = ServerManager();
      final selectedServer = serverManager.selectedServer;

      if (selectedServer == null) {
        return false;
      }

      final accessToken = await _getAccessToken(selectedServer);
      if (accessToken == null || accessToken.isEmpty) {
        return false;
      }

      final baseUrl = serverManager.getApiBaseUrl();
      final url = Uri.parse(
        '$baseUrl/api/config/config_entries/entry/$entryId',
      );

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final response = await http
          .delete(url, headers: headers)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        // Remove from local state
        _integrations.removeWhere(
          (integration) => integration['entry_id']?.toString() == entryId,
        );
        notifyListeners();
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // Get light entities for a device
  // Checks exposed entities for entity_id starting with "light."
  List<Map<String, dynamic>> getLightEntitiesForDevice(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    return exposedEntities.where((entity) {
      final entityId = entity['entity_id']?.toString() ?? '';
      return entityId.startsWith('light.');
    }).toList();
  }

  // Check if device has light entities
  // Checks if any exposed entity has entity_id starting with "light."
  bool isLightDevice(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    return exposedEntities.any((entity) {
      final entityId = entity['entity_id']?.toString() ?? '';
      return entityId.startsWith('light.');
    });
  }

  // Get first light entity ID for a device
  String? getFirstLightEntityId(String deviceId) {
    final lightEntities = getLightEntitiesForDevice(deviceId);
    if (lightEntities.isNotEmpty) {
      return lightEntities.first['entity_id']?.toString();
    }
    return null;
  }

  // Check if device has media player entities
  bool isMediaPlayerDevice(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    return exposedEntities.any((entity) {
      final entityId = entity['entity_id']?.toString() ?? '';
      return entityId.startsWith('media_player.');
    });
  }

  // Get first media player entity ID for a device
  String? getFirstMediaPlayerEntityId(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    final mediaPlayerEntities = exposedEntities.where((entity) {
      final entityId = entity['entity_id']?.toString() ?? '';
      return entityId.startsWith('media_player.');
    }).toList();
    
    if (mediaPlayerEntities.isNotEmpty) {
      return mediaPlayerEntities.first['entity_id']?.toString();
    }
    return null;
  }

  // Check if device has remote entities (for Android TV Remote)
  bool hasRemoteEntity(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    return exposedEntities.any((entity) {
      final entityId = entity['entity_id']?.toString() ?? '';
      return entityId.startsWith('remote.');
    });
  }

  // Get first remote entity ID for a device
  String? getFirstRemoteEntityId(String deviceId) {
    final exposedEntities = getExposedEntitiesForDevice(deviceId);
    final remoteEntities = exposedEntities.where((entity) {
      final entityId = entity['entity_id']?.toString() ?? '';
      return entityId.startsWith('remote.');
    }).toList();
    
    if (remoteEntities.isNotEmpty) {
      return remoteEntities.first['entity_id']?.toString();
    }
    return null;
  }

  // Check if a media_player entity has a corresponding remote entity on the same device
  // Returns the remote entity ID if found, null otherwise
  String? getRemoteEntityIdForMediaPlayer(String mediaPlayerEntityId) {
    final deviceId = getDeviceIdFromEntityId(mediaPlayerEntityId);
    if (deviceId == null) {
      return null;
    }
    return getFirstRemoteEntityId(deviceId);
  }

  // Get entity registry ID from entity ID
  String? getEntityRegistryId(String entityId) {
    // Search in _entities list for the entity registry ID
    for (final entity in _entities) {
      if (entity['entity_id']?.toString() == entityId) {
        return entity['id']?.toString();
      }
    }
    return null;
  }

  // Get area_id for an entity from the entity registry
  String? getEntityAreaId(String entityId) {
    // First check if entity has area_id in the _entities list
    for (final entity in _entities) {
      if (entity['entity_id']?.toString() == entityId) {
        final areaId = entity['area_id']?.toString();
        if (areaId != null && areaId.isNotEmpty) {
          return areaId;
        }
      }
    }
    return null;
  }

  // Check if device is Android TV Remote (has both media_player and remote entities)
  bool isAndroidTVRemote(String deviceId) {
    return isMediaPlayerDevice(deviceId) && hasRemoteEntity(deviceId);
  }

  // Check if device is a HomeKit device (has homekit_controller config entry)
  bool isHomeKitDevice(String deviceId) {
    try {
      final device = _devices.firstWhere(
        (d) => d['id']?.toString() == deviceId,
        orElse: () => <String, dynamic>{},
      );
      if (device.isEmpty) return false;

      // Check config_entries for homekit_controller
      final configEntries = device['config_entries'] as List<dynamic>?;
      if (configEntries != null && configEntries.isNotEmpty) {
        // Check if any config entry is from homekit_controller
        // First try to check integrations list
        for (final entryId in configEntries) {
          final entryIdStr = entryId.toString();
          // Check if this entry is from homekit_controller integration
          try {
            final integration = _integrations.firstWhere(
              (i) => i['entry_id']?.toString() == entryIdStr,
              orElse: () => <String, dynamic>{},
            );
            if (integration.isNotEmpty) {
              final domain = integration['domain']?.toString() ?? '';
              if (domain.toLowerCase() == 'homekit_controller') {
                return true;
              }
            }
          } catch (e) {
            // Integration not found in list, continue checking
          }
        }
        
        // Fallback: Check if device has entities that suggest HomeKit
        // HomeKit devices often have both media_player and remote entities
        final exposedEntities = getExposedEntitiesForDevice(deviceId);
        final hasMediaPlayer = exposedEntities.any((e) => 
          e['entity_id']?.toString().startsWith('media_player.') ?? false
        );
        final hasRemote = exposedEntities.any((e) => 
          e['entity_id']?.toString().startsWith('remote.') ?? false
        );
        
        // If device has both media_player and remote, and is not Android TV, it might be HomeKit
        if (hasMediaPlayer && hasRemote && !isAndroidTVRemote(deviceId)) {
          // Additional check: HomeKit devices often have specific naming patterns
          final deviceName = device['name']?.toString().toLowerCase() ?? '';
          final manufacturer = device['manufacturer']?.toString().toLowerCase() ?? '';
          // Sony TVs are commonly HomeKit devices
          if (manufacturer.contains('sony') || deviceName.contains('bravia')) {
            return true;
          }
        }
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // Get primary device type based on exposed entities
  // Priority: weather > climate > media_player > light > generic
  String getDeviceType(String deviceId) {
    // Check for weather device first
    if (isWeatherDevice(deviceId)) {
      return 'weather';
    }
    
    // Check for climate device (thermostat)
    if (isClimateDevice(deviceId)) {
      return 'climate';
    }
    
    // Check for media player
    if (isMediaPlayerDevice(deviceId)) {
      return 'media_player';
    }
    
    // Check for light
    if (isLightDevice(deviceId)) {
      return 'light';
    }
    
    // Default to generic
    return 'generic';
  }

  // Get primary entity ID for a device based on its type
  String? getPrimaryEntityId(String deviceId) {
    final deviceType = getDeviceType(deviceId);
    
    switch (deviceType) {
      case 'weather':
        // For weather, we don't need a single entity ID, return null
        return null;
      case 'climate':
        return getFirstClimateEntityId(deviceId);
      case 'media_player':
        return getFirstMediaPlayerEntityId(deviceId);
      case 'light':
        return getFirstLightEntityId(deviceId);
      default:
        return null;
    }
  }

  // Get light state for an entity
  Map<String, dynamic>? getLightState(String entityId) {
    return getEntityState(entityId);
  }

  // Check if light supports color
  bool lightSupportsColor(String entityId) {
    final state = getLightState(entityId);
    if (state == null) return false;

    final attributes = state['attributes'] as Map<String, dynamic>?;
    if (attributes == null) return false;

    final supportedColorModes =
        attributes['supported_color_modes'] as List<dynamic>?;
    if (supportedColorModes == null) return false;

    // Check if any color mode supports RGB
    return supportedColorModes.any((mode) {
      final modeStr = mode.toString().toLowerCase();
      return modeStr.contains('rgbw') ||
          modeStr.contains('rgbww') ||
          modeStr.contains('rgb') ||
          modeStr.contains('hs');
    });
  }

  // Check if light supports white_value parameter
  // Note: white_value is a legacy parameter and many RGBW lights don't support it
  // Only return true if we can definitively confirm support
  bool lightSupportsWhiteValue(String entityId) {
    final state = getLightState(entityId);
    if (state == null) return false;

    final attributes = state['attributes'] as Map<String, dynamic>?;
    if (attributes == null) return false;

    // Check if white_value is present in attributes (indicates the light uses it)
    if (attributes.containsKey('white_value')) {
      return true;
    }

    // Otherwise, default to false to avoid errors
    // Most modern RGBW lights use rgbw_color array instead of separate white_value
    return false;
  }

  // Call light service (turn_on or turn_off)
  Future<bool> callLightService(
    String entityId,
    String service, {
    int? brightness,
    List<int>? rgbColor,
    int? colorTemp,
    int? whiteValue,
  }) async {
    // If WebSocket is not connected, try to reconnect first
    if (_websocket == null || !_isWebSocketConnected) {
      await initializeWebSocketConnection();

      // Check again after reconnection attempt
      if (_websocket == null || !_isWebSocketConnected) {
        return false;
      }
    }

    try {
      Map<String, dynamic>? serviceData;

      if (service == 'turn_on') {
        serviceData = <String, dynamic>{'entity_id': entityId};

        if (brightness != null) {
          serviceData['brightness'] = brightness;
        }

        if (rgbColor != null && rgbColor.length >= 3) {
          serviceData['rgb_color'] = rgbColor;
        }

        if (colorTemp != null) {
          serviceData['color_temp_kelvin'] = colorTemp;
        }

        // Only send white_value if the light supports it
        if (whiteValue != null && lightSupportsWhiteValue(entityId)) {
          serviceData['white_value'] = whiteValue;
        }
      } else if (service == 'turn_off') {
        serviceData = <String, dynamic>{'entity_id': entityId};
      } else if (service == 'toggle') {
        serviceData = <String, dynamic>{'entity_id': entityId};
      }

      final response = await _websocket!.callService(
        'light',
        service,
        serviceData,
      );

      if (response != null && response['success'] == true) {
        // Refresh states after service call
        await _fetchAllStates();
        return true;
      }

      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> callSwitchService(
    String entityId,
    String service,
  ) async {
    // If WebSocket is not connected, try to reconnect first
    if (_websocket == null || !_isWebSocketConnected) {
      await initializeWebSocketConnection();

      // Check again after reconnection attempt
      if (_websocket == null || !_isWebSocketConnected) {
        return false;
      }
    }

    try {
      final serviceData = <String, dynamic>{'entity_id': entityId};

      final response = await _websocket!.callService(
        'switch',
        service,
        serviceData,
      );

      if (response != null && response['success'] == true) {
        // Refresh states after successful service call
        await Future.delayed(Duration(milliseconds: 300));
        refreshStates();
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<bool> callLockService(
    String entityId,
    String service,
  ) async {
    // If WebSocket is not connected, try to reconnect first
    if (_websocket == null || !_isWebSocketConnected) {
      await initializeWebSocketConnection();

      // Check again after reconnection attempt
      if (_websocket == null || !_isWebSocketConnected) {
        return false;
      }
    }

    try {
      final serviceData = <String, dynamic>{'entity_id': entityId};

      final response = await _websocket!.callService(
        'lock',
        service,
        serviceData,
      );

      if (response != null && response['success'] == true) {
        // Refresh states after successful service call
        await Future.delayed(Duration(milliseconds: 300));
        refreshStates();
        return true;
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // Call remote service (for Android TV Remote)
  // Get remote entity information using WebSocket APIs (following Scene Editor pattern)
  Future<Map<String, dynamic>?> getRemoteEntityInfo(String entityId) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return null;
    }

    try {
      // Get entity registry information using list_for_display (optimized for display)
      final entityResponse = await sendWebSocketCommand(
        'config/entity_registry/list_for_display',
        {
          'id': DateTime.now().millisecondsSinceEpoch,
          'type': 'config/entity_registry/list_for_display',
        },
      );

      if (entityResponse != null && entityResponse['success'] == true) {
        final result = entityResponse['result'] as Map<String, dynamic>?;
        if (result != null) {
          final entities = result['entities'] as List<dynamic>?;
          if (entities != null) {
            // Find the remote entity (list_for_display uses abbreviated keys)
            for (final entity in entities) {
              if (entity is Map<String, dynamic>) {
                // ei = entity_id
                final entityIdFromRegistry = entity['ei']?.toString() ?? '';
                if (entityIdFromRegistry == entityId) {
                  return entity;
                }
              }
            }
          }
        }
      }

      // Also get current state
      final state = getEntityState(entityId);
      if (state != null) {
        return {
          'state': state,
          'registry': null,
        };
      }

      return null;
    } catch (e) {
      return null;
    }
  }

  // Get available commands from remote entity
  Future<List<String>?> getAvailableRemoteCommands(String entityId) async {
    
    // First, get entity state to check attributes
    final remoteState = getEntityState(entityId);
    if (remoteState != null) {
      final attributes = remoteState['attributes'] as Map<String, dynamic>? ?? {};
      
      // Check for available commands in different attribute names
      List<dynamic>? commands;
      if (attributes.containsKey('commands')) {
        commands = attributes['commands'] as List<dynamic>?;
      } else if (attributes.containsKey('command_list')) {
        commands = attributes['command_list'] as List<dynamic>?;
      } else if (attributes.containsKey('available_commands')) {
        commands = attributes['available_commands'] as List<dynamic>?;
      }
      
      if (commands != null && commands.isNotEmpty) {
        final commandStrings = commands.map((cmd) {
          if (cmd is String) return cmd;
          if (cmd is Map) {
            return cmd['command']?.toString() ?? 
                   cmd['key']?.toString() ?? 
                   cmd.toString();
          }
          return cmd.toString();
        }).toList();
        return commandStrings;
      }
    }
    
    // If no commands found in state, try getting entity registry info
    final entityInfo = await getRemoteEntityInfo(entityId);
    if (entityInfo != null && entityInfo['state'] != null) {
      final state = entityInfo['state'] as Map<String, dynamic>;
      final attributes = state['attributes'] as Map<String, dynamic>? ?? {};
      
      List<dynamic>? commands;
      if (attributes.containsKey('commands')) {
        commands = attributes['commands'] as List<dynamic>?;
      } else if (attributes.containsKey('command_list')) {
        commands = attributes['command_list'] as List<dynamic>?;
      } else if (attributes.containsKey('available_commands')) {
        commands = attributes['available_commands'] as List<dynamic>?;
      }
      
      if (commands != null && commands.isNotEmpty) {
        final commandStrings = commands.map((cmd) => cmd.toString()).toList();
        return commandStrings;
      }
    }
    
    return null;
  }

  Future<bool> callRemoteService(
    String entityId,
    String command,
  ) async {
    
    // Get and log remote entity state and attributes
    final remoteState = getEntityState(entityId);
    if (remoteState != null) {
      final attributes = remoteState['attributes'] as Map<String, dynamic>? ?? {};
      
      // Check for available commands
      if (attributes.containsKey('commands')) {
      }
      if (attributes.containsKey('command_list')) {
      }
      if (attributes.containsKey('available_commands')) {
      }
      
      // Log all attributes for debugging
    } else {
    }
    
    // Get available commands to verify command format
    final availableCommands = await getAvailableRemoteCommands(entityId);
    if (availableCommands != null && availableCommands.isNotEmpty) {
      // Check if our command matches any available command (case-insensitive)
      final commandMatches = availableCommands.any(
        (availableCmd) => availableCmd.toUpperCase() == command.toUpperCase(),
      );
      if (!commandMatches) {
      }
    }
    
    // If WebSocket is not connected, try to reconnect first
    if (_websocket == null || !_isWebSocketConnected) {
      await initializeWebSocketConnection();

      // Check again after reconnection attempt
      if (_websocket == null || !_isWebSocketConnected) {
        return false;
      }
    }

    try {
      // For Android TV Remote, commands should be enum names like 'MEDIA_PLAY'
      // The backend will prepend 'KEYCODE_' to create 'KEYCODE_MEDIA_PLAY'
      // DO NOT send integers - backend converts them incorrectly to 'KEYCODE_85' etc.
      // Send the enum name as a string (e.g., 'MEDIA_PLAY', 'MEDIA_PAUSE', etc.)
      final serviceData = <String, dynamic>{
        'entity_id': entityId,
        'command': [command], // Commands are sent as a list of strings (enum names)
      };

      final response = await _websocket!.callService(
        'remote',
        'send_command',
        serviceData,
      );

      if (response != null) {
        if (response['error'] != null) {
        }
      } else {
      }

      if (response != null && response['success'] == true) {
        // Refresh states after service call
        await _fetchAllStates();
        if (!_disposed) {
          notifyListeners();
        }
        return true;
      } else {
        if (response != null) {
        }
      }

      return false;
    } catch (e, stackTrace) {
      return false;
    }
  }

  // Call device automation action (for remote devices like Android TV Remote)
  // For direct execution, uses remote.send_command with POWER toggle command
  // Note: Android TV Remote only supports POWER toggle, not POWER_ON/POWER_OFF
  Future<bool> callDeviceAutomationAction(
    String deviceId,
    String entityRegistryId,
    String domain,
    String actionType,
  ) async {
    // For remote domain, use remote.send_command with POWER toggle command
    // Android TV Remote doesn't support POWER_ON/POWER_OFF, only POWER toggle
    if (domain == 'remote') {
      // Get the remote entity ID from registry ID
      String? remoteEntityId;
      for (final entity in _entities) {
        if (entity['id']?.toString() == entityRegistryId) {
          remoteEntityId = entity['entity_id']?.toString();
          break;
        }
      }
      
      if (remoteEntityId == null) {
        return false;
      }
      
      // Android TV Remote only supports POWER toggle command
      // Use POWER for both turn_on and turn_off (it toggles the state)
      return await callRemoteService(remoteEntityId, 'POWER');
    }
    
    return false;
  }

  // Call climate service (for thermostats)
  Future<bool> callClimateService(
    String entityId,
    String service,
    Map<String, dynamic>? serviceData,
  ) async {
    // If WebSocket is not connected, try to reconnect first
    if (_websocket == null || !_isWebSocketConnected) {
      await initializeWebSocketConnection();

      // Check again after reconnection attempt
      if (_websocket == null || !_isWebSocketConnected) {
        return false;
      }
    }

    try {
      final data = serviceData ?? <String, dynamic>{'entity_id': entityId};
      if (!data.containsKey('entity_id')) {
        data['entity_id'] = entityId;
      }

      if (kDebugMode) {
        developer.log(
          'callClimateService request | {domain: climate, service: $service, entityId: $entityId, data: $data}',
          name: 'Dashboard/Climate',
        );
      }

      final response = await _websocket!.callService(
        'climate',
        service,
        data,
      );

      if (kDebugMode) {
        developer.log(
          'callClimateService response | {domain: climate, service: $service, entityId: $entityId, response: $response}',
          name: 'Dashboard/Climate',
        );
      }

      final success = response != null && response['success'] == true;
      if (!success && kDebugMode) {
        developer.log(
          'callClimateService not success | service: $service, entityId: $entityId, success: ${response?['success']}, result: ${response?['result']}, error: ${response?['error']}',
          name: 'Dashboard/Climate',
        );
      }

      if (success) {
        // Don't call _fetchAllStates() here - let the subscription handle updates
        // The subscription will automatically receive the state change event
        // This ensures we get real-time updates from both app and web changes
        if (!_disposed) {
          notifyListeners();
        }
        return true;
      }

      return false;
    } catch (e, stackTrace) {
      if (kDebugMode) {
        developer.log(
          'callClimateService exception | {service: $service, entityId: $entityId, error: $e}',
          name: 'Dashboard/Climate',
          error: e,
          stackTrace: stackTrace,
        );
      }
      return false;
    }
  }

  // Call media player service
  Future<bool> callMediaPlayerService(
    String entityId,
    String service,
  ) async {
    
    // Check if entity exists in states
    final entityExists = getEntityState(entityId);
    if (entityExists != null) {
      final currentState = entityExists['state']?.toString() ?? 'null';
      final attributes = entityExists['attributes'] as Map<String, dynamic>? ?? {};
      final deviceClass = attributes['device_class']?.toString() ?? '';
      final friendlyName = attributes['friendly_name']?.toString() ?? '';
    } else {
      final allMediaPlayers = _entityStates.where((s) => 
        s['entity_id']?.toString().startsWith('media_player.') ?? false
      ).toList();
      for (final mp in allMediaPlayers) {
      }
    }
    
    // If WebSocket is not connected, try to reconnect first
    if (_websocket == null || !_isWebSocketConnected) {
      await initializeWebSocketConnection();

      // Check again after reconnection attempt
      if (_websocket == null || !_isWebSocketConnected) {
        return false;
      }
    } else {
    }

    try {
      final serviceData = <String, dynamic>{'entity_id': entityId};

      final response = await _websocket!.callService(
        'media_player',
        service,
        serviceData,
      );

      if (response != null) {
        if (response['error'] != null) {
        }
        if (response['result'] != null) {
        }
      } else {
      }

      if (response != null && response['success'] == true) {
        
        // Get current state before the service call to compare
        final currentStateBefore = getEntityState(entityId);
        final stateBefore = currentStateBefore?['state']?.toString() ?? 'null';
        if (currentStateBefore != null) {
        }
        
        // Poll for state update - check multiple times until state changes or timeout
        bool stateUpdated = false;
        const maxAttempts = 5;
        const delayMs = 300;
        
        for (int attempt = 1; attempt <= maxAttempts; attempt++) {
          await Future.delayed(const Duration(milliseconds: delayMs));
          
          // Refresh states
          await _fetchAllStates();
          
          // Check if state has changed
          final currentStateAfter = getEntityState(entityId);
          if (currentStateAfter != null) {
            final stateAfter = currentStateAfter['state']?.toString() ?? 'null';
            
            // If state changed, we're done
            if (stateAfter != stateBefore && stateAfter.isNotEmpty) {
              stateUpdated = true;
              break;
            } else {
            }
          } else {
          }
        }
        
        if (!stateUpdated) {
        }
        
        // Final state check
        final finalState = getEntityState(entityId);
        if (finalState != null) {
        } else {
        }
        
        if (!_disposed) {
          notifyListeners();
        } else {
        }
        return true;
      } else {
        if (response != null) {
        } else {
        }
      }

      return false;
    } catch (e, stackTrace) {
      return false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    disconnectWebSocket();
    super.dispose();
  }
}

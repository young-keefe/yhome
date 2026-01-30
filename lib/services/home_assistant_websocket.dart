import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../services/server_manager.dart';

class HomeAssistantWebSocket {
  static final HomeAssistantWebSocket _instance =
      HomeAssistantWebSocket._internal();
  factory HomeAssistantWebSocket() => _instance;
  HomeAssistantWebSocket._internal();

  // WebSocket API constants
  static const String DOMAIN = "websocket_api";
  static const String URL = "/api/websocket";
  static const int PENDING_MSG_PEAK = 1024;
  static const int PENDING_MSG_PEAK_TIME = 10;

  WebSocketChannel? _channel;
  int _messageId = 1;
  StreamSubscription? _subscription;
  int _pendingMessages = 0;
  bool _isAuthenticated = false;
  String? _storedAccessToken;

  /// True when the singleton has an open, authenticated connection.
  bool get isConnected => _channel != null && _isAuthenticated;
  final Map<int, Completer<Map<String, dynamic>?>> _pendingResponses = {};

  // Callback for ZHA events
  void Function(Map<String, dynamic>)? _zhaEventCallback;

  // Callback for entity state updates
  void Function(Map<String, dynamic>)? _entityStateUpdateCallback;

  // Set callback for entity state updates
  void setEntityStateUpdateCallback(
    void Function(Map<String, dynamic>) callback,
  ) {
    _entityStateUpdateCallback = callback;
  }

  // Connect to Home Assistant WebSocket
  Future<bool> connect(String accessToken) async {
    try {
      // If already connected and authenticated, return true
      if (_channel != null && _isAuthenticated) {
        return true;
      }

      // Disconnect existing connection if any
      if (_channel != null) {
        disconnect();
      }

      // Store access token for reconnection
      _storedAccessToken = accessToken;

      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();

      // Convert HTTP URL to WebSocket URL
      String wsUrl;
      if (baseUrl.startsWith('https://')) {
        wsUrl = baseUrl.replaceFirst('https://', 'wss://');
      } else {
        wsUrl = baseUrl.replaceFirst('http://', 'ws://');
      }

      final wsUri = Uri.parse('$wsUrl$URL');

      _channel = IOWebSocketChannel.connect(wsUri);
      _isAuthenticated = false;

      // Set up a completer to handle the authentication response
      final completer = Completer<bool>();
      bool authCompleted = false;

      _subscription = _channel!.stream.listen(
        (message) {
          try {
            final data = jsonDecode(message);
            if (data['type'] == 'auth_required') {
              // Send auth message
              final authMessage = {'type': 'auth', 'access_token': accessToken};
              _channel!.sink.add(jsonEncode(authMessage));
            } else if (data['type'] == 'auth_ok') {
              _isAuthenticated = true;
              if (!authCompleted) {
                authCompleted = true;
                completer.complete(true);
              }
            } else if (data['type'] == 'auth_invalid') {
              _isAuthenticated = false;
              if (!authCompleted) {
                authCompleted = true;
                completer.complete(false);
              }
            } else if (data['type'] == 'event') {
              // Check if it's an entity state update event (from subscribe_entities)
              // The event structure for subscribe_entities has 'a' (attributes) at top level
              // Format: {"id": subscription_id, "type": "event", "a": {entity_id: {s: state, a: attrs, ...}}}
              // OR it might be nested in 'event' key for other event types
              bool isEntityStateEvent = false;
              
              // Check for subscribe_entities format: has 'a' key at top level
              if (data.containsKey('a') && _entityStateUpdateCallback != null) {
                // This is a subscribe_entities event - call callback with full event data
                _entityStateUpdateCallback?.call(data);
                isEntityStateEvent = true;
              } else if (data['event'] != null && data['event'] is Map) {
                final eventData = data['event'] as Map<String, dynamic>;
                // Check if nested event has 'a' key (entity state data)
                if (eventData.containsKey('a') &&
                    _entityStateUpdateCallback != null) {
                  // Create a new map with 'a' at top level for consistency
                  final entityEvent = {
                    'id': data['id'],
                    'type': data['type'],
                    'a': eventData['a'],
                  };
                  _entityStateUpdateCallback?.call(entityEvent);
                  isEntityStateEvent = true;
                }
              }

              if (!isEntityStateEvent && data['event'] != null) {
                // This is a regular event (like ZHA events or state_changed)
                final event = data['event'];
                final eventType = event['type']?.toString();
                
                // Check if event_type is in the event data directly (for subscribe_events format)
                // Format: {"event": {"event_type": "state_changed", "data": {"entity_id": "...", "new_state": {...}}}}
                final eventTypeFromData = event['event_type']?.toString();

                // Check if it's a state_changed event - these contain entity state updates
                // state_changed events can come in two formats:
                // 1. event['type'] == 'state_changed' (direct format)
                // 2. event['event_type'] == 'state_changed' (subscribe_events format)
                if ((eventType == 'state_changed' || eventTypeFromData == 'state_changed') && 
                    _entityStateUpdateCallback != null) {
                  // For subscribe_events format, the entity data is in event['data']
                  // For direct format, entity data is in event itself
                  Map<String, dynamic>? stateChangedData;
                  if (event.containsKey('data') && event['data'] is Map) {
                    // subscribe_events format: data is in event['data']
                    stateChangedData = event['data'] as Map<String, dynamic>;
                  } else {
                    // Direct format: data is in event itself
                    stateChangedData = event;
                  }
                  
                  final entityId = stateChangedData?['entity_id']?.toString();
                  final newState = stateChangedData?['new_state'];
                  
                  if (entityId != null && newState != null && newState is Map) {
                    // Create entity update in subscribe_entities format
                    final entityUpdate = {
                      'id': data['id'],
                      'type': 'event',
                      'a': {
                        entityId: {
                          's': newState['state'],
                          'a': newState['attributes'] ?? {},
                          'c': newState['context'],
                          'lc': newState['last_changed'],
                        }
                      }
                    };
                    _entityStateUpdateCallback?.call(entityUpdate);
                    isEntityStateEvent = true;
                  }
                }
                
                // Check if it's a ZHA event and call callback if registered
                if (eventType == 'raw_device_initialized' ||
                    eventType == 'device_fully_initialized') {
                  _zhaEventCallback?.call(event);
                }
              }
            } else if (data['id'] != null) {
              // This is a response to a command
              final messageId = data['id'];
              final completer = _pendingResponses.remove(messageId);
              if (completer != null) {
                _pendingMessages--;
                completer.complete(data);
              }
            }
          } catch (e) {
            if (!authCompleted) {
              authCompleted = true;
              completer.complete(false);
            }
          }
        },
        onError: (error) {
          if (!authCompleted) {
            authCompleted = true;
            completer.complete(false);
          }
        },
        onDone: () {
          _isAuthenticated = false;
          if (!authCompleted) {
            authCompleted = true;
            completer.complete(false);
          }
        },
      );

      // Wait for authentication with timeout
      return await completer.future.timeout(
        Duration(seconds: PENDING_MSG_PEAK_TIME),
        onTimeout: () {
          return false;
        },
      );
    } catch (e) {
      return false;
    }
  }

  // Send WebSocket command
  Future<Map<String, dynamic>?> sendCommand(
    String type,
    Map<String, dynamic> data,
  ) async {
    // If not connected or authenticated, try to connect first
    if (_channel == null || !_isAuthenticated) {
      if (_storedAccessToken != null && _storedAccessToken!.isNotEmpty) {
        final connected = await connect(_storedAccessToken!);
        if (!connected) {
          return null;
        }
      } else {
        // Try to get access token from SharedPreferences
        try {
          final accessToken = await _getAccessToken();
          if (accessToken != null && accessToken.isNotEmpty) {
            final connected = await connect(accessToken);
            if (!connected) {
              return null;
            }
          } else {
            return null;
          }
        } catch (e) {
          return null;
        }
      }
    }

    // Check pending message limit
    if (_pendingMessages >= PENDING_MSG_PEAK) {
      return null;
    }

    try {
      final messageId = _messageId++;

      // Check if data already contains 'id' and 'type' (for specific payload formats like get_states)
      Map<String, dynamic> message;
      if (data.containsKey('id') && data.containsKey('type')) {
        // Use the data as-is for specific payload formats
        message = Map<String, dynamic>.from(data);
        message['id'] = messageId; // Override with our message ID for tracking
      } else {
        // Use the original format for other commands
        message = {'id': messageId, 'type': type, ...data};
      }

      _channel!.sink.add(jsonEncode(message));
      _pendingMessages++;

      // Set up a completer to handle the response
      final completer = Completer<Map<String, dynamic>?>();
      _pendingResponses[messageId] = completer;

      // Wait for response with timeout
      return await completer.future.timeout(
        Duration(seconds: PENDING_MSG_PEAK_TIME),
        onTimeout: () {
          _pendingResponses.remove(messageId);
          _pendingMessages--;
          return null;
        },
      );
    } catch (e) {
      _pendingMessages--;
      return null;
    }
  }

  // Update core configuration
  Future<Map<String, dynamic>> updateCoreConfig(Map<String, dynamic> configData) async {
    // Send the config data directly as parameters, not wrapped in 'data'
    final response = await sendCommand('config/core/update', configData);

    if (response != null) {
      if (response['success'] == true) {
        return {'success': true};
      } else {
        // Return error details if available
        final error = response['error'];
        if (error != null) {
          return {
            'success': false,
            'error': error is Map ? error : {'message': error.toString()}
          };
        }
        return {'success': false, 'error': {'message': 'Unknown error'}};
      }
    } else {
      return {'success': false, 'error': {'message': 'No response from server'}};
    }
  }

  // Call a Home Assistant service (e.g., light.turn_on, light.turn_off)
  Future<Map<String, dynamic>?> callService(
    String domain,
    String service,
    Map<String, dynamic>? serviceData,
  ) async {
    final data = {
      'domain': domain,
      'service': service,
      if (serviceData != null) 'service_data': serviceData,
    };
    final response = await sendCommand('call_service', data);
    return response;
  }

  // Get WebSocket channel for external event listeners
  WebSocketChannel? getChannel() {
    return _channel;
  }

  // Set callback for ZHA events
  void setZhaEventCallback(void Function(Map<String, dynamic>) callback) {
    _zhaEventCallback = callback;
  }

  // Clear callback for ZHA events
  void clearZhaEventCallback() {
    _zhaEventCallback = null;
  }

  // Get message stream for external event listeners
  Stream? getStream() {
    return _channel?.stream;
  }

  // Get access token from SharedPreferences
  Future<String?> _getAccessToken() async {
    try {
      final serverManager = ServerManager();
      final selectedServer = serverManager.selectedServer;
      if (selectedServer == null) {
        return null;
      }

      final prefs = await SharedPreferences.getInstance();
      final serverKey =
          '${selectedServer.ipAddress}_${selectedServer.port ?? 8123}';
      return prefs.getString('${serverKey}_access_token');
    } catch (e) {
      return null;
    }
  }

  // Close WebSocket connection
  void disconnect() {
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _channel = null;
    _pendingMessages = 0;
    _isAuthenticated = false;
    _storedAccessToken = null;

    // Complete all pending responses with null
    for (final completer in _pendingResponses.values) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
    }
    _pendingResponses.clear();
  }
}

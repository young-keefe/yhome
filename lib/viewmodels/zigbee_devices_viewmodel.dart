import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';

class ZigbeeDevice {
  final String id;
  final String name;
  final String? manufacturer;
  final String? model;
  final String? state;
  final bool isPairing;
  final String? deviceType;

  // Flow data fields
  final String? flowId;
  final String? handler;
  final Map<String, dynamic>? context;
  final String? stepId;

  ZigbeeDevice({
    required this.id,
    required this.name,
    this.manufacturer,
    this.model,
    this.state,
    this.isPairing = false,
    this.deviceType,
    this.flowId,
    this.handler,
    this.context,
    this.stepId,
  });

  factory ZigbeeDevice.fromJson(Map<String, dynamic> json) {
    return ZigbeeDevice(
      id: json['device_reg_id']?.toString() ?? json['ieee']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Unknown Device',
      manufacturer: json['manufacturer']?.toString(),
      model: json['model']?.toString(),
      state: json['state']?.toString(),
      isPairing:
          json['state']?.toString() == 'initializing' ||
          json['state']?.toString() == 'pairing',
      deviceType: json['device_type']?.toString(),
      flowId: json['flow_id']?.toString(),
      handler: json['handler']?.toString(),
      context: json['context'] as Map<String, dynamic>?,
      stepId: json['step_id']?.toString(),
    );
  }
}

class ZigbeeDevicesViewModel extends ChangeNotifier {
  bool _isLoading = false;
  bool _isScanning = false;
  String? _errorMessage;
  List<ZigbeeDevice> _devices = [];
  HomeAssistantWebSocket? _websocket;
  Timer? _monitorTimer;
  String? _accessToken;
  int _pollCount = 0;
  static const int _maxPolls = 60; // 60 * 3 seconds = 180 seconds

  bool get isLoading => _isLoading;
  bool get isScanning => _isScanning;
  String? get errorMessage => _errorMessage;
  List<ZigbeeDevice> get devices => _devices;

  /// Start scanning for Zigbee devices using WebSocket
  Future<void> startScanning(String accessToken) async {
    _accessToken = accessToken;
    _isScanning = true;
    _isLoading = true;
    _errorMessage = null;
    _devices = [];
    _pollCount = 0;
    notifyListeners();

    try {
      // Initialize WebSocket connection
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) {
        _isScanning = false;
        _isLoading = false;
        _errorMessage = 'Failed to connect to WebSocket';
        notifyListeners();
        return;
      }

      _websocket = websocket;

      // Step 1: Subscribe to ZHA events
      final subscribeResponse = await websocket.sendCommand(
        'subscribe_events',
        {'id': 7, 'type': 'subscribe_events', 'event_type': 'zha_event'},
      );

      // Step 2: Set up WebSocket event listener
      _setupWebSocketEventListener(websocket);

      // Step 3: Permit devices for 180 seconds
      final permitResponse = await websocket.sendCommand('zha/devices/permit', {
        'id': 8,
        'type': 'zha/devices/permit',
        'duration': 180,
      });

      if (permitResponse != null && permitResponse['success'] == true) {
        _isLoading = false;
        notifyListeners();

        // Start monitoring for device events
        _monitorDeviceEvents(websocket);
      } else {
        // If permit fails, fetch discovered integrations instead
        await _fetchDiscoveredIntegrations(websocket, accessToken);
      }
    } catch (e) {
      _isScanning = false;
      _isLoading = false;
      _errorMessage = 'Failed to scan for devices: $e';
      notifyListeners();
    }
  }

  void _setupWebSocketEventListener(HomeAssistantWebSocket websocket) {
    // Register callback for ZHA events
    websocket.setZhaEventCallback((event) {
      final eventType = event['type']?.toString();
        if (eventType == 'device_fully_initialized') {
        final deviceInfo = event['device_info'];
        if (deviceInfo != null) {
          final manufacturer = deviceInfo['manufacturer']?.toString() ?? '';
          final model = deviceInfo['model']?.toString() ?? '';
          final name = deviceInfo['name']?.toString();
          final ieee = deviceInfo['ieee']?.toString() ?? '';
            final deviceId = deviceInfo['device_reg_id']?.toString() ?? '';
          final deviceType = deviceInfo['device_type']?.toString();
          final state = eventType == 'device_fully_initialized'
              ? 'loaded'
              : 'initializing';

          // Filter out Coordinator devices
          if (deviceType?.toLowerCase() == 'coordinator') {
            return;
          }
            if (deviceId.isNotEmpty) {
          final deviceName = name ?? '$manufacturer $model';

          // Check if device already exists
              final existingIndex = _devices.indexWhere((d) => d.id == deviceId);
          if (existingIndex >= 0) {
            // Update existing device
            _devices[existingIndex] = ZigbeeDevice(
                  id: deviceId ?? ieee,
              name: deviceName,
              manufacturer: manufacturer,
              model: model,
              state: state,
              isPairing: state == 'initializing',
              deviceType: deviceType,
            );
          } else {
            // Add new device
            _devices.add(
              ZigbeeDevice(
                    id: deviceId ?? ieee,
                name: deviceName,
                manufacturer: manufacturer,
                model: model,
                state: state,
                isPairing: state == 'initializing',
                deviceType: deviceType,
              ),
            );
          }
          notifyListeners();
            }
        }
      }
    });
  }

  void _monitorDeviceEvents(HomeAssistantWebSocket websocket) {
    // Poll for device list every 3 seconds
    _monitorTimer?.cancel();
    _monitorTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      _pollCount++;

      if (_pollCount >= _maxPolls) {
        timer.cancel();
        _isScanning = false;
        notifyListeners();
        return;
      }

      try {
        // Get list of ZHA devices
        final response = await websocket.sendCommand('zha/devices', {
          'id': 9,
          'type': 'zha/devices',
        });

        if (response != null && response['success'] == true) {
          final devicesList = response['result'] as List<dynamic>?;

          if (devicesList != null) {
            // Update device list with current devices, filtering out Coordinator devices
            final updatedDevices = devicesList
                .map((device) {
                  return ZigbeeDevice.fromJson(device as Map<String, dynamic>);
                })
                .where((device) {
                  // Filter out Coordinator devices
                  return device.deviceType?.toLowerCase() != 'coordinator';
                })
                .toList();

            // Merge with existing devices (keep devices discovered via events)
            final existingIds = _devices.map((d) => d.id).toSet();
            for (final device in updatedDevices) {
              if (!existingIds.contains(device.id)) {
                _devices.add(device);
              } else {
                // Update existing device state
                final index = _devices.indexWhere((d) => d.id == device.id);
                if (index >= 0) {
                  _devices[index] = device;
                }
              }
            }

            notifyListeners();
          }
        } else {
          _devices = [];
          notifyListeners();
        }
      } catch (e) {
        // Error polling devices
      }
    });
  }

  /// Stop scanning for devices
  void stopScanning() {
    _monitorTimer?.cancel();
    _monitorTimer = null;
    _websocket?.clearZhaEventCallback();
    _isScanning = false;
    notifyListeners();
  }

  /// Refresh the device list
  Future<void> refreshDevices() async {
    if (_accessToken == null || _websocket == null) {
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response = await _websocket!.sendCommand('zha/devices', {
        'id': 10,
        'type': 'zha/devices',
      });

      if (response != null && response['success'] == true) {
        final devicesList = response['result'] as List<dynamic>?;
        if (devicesList != null) {
          _devices = devicesList
              .map(
                (device) =>
                    ZigbeeDevice.fromJson(device as Map<String, dynamic>),
              )
              .where((device) {
                // Filter out Coordinator devices
                return device.deviceType?.toLowerCase() != 'coordinator';
              })
              .toList();
        }
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = 'Failed to refresh devices: $e';
      notifyListeners();
    }
  }

  /// Fetch discovered integrations and show ZHA devices first
  Future<void> fetchDiscoveredIntegrations() async {
    if (_accessToken == null) {
      return;
    }

    final accessToken = _accessToken!;

    // Create a new WebSocket connection for fetching discovered integrations
    final websocket = HomeAssistantWebSocket();
    final connected = await websocket.connect(accessToken);
    if (!connected) {
      _errorMessage = 'Failed to connect to WebSocket';
      notifyListeners();
      return;
    }

    await _fetchDiscoveredIntegrations(websocket, accessToken);
  }

  /// Internal method to fetch discovered integrations
  Future<void> _fetchDiscoveredIntegrations(
    HomeAssistantWebSocket websocket,
    String accessToken,
  ) async {
    try {
      // Send config_entries/flow/progress command
      final response = await websocket.sendCommand(
        'config_entries/flow/progress',
        {'id': 11, 'type': 'config_entries/flow/progress'},
      );

      if (response != null && response['success'] == true) {
        try {
          final result = response['result'] as List<dynamic>?;

          // Parse flows and extract device information
          final List<ZigbeeDevice> discoveredDevices = [];

          if (result != null) {
            for (final flow in result) {
              try {
                final handler = flow['handler']?.toString() ?? '';
                final context = flow['context'] as Map<String, dynamic>?;
                final titlePlaceholders =
                    context?['title_placeholders'] as Map<String, dynamic>?;

                // Extract device name from title_placeholders
                final name =
                    titlePlaceholders?['name']?.toString() ??
                    titlePlaceholders?['host']?.toString() ??
                    handler;

                final flowId = flow['flow_id']?.toString() ?? '';
                final stepId = flow['step_id']?.toString();

                // Only add devices with handler "zha"
                if (handler.toLowerCase() != 'zha') {
                  continue;
                }

                // Create device from flow data with all flow information
                final device = ZigbeeDevice(
                  id: flowId.isNotEmpty ? flowId : name,
                  name: name,
                  manufacturer: handler,
                  state: 'available',
                  isPairing: false,
                  flowId: flowId,
                  handler: handler,
                  context: context,
                  stepId: stepId,
                );

                discoveredDevices.add(device);
              } catch (e) {
                // Error parsing flow
              }
            }
          }

          _devices = discoveredDevices;
          _isScanning = false;
          _isLoading = false;
          _errorMessage = null;
          notifyListeners();

          // Disconnect WebSocket after fetching
          websocket.disconnect();
        } catch (e) {
          _isScanning = false;
          _isLoading = false;
          _errorMessage = 'Failed to parse discovered data';
          notifyListeners();
          websocket.disconnect();
        }
      } else {
        _isScanning = false;
        _isLoading = false;
        _errorMessage = 'Failed to fetch discovered devices';
        notifyListeners();
        websocket.disconnect();
      }
    } catch (e) {
      _isScanning = false;
      _isLoading = false;
      _errorMessage = 'Network error: ${e.toString()}';
      notifyListeners();
    }
  }

  /// Clear error message
  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  /// Get flow status from API
  Future<Map<String, dynamic>?> getFlowStatus(
    String flowId,
    String accessToken,
  ) async {
    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final confirmUrl = '$baseUrl/api/config/config_entries/flow/$flowId';

      final response = await http
          .get(
            Uri.parse(confirmUrl),
            headers: {
              'accept': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);

        // Check for "Invalid flow specified" error message
        if (responseData['message']?.toString() == 'Invalid flow specified') {
          return {'error': 'Invalid flow specified'};
        }

        return responseData;
      } else {
        return {'error': 'Failed to get flow status: ${response.statusCode}'};
      }
    } catch (e) {
      return {'error': 'Error: ${e.toString()}'};
    }
  }

  /// Submit menu selection
  Future<Map<String, dynamic>?> submitMenuSelection(
    String flowId,
    String selectedOption,
    String accessToken,
  ) async {
    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final submitUrl = '$baseUrl/api/config/config_entries/flow/$flowId';

      final payload = {'next_step_id': selectedOption};

      final response = await http
          .post(
            Uri.parse(submitUrl),
            headers: {
              'accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(minutes: 2));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        return {'error': 'Failed to submit menu selection: ${response.statusCode}'};
      }
    } catch (e) {
      return {'error': 'Error: ${e.toString()}'};
    }
  }

  /// Extract host information from device data
  String extractHostFromDevice(ZigbeeDevice device) {
    // Try to extract host from context title_placeholders
    if (device.context != null) {
      final titlePlaceholders =
          device.context!['title_placeholders'] as Map<String, dynamic>?;
      if (titlePlaceholders != null) {
        final host = titlePlaceholders['host']?.toString();
        if (host != null && host.isNotEmpty) {
          return host;
        }
      }
    }

    // Fallback to handler or device name
    return device.handler ?? device.name;
  }

  /// Format menu options: replace underscores with spaces and capitalize
  List<String> formatMenuOptions(List<dynamic> menuOptions) {
    return menuOptions.map((option) {
      final optionStr = option.toString();
      final formatted = optionStr.replaceAll('_', ' ');
      return formatted
          .split(' ')
          .map((word) {
            if (word.isEmpty) return word;
            return word[0].toUpperCase() + word.substring(1).toLowerCase();
          })
          .join(' ');
    }).toList();
  }

  /// Poll for form_new_network progress
  /// Returns a map with 'type' and 'result' keys, or null on error
  Future<Map<String, dynamic>?> pollFormNewNetworkProgress(
    String flowId,
    String accessToken,
  ) async {
    final serverManager = ServerManager();
    final baseUrl = serverManager.getApiBaseUrl();
    final flowUrl = '$baseUrl/api/config/config_entries/flow/$flowId';

    const maxWaitTime = Duration(seconds: 90); // Maximum 90 seconds
    const pollInterval = Duration(seconds: 2); // Poll every 2 seconds
    final startTime = DateTime.now();

    try {
      while (DateTime.now().difference(startTime) < maxWaitTime) {
        // Poll flow status using GET request
        final response = await http
            .get(
              Uri.parse(flowUrl),
              headers: {
                'accept': 'application/json',
                'Authorization': 'Bearer $accessToken',
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final responseData = jsonDecode(response.body);
          final type = responseData['type']?.toString();
          final stepId = responseData['step_id']?.toString();

          // Check if progress is complete
          if (type == 'show_progress_done') {
            final nextStepId = responseData['next_step_id']?.toString();

            // Advance to next step (create_entry) with empty POST
            if (nextStepId == 'create_entry') {
              return await advanceToCreateEntry(flowId, accessToken);
            }
            return responseData;
          }

          // Check if we've reached create_entry directly
          if (type == 'create_entry') {
            return responseData;
          }

          // Still in progress, wait before next poll
          if (type == 'show_progress' || type == 'progress') {
            await Future.delayed(pollInterval);
            continue;
          }

          // Unexpected response type
          return {'error': 'Unexpected flow type: $type'};
        } else if (response.statusCode == 404) {
          // Flow not found - may have been aborted
          return {'error': 'Flow not found - setup may have been aborted'};
        } else {
          // Error response
          return {'error': 'Error polling progress: ${response.statusCode}'};
        }
      }

      // Check if we timed out
      return {'error': 'Network formation timeout - please try again'};
    } catch (e) {
      return {'error': 'Error polling progress: ${e.toString()}'};
    }
  }

  /// Advance to create_entry step with empty POST
  Future<Map<String, dynamic>?> advanceToCreateEntry(
    String flowId,
    String accessToken,
  ) async {
    final serverManager = ServerManager();
    final baseUrl = serverManager.getApiBaseUrl();
    final flowUrl = '$baseUrl/api/config/config_entries/flow/$flowId';

    try {
      // POST with empty body to advance to create_entry
      final response = await http
          .post(
            Uri.parse(flowUrl),
            headers: {
              'accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode({}), // Empty body
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        return {'error': 'Failed to advance to create_entry: ${response.statusCode}'};
      }
    } catch (e) {
      return {'error': 'Error advancing to create_entry: ${e.toString()}'};
    }
  }

  /// Get device ID from entry ID
  Future<String?> getDeviceIdFromEntryId(
    String entryId,
    String accessToken,
  ) async {
    try {
      // Connect to WebSocket
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) {
        return null;
      }

      try {
        // Get all devices
        final devicesResponse = await websocket.sendCommand(
          'config/device_registry/list',
          {'id': 1, 'type': 'config/device_registry/list'},
        );

        if (devicesResponse != null && devicesResponse['success'] == true) {
          final devicesList = devicesResponse['result'] as List<dynamic>?;

          if (devicesList != null) {
            // Filter devices where entry_id is in config_entries array
            for (final device in devicesList) {
              final deviceData = device as Map<String, dynamic>;
              final configEntries =
                  deviceData['config_entries'] as List<dynamic>?;

              if (configEntries != null && configEntries.contains(entryId)) {
                // Found device associated with this entry_id
                final deviceId = deviceData['id']?.toString();
                return deviceId;
              }
            }
          }
        }
      } finally {
        websocket.disconnect();
      }
    } catch (e) {
      // Error getting device - return null to continue without device ID
    }

    return null;
  }

  @override
  void dispose() {
    stopScanning();
    _websocket?.disconnect();
    super.dispose();
  }
}

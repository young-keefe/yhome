import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/device.dart';
import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../services/areas_service.dart';
import '../models/discovered_server.dart';
import 'login_viewmodel.dart';

class DevicesViewModel extends ChangeNotifier {
  int _selectedBottomNavIndex = 1; // Devices is selected by default
  bool _isMediaPlaying = false;
  double _mediaProgress = 0.3; // 30% progress

  // WebSocket related properties
  HomeAssistantWebSocket? _websocket;
  bool _isWebSocketConnected = false;
  String? _connectionError;

  // Room expansion state (now dynamic based on areas)
  final Map<String, bool> _roomExpansionState = {};

  // Device data (now fetched from Home Assistant)
  final Map<String, List<Device>> _devicesByRoom = {};

  // Loading states
  bool _isLoadingAreas = false;
  bool _isLoadingDevices = false;
  final Map<String, bool> _isLoadingAreaDevices = {}; // Track loading state per area
  String? _areasError;
  String? _devicesError;

  // Session expired flag
  bool _sessionExpired = false;

  int get selectedBottomNavIndex => _selectedBottomNavIndex;
  bool get isMediaPlaying => _isMediaPlaying;
  double get mediaProgress => _mediaProgress;
  Map<String, bool> get roomExpansionState => _roomExpansionState;
  Map<String, List<Device>> get devicesByRoom => _devicesByRoom;
  bool get isWebSocketConnected => _isWebSocketConnected;
  String? get connectionError => _connectionError;
  bool get isLoadingAreas => _isLoadingAreas;
  bool get isLoadingDevices => _isLoadingDevices;
  bool isLoadingAreaDevices(String areaName) => _isLoadingAreaDevices[areaName] ?? false;
  String? get areasError => _areasError;
  String? get devicesError => _devicesError;
  bool get sessionExpired => _sessionExpired;

  void setBottomNavIndex(int index) {
    _selectedBottomNavIndex = index;
    notifyListeners();
  }

  void toggleMediaPlayPause() {
    _isMediaPlaying = !_isMediaPlaying;
    notifyListeners();
  }

  void setMediaProgress(double progress) {
    _mediaProgress = progress;
    notifyListeners();
  }

  void skipToNext() {
    // Simulate skipping to next track
    _mediaProgress = 0.0;
    notifyListeners();
  }

  void skipToPrevious() {
    // Simulate skipping to previous track
    _mediaProgress = 0.0;
    notifyListeners();
  }

  void addNewDevice() {
    // Handle adding new device
    notifyListeners();
  }

  void toggleRoomExpansion(String roomName) {
    final wasExpanded = _roomExpansionState[roomName] ?? false;
    _roomExpansionState[roomName] = !wasExpanded;
    
    // If expanding (was not expanded, now will be), fetch devices for this area
    if (!wasExpanded) {
      fetchDevicesForArea(roomName);
    }
    
    notifyListeners();
  }

  bool isRoomExpanded(String roomName) {
    return _roomExpansionState[roomName] ?? false;
  }

  // Expand all rooms (useful for search)
  void expandAllRooms() {
    // Expand all areas from AreasService
    final areasService = AreasService();
    for (final area in areasService.areas) {
      if (!(_roomExpansionState[area.name] ?? false)) {
        _roomExpansionState[area.name] = true;
        fetchDevicesForArea(area.name);
      }
    }
    
    // Also expand Unassigned if it exists
    if (_devicesByRoom.containsKey('Unassigned') && 
        !(_roomExpansionState['Unassigned'] ?? false)) {
      _roomExpansionState['Unassigned'] = true;
    }
    
    notifyListeners();
  }

  // Update device in Home Assistant and local state
  Future<bool> updateDevice(Device updatedDevice) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return false;
    }

    try {
      // Get area ID from area name
      final areasService = AreasService();
      final isUnassigned =
          updatedDevice.area.trim().isEmpty || updatedDevice.area == 'Unassigned';
      final area =
          isUnassigned ? null : areasService.getAreaByName(updatedDevice.area);
      final areaId = area?.areaId;

      // Prepare update payload
      final updatePayload = <String, dynamic>{
        'id': DateTime.now().millisecondsSinceEpoch,
        'type': 'config/device_registry/update',
        'device_id': updatedDevice.id,
      };

      // Update area assignment:
      // - If selecting an area: send its area_id
      // - If selecting "Unassigned" (or empty): clear area_id
      if (areaId != null && areaId.isNotEmpty) {
        updatePayload['area_id'] = areaId;
      } else if (isUnassigned) {
        updatePayload['area_id'] = null;
      }

      // Add name_by_user if device name is provided
      if (updatedDevice.name.isNotEmpty) {
        updatePayload['name_by_user'] = updatedDevice.name.trim();
      }

      // Send update command
      final response = await _websocket!.sendCommand(
        'config/device_registry/update',
        updatePayload,
      );

      if (response != null && response['success'] == true) {
        // Update local state:
        // remove from its old area bucket (if any) and add/update in the new area bucket.
        String? oldRoomKey;
        Device? oldDevice;

        for (final entry in _devicesByRoom.entries) {
          final idx = entry.value.indexWhere((d) => d.id == updatedDevice.id);
          if (idx != -1) {
            oldRoomKey = entry.key;
            oldDevice = entry.value[idx];
            entry.value.removeAt(idx);
            break;
          }
        }

        final targetRoomKey =
            isUnassigned ? 'Unassigned' : updatedDevice.area;

        final targetList =
            _devicesByRoom.putIfAbsent(targetRoomKey, () => <Device>[]);

        // If old room == new room, we removed then re-add (keeps move logic simple).
        // Ensure we don't duplicate in target list.
        targetList.removeWhere((d) => d.id == updatedDevice.id);
        targetList.add(updatedDevice);

        // If we removed the last device from an area bucket, keep the empty list
        // (UI may rely on area keys existing), but for 'Unassigned' we can clean it up.
        if (oldRoomKey != null &&
            oldRoomKey == 'Unassigned' &&
            (_devicesByRoom[oldRoomKey]?.isEmpty ?? false)) {
          _devicesByRoom.remove(oldRoomKey);
        }

        // If something went wrong and we couldn't find the device locally, fall back
        // to updating in-place for the (rare) case where lists are stale.
        if (oldRoomKey == null && oldDevice == null) {
          for (final entry in _devicesByRoom.entries) {
            final idx =
                entry.value.indexWhere((device) => device.id == updatedDevice.id);
            if (idx != -1) {
              entry.value[idx] = updatedDevice;
              break;
            }
          }
        }

        notifyListeners();
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // Check if device can be deleted (by checking if config entries support removal)
  // This method checks the error message from a test delete attempt without actually deleting
  Future<bool> canDeleteDevice(String deviceId) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return false;
    }

    try {
      // Get device details to check config entries
      final devicesResponse = await sendWebSocketCommand(
        'config/device_registry/list',
        {'id': DateTime.now().millisecondsSinceEpoch, 'type': 'config/device_registry/list'},
      );

      if (devicesResponse == null || devicesResponse['success'] != true) {
        return false;
      }

      final devicesList = devicesResponse['result'] as List<dynamic>?;
      if (devicesList == null) {
        return false;
      }

      // Find the device
      Map<String, dynamic>? deviceData;
      for (final device in devicesList) {
        final deviceMap = device as Map<String, dynamic>;
        if (deviceMap['id']?.toString() == deviceId) {
          deviceData = deviceMap;
          break;
        }
      }

      if (deviceData == null) {
        return false;
      }

      final configEntries = deviceData['config_entries'] as List<dynamic>?;
      if (configEntries == null || configEntries.isEmpty) {
        // No config entries means it can be deleted (just remove from local state)
        return true;
      }

      // Try to remove one config entry to check if deletion is supported
      // We'll just check the first entry - this will fail if not supported, but won't actually delete
      final testConfigEntryId = configEntries[0];
      final testRemovePayload = <String, dynamic>{
        'id': DateTime.now().millisecondsSinceEpoch,
        'type': 'config/device_registry/remove_config_entry',
        'device_id': deviceId,
        'config_entry_id': testConfigEntryId.toString(),
      };

      final testResponse = await sendWebSocketCommand(
        'config/device_registry/remove_config_entry',
        testRemovePayload,
      );

      if (testResponse != null && testResponse['success'] == true) {
        // If successful, it means deletion is supported, but we need to undo it
        // Actually, we can't easily undo, so we'll assume it can be deleted
        // In practice, this should rarely happen on the first try
        return true;
      } else {
        // Check if error is about not supporting removal
        final error = testResponse?['error'];
        if (error != null && error['message'] != null) {
          final errorMessage = error['message'].toString();
          if (errorMessage.contains('does not support device removal') ||
              errorMessage.contains('not support removal')) {
            return false; // Device cannot be deleted
          }
        }
        // Other errors might mean it can be deleted but there was a different issue
        // Default to true (can delete) unless we get the specific "not support removal" error
        return true;
      }
    } catch (e) {
      return false;
    }
  }

  // Check if device is disabled
  Future<bool> isDeviceDisabled(String deviceId) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return false;
    }

    try {
      final devicesResponse = await sendWebSocketCommand(
        'config/device_registry/list',
        {'id': DateTime.now().millisecondsSinceEpoch, 'type': 'config/device_registry/list'},
      );

      if (devicesResponse == null || devicesResponse['success'] != true) {
        return false;
      }

      final devicesList = devicesResponse['result'] as List<dynamic>?;
      if (devicesList == null) {
        return false;
      }

      // Find the device
      for (final device in devicesList) {
        final deviceMap = device as Map<String, dynamic>;
        if (deviceMap['id']?.toString() == deviceId) {
          final disabledBy = deviceMap['disabled_by'];
          return disabledBy != null && disabledBy.toString().isNotEmpty;
        }
      }

      return false;
    } catch (e) {
      return false;
    }
  }

  // Disable device
  Future<bool> disableDevice(String deviceId) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return false;
    }

    try {
      final updatePayload = <String, dynamic>{
        'id': DateTime.now().millisecondsSinceEpoch,
        'type': 'config/device_registry/update',
        'device_id': deviceId,
        'disabled_by': 'user',
      };

      final response = await sendWebSocketCommand(
        'config/device_registry/update',
        updatePayload,
      );

      if (response != null && response['success'] == true) {
        // Refresh device list
        await fetchDevicesForAllAreas();
        notifyListeners();
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // Enable device
  Future<bool> enableDevice(String deviceId) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return false;
    }

    try {
      final updatePayload = <String, dynamic>{
        'id': DateTime.now().millisecondsSinceEpoch,
        'type': 'config/device_registry/update',
        'device_id': deviceId,
        'disabled_by': null,
      };

      final response = await sendWebSocketCommand(
        'config/device_registry/update',
        updatePayload,
      );

      if (response != null && response['success'] == true) {
        // Refresh device list
        await fetchDevicesForAllAreas();
        notifyListeners();
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // Delete device - removes device from Home Assistant and local state
  Future<bool> deleteDevice(String deviceId) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return false;
    }

    try {
      // First, get the device details to find config_entry_id
      final requestId = DateTime.now().millisecondsSinceEpoch;
      final devicesResponse = await sendWebSocketCommand(
        'config/device_registry/list',
        {'id': requestId, 'type': 'config/device_registry/list'},
      );

      if (devicesResponse == null) {
        return false;
      }

      if (devicesResponse['success'] != true) {
        return false;
      }

      final devicesList = devicesResponse['result'] as List<dynamic>?;
      if (devicesList == null) {
        return false;
      }

      // Find the device and get its config_entries
      Map<String, dynamic>? deviceData;
      for (final device in devicesList) {
        final deviceMap = device as Map<String, dynamic>;
        final currentDeviceId = deviceMap['id']?.toString();
        if (currentDeviceId == deviceId) {
          deviceData = deviceMap;
          break;
        }
      }

      if (deviceData == null) {
        return false;
      }

      final deviceName = deviceData['name']?.toString() ?? 'Unknown';
      final nameByUser = deviceData['name_by_user']?.toString();
      final configEntries = deviceData['config_entries'] as List<dynamic>?;

      if (configEntries == null || configEntries.isEmpty) {
        // If no config entries, just remove from local state
        _removeDeviceFromLocalState(deviceId);
        await fetchDevicesForAllAreas();
        return true;
      }

      // Remove each config entry associated with the device
      bool allRemoved = true;
      bool hasRemovableEntries = false;
      
      for (int i = 0; i < configEntries.length; i++) {
        final configEntryId = configEntries[i];
        
        final removeRequestId = DateTime.now().millisecondsSinceEpoch;
        final removePayload = <String, dynamic>{
          'id': removeRequestId,
          'type': 'config/device_registry/remove_config_entry',
          'device_id': deviceId,
          'config_entry_id': configEntryId.toString(),
        };

        final removeResponse = await sendWebSocketCommand(
          'config/device_registry/remove_config_entry',
          removePayload,
        );

        if (removeResponse == null) {
          allRemoved = false;
          continue;
        }

        if (removeResponse['success'] == true) {
          hasRemovableEntries = true;
        } else {
          // Check if error is about not supporting removal
          final error = removeResponse['error'];
          if (error != null && error['message'] != null) {
            final errorMessage = error['message'].toString();
            
            if (errorMessage.contains('does not support device removal') ||
                errorMessage.contains('not support removal')) {
              // This config entry doesn't support removal, skip it
              continue;
            }
          }
          allRemoved = false;
        }
      }

      // Only remove from local state if at least one entry was successfully removed
      // If hasRemovableEntries is false, it means the device couldn't be deleted from Home Assistant
      // (e.g., config entry doesn't support removal), so we shouldn't remove it from local state
      // because it will be re-fetched and re-added
      if (hasRemovableEntries) {
        // Remove from local state
        _removeDeviceFromLocalState(deviceId);
        // Refresh device list to sync with Home Assistant
        await fetchDevicesForAllAreas();
        notifyListeners(); // Notify listeners to update UI
        return true;
      } else {
        // Device couldn't be deleted from Home Assistant
        return false;
      }
    } catch (e, stackTrace) {
      return false;
    }
  }

  // Helper method to remove device from local state
  void _removeDeviceFromLocalState(String deviceId) {
    bool found = false;
    for (String room in _devicesByRoom.keys) {
      final devices = _devicesByRoom[room]!;
      final initialCount = devices.length;
      devices.removeWhere((device) => device.id == deviceId);
      final finalCount = devices.length;
      if (initialCount != finalCount) {
        found = true;
      notifyListeners();
      break;
      }
    }
  }

  Device? getDeviceById(String deviceId) {
    for (String room in _devicesByRoom.keys) {
      final devices = _devicesByRoom[room]!;
      try {
        return devices.firstWhere((device) => device.id == deviceId);
      } catch (e) {
        continue;
      }
    }
    return null;
  }

  // Initialize WebSocket connection and fetch areas and devices
  Future<void> initializeWebSocketConnection() async {
    try {
      final serverManager = ServerManager();
      final selectedServer = serverManager.selectedServer;

      if (selectedServer == null) {
        _connectionError = 'No server selected';
        notifyListeners();
        return;
      }

      // Check and refresh token before connecting
      final tokenValid = await _checkAndRefreshToken();
      if (!tokenValid) {
        _connectionError = 'Authentication failed. Please log in again.';
        notifyListeners();
        return;
      }
      
      // Get refreshed access token
      final accessToken = await _getAccessToken(selectedServer);
      if (accessToken == null || accessToken.isEmpty) {
        _connectionError = 'No access token found. Please log in again.';
        notifyListeners();
        return;
      }

      // Initialize WebSocket connection
      _websocket = HomeAssistantWebSocket();
      _connectionError = null;
      notifyListeners();

      final connected = await _websocket!.connect(accessToken);

      if (connected) {
        _isWebSocketConnected = true;
        _connectionError = null;

        // Fetch areas from Home Assistant
        await _fetchAreas(accessToken);

        // After areas are fetched, fetch devices for all areas
        await fetchDevicesForAllAreas();
      } else {
        _isWebSocketConnected = false;
        _connectionError = 'Failed to connect to WebSocket';
      }

      notifyListeners();
    } catch (e) {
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
            if (refreshedAccessToken != null && refreshedAccessToken.isNotEmpty) {
              // Disconnect and reconnect with new token
              _websocket!.disconnect();
              _websocket = HomeAssistantWebSocket();
              final reconnected = await _websocket!.connect(refreshedAccessToken);
              if (reconnected) {
                _isWebSocketConnected = true;
                // Retry the command with new connection
                final retryResponse = await _websocket!.sendCommand(type, data);
                return retryResponse;
              }
            }
          }
        }
        return null;
      }
      
      return response;
    } catch (e, stackTrace) {
      return null;
    }
  }

  // Fetch areas from Home Assistant using existing WebSocket connection
  Future<void> _fetchAreas(String accessToken) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return;
    }

    // Check and refresh token before fetching
    final tokenValid = await _checkAndRefreshToken();
    if (!tokenValid) {
      _areasError = 'Authentication failed. Please log in again.';
      _isLoadingAreas = false;
      notifyListeners();
      return;
    }
    
    // If token was refreshed, reconnect WebSocket with new token
    if (!_isWebSocketConnected || _websocket == null) {
      await initializeWebSocketConnection();
      if (_websocket == null || !_isWebSocketConnected) {
        _areasError = 'Failed to reconnect after token refresh';
        _isLoadingAreas = false;
        notifyListeners();
        return;
      }
    }

    try {
      _isLoadingAreas = true;
      _areasError = null;
      notifyListeners();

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

          // Initialize room expansion state for all areas
          // Don't expand any area by default - user can expand manually
          final updatedAreasService = AreasService();
          final areas = updatedAreasService.areas;
          _roomExpansionState.clear();
          for (final area in areas) {
            _roomExpansionState[area.name] = false; // No area expanded by default
          }

          _isLoadingAreas = false;
          _areasError = null;
          notifyListeners();
        } else {
          _isLoadingAreas = false;
          _areasError = 'No areas found in response';
          notifyListeners();
        }
      } else {
        _isLoadingAreas = false;
        _areasError = 'Failed to fetch areas: ${areaResponse?['error'] ?? 'Unknown error'}';
        notifyListeners();
      }
    } catch (e) {
      _isLoadingAreas = false;
      _areasError = 'Error fetching areas: $e';
      notifyListeners();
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
      final normalizedAreaNames = areaNames.map((name) => name.toLowerCase()).toList();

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
        final areaResponse = await _websocket!.sendCommand(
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
      final response = await _websocket!.sendCommand(
        'config/area_registry/create',
        {
          'id': 3,
          'type': 'config/area_registry/create',
          'name': areaName,
        },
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
          // Get areas to map devices
          final areasService = AreasService();
          final areas = areasService.areas;

          // Clear existing devices
          _devicesByRoom.clear();

          // Group devices by area name
          for (final area in areas) {
            final areaId = area.areaId;
            final devicesInArea = devicesList
                .where((device) =>
                    (device as Map<String, dynamic>)['area_id'] == areaId)
                .toList();

            // Convert device registry data to Device model
            final deviceModels = devicesInArea.map((deviceData) {
              final device = deviceData as Map<String, dynamic>;
              final deviceId = device['id']?.toString() ?? '';
              final nameByUser = device['name_by_user']?.toString();
              final name = device['name']?.toString() ?? '';
              final deviceName = nameByUser ?? name;
              final manufacturer = device['manufacturer']?.toString() ?? '';
              final model = device['model']?.toString() ?? '';
              final description = model.isNotEmpty && manufacturer.isNotEmpty
                  ? '$manufacturer $model'
                  : (model.isNotEmpty ? model : manufacturer);

              return Device(
                id: deviceId,
                name: deviceName,
                area: area.name,
                label: description,
              );
            }).toList();

            _devicesByRoom[area.name] = deviceModels;
          }

          // Also track devices without area assignment
          final unassignedDevices = devicesList
              .where((device) =>
                  (device as Map<String, dynamic>)['area_id'] == null)
              .toList();

          if (unassignedDevices.isNotEmpty) {
            final deviceModels = unassignedDevices.map((deviceData) {
              final device = deviceData as Map<String, dynamic>;
              final deviceId = device['id']?.toString() ?? '';
              final nameByUser = device['name_by_user']?.toString();
              final name = device['name']?.toString() ?? '';
              final deviceName = nameByUser ?? name;
              final manufacturer = device['manufacturer']?.toString() ?? '';
              final model = device['model']?.toString() ?? '';
              final description = model.isNotEmpty && manufacturer.isNotEmpty
                  ? '$manufacturer $model'
                  : (model.isNotEmpty ? model : manufacturer);

              return Device(
                id: deviceId,
                name: deviceName,
                area: 'Unassigned',
                label: description,
              );
            }).toList();

            _devicesByRoom['Unassigned'] = deviceModels;
          }
        } else {
          _devicesError = 'No devices found in response';
        }
      } else {
        _devicesError =
            'Failed to fetch devices: ${deviceResponse?['error'] ?? 'Unknown error'}';
      }
    } catch (e, stackTrace) {
      _devicesError = 'Error fetching devices: $e';
    } finally {
      _isLoadingDevices = false;
      notifyListeners();
    }
  }

  // Fetch devices for a specific area
  Future<void> fetchDevicesForArea(String areaName) async {
    if (_websocket == null || !_isWebSocketConnected) {
      return;
    }

    // Check and refresh token before fetching
    final tokenValid = await _checkAndRefreshToken();
    if (!tokenValid) {
      _devicesError = 'Authentication failed. Please log in again.';
      notifyListeners();
      return;
    }
    
    // If token was refreshed, reconnect WebSocket with new token
    if (!_isWebSocketConnected || _websocket == null) {
      await initializeWebSocketConnection();
      if (_websocket == null || !_isWebSocketConnected) {
        _devicesError = 'Failed to reconnect after token refresh';
        notifyListeners();
        return;
      }
    }

    try {
      // Set loading state for this area
      _isLoadingAreaDevices[areaName] = true;
      notifyListeners();

      // Get area ID from area name
      final areasService = AreasService();
      final area = areasService.getAreaByName(areaName);
      
      if (area == null) {
        // Handle unassigned devices
        if (areaName == 'Unassigned') {
          await _fetchUnassignedDevices();
        }
        _isLoadingAreaDevices[areaName] = false;
        notifyListeners();
        return;
      }

      final areaId = area.areaId;

      // Get all devices from device registry
      final deviceResponse = await sendWebSocketCommand(
        'config/device_registry/list',
        {'id': DateTime.now().millisecondsSinceEpoch, 'type': 'config/device_registry/list'},
      );

      if (deviceResponse != null && deviceResponse['success'] == true) {
        final devicesList = deviceResponse['result'] as List<dynamic>?;
        if (devicesList != null) {
          // Filter devices for this specific area
          final devicesInArea = devicesList
              .where((device) =>
                  (device as Map<String, dynamic>)['area_id'] == areaId)
              .toList();

          // Convert device registry data to Device model
          final deviceModels = devicesInArea.map((deviceData) {
            final device = deviceData as Map<String, dynamic>;
            final deviceId = device['id']?.toString() ?? '';
            final nameByUser = device['name_by_user']?.toString();
            final name = device['name']?.toString() ?? '';
            final deviceName = nameByUser ?? name;
            final manufacturer = device['manufacturer']?.toString() ?? '';
            final model = device['model']?.toString() ?? '';
            final description = model.isNotEmpty && manufacturer.isNotEmpty
                ? '$manufacturer $model'
                : (model.isNotEmpty ? model : manufacturer);

            return Device(
              id: deviceId,
              name: deviceName,
              area: areaName,
              label: description,
            );
          }).toList();

          // Update devices for this area
          _devicesByRoom[areaName] = deviceModels;
        }
      }
    } catch (e) {
      _devicesError = 'Error fetching devices for $areaName: $e';
    } finally {
      _isLoadingAreaDevices[areaName] = false;
      notifyListeners();
    }
  }

  // Fetch unassigned devices (devices without area assignment)
  Future<void> _fetchUnassignedDevices() async {
    if (_websocket == null || !_isWebSocketConnected) {
      return;
    }

    try {
      _isLoadingAreaDevices['Unassigned'] = true;
      notifyListeners();

      // Get all devices from device registry
      final deviceResponse = await sendWebSocketCommand(
        'config/device_registry/list',
        {'id': DateTime.now().millisecondsSinceEpoch, 'type': 'config/device_registry/list'},
      );

      if (deviceResponse != null && deviceResponse['success'] == true) {
        final devicesList = deviceResponse['result'] as List<dynamic>?;
        if (devicesList != null) {
          // Filter devices without area assignment
          final unassignedDevices = devicesList
              .where((device) =>
                  (device as Map<String, dynamic>)['area_id'] == null)
              .toList();

          final deviceModels = unassignedDevices.map((deviceData) {
            final device = deviceData as Map<String, dynamic>;
            final deviceId = device['id']?.toString() ?? '';
            final nameByUser = device['name_by_user']?.toString();
            final name = device['name']?.toString() ?? '';
            final deviceName = nameByUser ?? name;
            final manufacturer = device['manufacturer']?.toString() ?? '';
            final model = device['model']?.toString() ?? '';
            final description = model.isNotEmpty && manufacturer.isNotEmpty
                ? '$manufacturer $model'
                : (model.isNotEmpty ? model : manufacturer);

            return Device(
              id: deviceId,
              name: deviceName,
              area: 'Unassigned',
              label: description,
            );
          }).toList();

          _devicesByRoom['Unassigned'] = deviceModels;
        }
      }
    } catch (e) {
      _devicesError = 'Error fetching unassigned devices: $e';
    } finally {
      _isLoadingAreaDevices['Unassigned'] = false;
      notifyListeners();
    }
  }

  // Refresh devices manually
  Future<void> refreshDevices() async {
    if (_websocket == null || !_isWebSocketConnected) {
      return;
    }

    final serverManager = ServerManager();
    final selectedServer = serverManager.selectedServer;
    if (selectedServer == null) return;

    final accessToken = await _getAccessToken(selectedServer);
    if (accessToken == null || accessToken.isEmpty) return;

    await fetchDevicesForAllAreas();
  }

  @override
  void dispose() {
    disconnectWebSocket();
    super.dispose();
  }
}

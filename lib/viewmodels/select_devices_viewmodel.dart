import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/discovered_server.dart';
import '../services/server_manager.dart';
import '../services/home_assistant_websocket.dart';
import '../services/areas_service.dart';

class DeviceItem {
  final String id; // Device ID from device registry
  final String name; // Device name
  final String location; // Area/room name
  final String? manufacturer; // Device manufacturer
  final String? model; // Device model
  bool isSelected;

  DeviceItem({
    required this.id,
    required this.name,
    required this.location,
    this.manufacturer,
    this.model,
    this.isSelected = false,
  });
}

class SelectDevicesViewModel extends ChangeNotifier {
  final List<DeviceItem> _devices = [];
  bool _isLoading = false;
  String? _error;
  final bool isEditMode;
  final String? editSceneId;
  final String? editAutomationId;
  final dynamic automateViewModel; // AutomateViewModel, but using dynamic to avoid circular dependency
  
  // Store device entities map for accessing entities by device ID (controllable only)
  final Map<String, List<Map<String, dynamic>>> _deviceEntitiesMap = {};
  // All entities per device (including sensor) for action display names (e.g. "Refresh value: Battery level")
  final Map<String, List<Map<String, dynamic>>> _allDeviceEntitiesMap = {};

  List<DeviceItem> get devices => _devices;
  bool get isLoading => _isLoading;
  String? get error => _error;
  
  List<DeviceItem> get selectedDevices => _devices.where((device) => device.isSelected).toList();

  /// Get entities for a specific device (controllable domains only)
  List<Map<String, dynamic>> getEntitiesForDevice(String deviceId) {
    return _deviceEntitiesMap[deviceId] ?? [];
  }

  /// Get all entities for a device (including sensor) for resolving action labels (e.g. refresh_value → "Battery level")
  List<Map<String, dynamic>> getAllEntitiesForDevice(String deviceId) {
    return _allDeviceEntitiesMap[deviceId] ?? [];
  }

  SelectDevicesViewModel({
    this.isEditMode = false,
    this.editSceneId,
    this.editAutomationId,
    this.automateViewModel,
  }) {
    // Fetch entities asynchronously - will be called in initState of screen
    // to ensure proper context and error handling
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

  /// Fetch devices from Home Assistant device registry (like web UI)
  Future<void> fetchEntities() async {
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

      // Use WebSocket to fetch devices from device registry (like web UI)
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);
      
      if (!connected) {
        _error = 'Failed to connect to WebSocket';
        _isLoading = false;
        notifyListeners();
        return;
      }

      // Get devices from device registry
      final deviceResponse = await websocket.sendCommand(
        'config/device_registry/list',
        {'id': DateTime.now().millisecondsSinceEpoch, 'type': 'config/device_registry/list'},
      );

      // Get entity registry for display (optimized for scene editor, filters disabled entities)
      final entityResponse = await websocket.sendCommand(
        'config/entity_registry/list_for_display',
        {'id': DateTime.now().millisecondsSinceEpoch + 1, 'type': 'config/entity_registry/list_for_display'},
      );

      if (deviceResponse != null && deviceResponse['success'] == true) {
        final devicesList = deviceResponse['result'] as List<dynamic>?;
        
        if (devicesList == null || devicesList.isEmpty) {
          _error = 'No devices found';
          _isLoading = false;
          notifyListeners();
          return;
        }

        // Build map of device_id -> list of controllable entities
        _deviceEntitiesMap.clear();
        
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

        // Process entity registry to find devices with controllable entities
        int lightEntitiesCount = 0;
        int totalEntitiesChecked = 0;
        int entitiesSkippedExcluded = 0;
        int entitiesSkippedNotControllable = 0;
        int entitiesSkippedConfig = 0;
        int entitiesSkippedNoDeviceId = 0;
        int lightEntitiesSkipped = 0;
        
        // Temporary maps to track all entities (including media_player and remote)
        // We need this to identify devices that have both media_player and remote entities
        final Map<String, List<Map<String, dynamic>>> tempAllEntitiesMap = {};
        final Map<String, bool> deviceHasRemoteEntity = {};
        
        if (entityResponse != null && entityResponse['success'] == true) {
          final result = entityResponse['result'] as Map<String, dynamic>?;
          
          if (result != null) {
            final entitiesList = result['entities'] as List<dynamic>?;
            final categoryMap = result['entity_categories'] as Map<String, dynamic>?;
            
            if (entitiesList != null) {
              // First pass: collect all entities (including media_player and remote) to identify
              // devices that have both media_player and remote entities (Android TV Remote)
              for (var entity in entitiesList) {
                if (entity is! Map<String, dynamic>) continue;
                
                final entityId = entity['ei']?.toString() ?? ''; // ei = entity_id
                if (entityId.isEmpty) continue;
                
                final domain = entityId.split('.').first;
                final deviceId = entity['di']?.toString();
                
                if (deviceId != null && deviceId.isNotEmpty) {
                  // Track remote entities
                  if (domain == 'remote') {
                    deviceHasRemoteEntity[deviceId] = true;
                  }
                  
                  // Store all entities temporarily
                  if (!tempAllEntitiesMap.containsKey(deviceId)) {
                    tempAllEntitiesMap[deviceId] = [];
                  }
                  tempAllEntitiesMap[deviceId]!.add(entity);
                }
              }
              // Keep all entities per device for action display names (refresh_value, etc.)
              _allDeviceEntitiesMap.clear();
              for (var entry in tempAllEntitiesMap.entries) {
                _allDeviceEntitiesMap[entry.key] = List<Map<String, dynamic>>.from(entry.value);
              }
              
              // Second pass: filter entities based on rules
              // list_for_display uses abbreviated keys: ei=entity_id, pl=platform, di=device_id, ec=entity_category
              for (var entity in entitiesList) {
                if (entity is! Map<String, dynamic>) continue;
                
                totalEntitiesChecked++;
                // list_for_display uses abbreviated keys
                final entityId = entity['ei']?.toString() ?? ''; // ei = entity_id
                if (entityId.isEmpty) {
                  continue;
                }
                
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
                  if (!_deviceEntitiesMap.containsKey(deviceId)) {
                    _deviceEntitiesMap[deviceId] = [];
                  }
                  _deviceEntitiesMap[deviceId]!.add(entity);
                  
                  if (domain == 'light') {
                    lightEntitiesCount++;
                  }
                } else {
                  entitiesSkippedNoDeviceId++;
                  if (domain == 'light') {
                    lightEntitiesSkipped++;
                  }
                }
              }
            }
          }
        }

        for (var deviceEntry in tempAllEntitiesMap.entries) {
          final deviceId = deviceEntry.key;
          final entities = deviceEntry.value;
          
          // Get device name and info from devicesList if available
          String deviceName = 'Unknown';
          String? deviceAreaId;
          String? manufacturer;
          String? model;
          String? platform;
          if (devicesList != null) {
            for (var deviceData in devicesList) {
              if (deviceData is Map<String, dynamic>) {
                final dId = deviceData['id']?.toString();
                if (dId == deviceId) {
                  deviceName = deviceData['name_by_user']?.toString() ?? 
                              deviceData['name']?.toString() ?? 
                              'Unknown';
                  deviceAreaId = deviceData['area_id']?.toString();
                  manufacturer = deviceData['manufacturer']?.toString();
                  model = deviceData['model']?.toString();
                  // Get platform from first entity if available
                  if (entities.isNotEmpty) {
                    platform = entities.first['pl']?.toString();
                  }
                  break;
                }
              }
            }
          }
          
          // Device processing continues here (no debug output)
        }

        _devices.clear();
        
        // Get areas for mapping device area_id to area name
        final areasService = AreasService();
        final areas = areasService.areas;
        final areaMap = <String, String>{};
        for (var area in areas) {
          areaMap[area.areaId.toString()] = area.name;
        }

        // Process devices - only include devices that have at least one controllable entity
        int devicesWithLights = 0;
        for (var deviceData in devicesList) {
          if (deviceData is! Map<String, dynamic>) continue;
          
          final deviceId = deviceData['id']?.toString();
          if (deviceId == null || deviceId.isEmpty) continue;
          
          // Only include devices that have at least one controllable entity
          if (!_deviceEntitiesMap.containsKey(deviceId) || 
              _deviceEntitiesMap[deviceId]!.isEmpty) {
            continue;
          }
          
          // Check if this device has light entities
          final deviceEntities = _deviceEntitiesMap[deviceId]!;
          // ei = entity_id
          final hasLight = deviceEntities.any((e) => e['ei']?.toString().startsWith('light.') ?? false);
          if (hasLight) {
            devicesWithLights++;
          }
          
          // Skip disabled devices
          if (deviceData['disabled_by'] != null) continue;
          
          final nameByUser = deviceData['name_by_user']?.toString();
          final name = deviceData['name']?.toString() ?? '';
          final deviceName = nameByUser ?? name;
          
          if (deviceName.isEmpty) continue;
          
          // Get area name
          final areaId = deviceData['area_id']?.toString();
          final areaName = areaId != null && areaMap.containsKey(areaId)
              ? areaMap[areaId]!
              : 'Unassigned';
          
          final manufacturer = deviceData['manufacturer']?.toString();
          final model = deviceData['model']?.toString();
          
          _devices.add(DeviceItem(
            id: deviceId,
            name: deviceName,
            location: areaName,
            manufacturer: manufacturer,
            model: model,
            isSelected: false,
          ));
        }
        
        // Sort by area first, then by name
        _devices.sort((a, b) {
          final areaCompare = a.location.compareTo(b.location);
          if (areaCompare != 0) return areaCompare;
          return a.name.compareTo(b.name);
        });
        
        if (_devices.isEmpty) {
          _error = 'No devices with controllable entities found. Make sure you have devices with lights, switches, or other controllable entities.';
        } else {
          
          // Pre-select devices if in edit mode
          if (isEditMode) {
            await _preSelectDevicesForEdit(_deviceEntitiesMap);
          }
        }
      } else {
        _error = 'Failed to fetch devices: ${deviceResponse?['error'] ?? 'Unknown error'}';
      }
      
      websocket.disconnect();
    } catch (e) {
      _error = 'Error fetching devices: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void toggleDeviceSelection(String deviceId) {
    final deviceIndex = _devices.indexWhere((device) => device.id == deviceId);
    if (deviceIndex != -1) {
      _devices[deviceIndex].isSelected = !_devices[deviceIndex].isSelected;
      notifyListeners();
    }
  }

  /// Pre-select devices based on scene/automation entities in edit mode
  Future<void> _preSelectDevicesForEdit(
    Map<String, List<Map<String, dynamic>>> deviceEntitiesMap,
  ) async {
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

      Set<String> entityIds = {};
      Set<String> deviceIdsFromTriggers = {}; // Declare outside if-else block
      
      if (editSceneId != null) {
        // For scenes, extract entity IDs from entities map
        if (!sceneData.containsKey('entities')) {
          return;
        }
        final entities = sceneData['entities'] as Map<String, dynamic>?;
        if (entities == null || entities.isEmpty) {
          return;
        }
        entityIds = entities.keys.toSet();
      } else if (editAutomationId != null) {
        // For automations, extract device IDs and entity IDs from triggers and actions
        final triggers = sceneData['triggers'] as List<dynamic>? ?? sceneData['trigger'] as List<dynamic>? ?? [];
        final actions = sceneData['actions'] as List<dynamic>? ?? sceneData['action'] as List<dynamic>? ?? [];
        
        // Extract device IDs from triggers (device triggers)
        // Support both old format (platform) and new format (trigger: "device", type: "turned_on"/"turned_off")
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
              // For device triggers, use device_id for matching (more reliable)
              final deviceId = trigger['device_id']?.toString();
              if (deviceId != null && deviceId.isNotEmpty) {
                deviceIdsFromTriggers.add(deviceId);
              } else {
                // Fallback to entity_id if device_id not available
                final entityId = trigger['entity_id']?.toString();
                if (entityId != null) {
                  entityIds.add(entityId);
                }
              }
            }
          }
        }
        
        // Extract entity IDs from actions (for actions screen, not triggers)
        // We only extract from triggers for device trigger selection
        // Actions will be handled separately in ActionsScreen
      }

      // Find devices that match
      final Set<String> devicesToSelect = {};
      
      // First, match by device_id (for device triggers)
      for (var device in _devices) {
        if (deviceIdsFromTriggers.contains(device.id)) {
          devicesToSelect.add(device.id);
        }
      }
      
      // Then, match by entity_id (fallback for old format or when device_id not available)
      for (var deviceId in deviceEntitiesMap.keys) {
        if (devicesToSelect.contains(deviceId)) {
          continue; // Already selected
        }
        
        final deviceEntities = _deviceEntitiesMap[deviceId] ?? deviceEntitiesMap[deviceId]!;
        // Check if any entity in this device is in the entityIds set
        for (var entity in deviceEntities) {
          final entityId = entity['ei']?.toString() ?? '';
          if (entityIds.contains(entityId)) {
            devicesToSelect.add(deviceId);
            break; // Only need to find one matching entity per device
          }
        }
      }

      // Pre-select the devices
      for (var device in _devices) {
        if (devicesToSelect.contains(device.id)) {
          device.isSelected = true;
        }
      }

      notifyListeners();
    } catch (e) {
      // Error pre-selecting devices
    }
  }
}




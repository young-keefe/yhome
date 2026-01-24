import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../services/home_assistant_websocket.dart';

class Area {
  final String areaId;
  final String name;
  final List<String> aliases;
  final String? floorId;
  final String? icon;
  final String? picture;
  final List<String> labels;
  final double? createdAt;
  final double? modifiedAt;
  final String? humidityEntityId;
  final String? temperatureEntityId;

  Area({
    required this.areaId,
    required this.name,
    this.aliases = const [],
    this.floorId,
    this.icon,
    this.picture,
    this.labels = const [],
    this.createdAt,
    this.modifiedAt,
    this.humidityEntityId,
    this.temperatureEntityId,
  });

  factory Area.fromJson(Map<String, dynamic> json) {
    return Area(
      areaId: json['area_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      aliases: (json['aliases'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      floorId: json['floor_id']?.toString(),
      icon: json['icon']?.toString(),
      picture: json['picture']?.toString(),
      labels: (json['labels'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      createdAt: json['created_at'] != null
          ? (json['created_at'] is int
              ? (json['created_at'] as int).toDouble()
              : json['created_at'] as double?)
          : null,
      modifiedAt: json['modified_at'] != null
          ? (json['modified_at'] is int
              ? (json['modified_at'] as int).toDouble()
              : json['modified_at'] as double?)
          : null,
      humidityEntityId: json['humidity_entity_id']?.toString(),
      temperatureEntityId: json['temperature_entity_id']?.toString(),
    );
  }
}

class AreasService extends ChangeNotifier {
  static final AreasService _instance = AreasService._internal();
  factory AreasService() => _instance;
  AreasService._internal();

  bool _notifyScheduled = false;
  int _notifyDeferredCount = 0;

  @override
  void notifyListeners() {
    // Similar to DashboardViewModel: avoid notifying during render/semantics flush
    // which can cause "needs layout" assertions in debug mode.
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
          name: 'areas_service',
          time: DateTime.now(),
          stackTrace: _notifyDeferredCount <= 3 ? StackTrace.current : null,
        );
      }
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _notifyScheduled = false;
        super.notifyListeners();
      });
      return;
    }

    super.notifyListeners();
  }

  List<Area> _areas = [];
  bool _isLoading = false;
  String? _error;
  bool _hasLoaded = false;

  List<Area> get areas => _areas;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasLoaded => _hasLoaded;

  /// Get list of area names
  List<String> getAreaNames() {
    return _areas.map((area) => area.name).toList();
  }

  /// Get area by ID
  Area? getAreaById(String areaId) {
    try {
      return _areas.firstWhere((area) => area.areaId == areaId);
    } catch (e) {
      return null;
    }
  }

  /// Get area by name
  Area? getAreaByName(String name) {
    try {
      return _areas.firstWhere((area) => area.name == name);
    } catch (e) {
      return null;
    }
  }

  /// Fetch areas from Home Assistant using WebSocket
  Future<void> fetchAreas(String accessToken) async {
    if (_isLoading) {
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Create a new WebSocket connection for fetching areas
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) {
        _error = 'Failed to connect to WebSocket';
        _isLoading = false;
        notifyListeners();
        return;
      }

      // Send config/area_registry/list command
      final response = await websocket.sendCommand(
        'config/area_registry/list',
        {'id': 1, 'type': 'config/area_registry/list'},
      );

      if (response != null && response['success'] == true) {
        final areasList = response['result'] as List<dynamic>?;

        if (areasList != null) {
          _areas = areasList
              .map((areaJson) => Area.fromJson(areaJson as Map<String, dynamic>))
              .toList();

          _hasLoaded = true;
          _error = null;

          // Check and create missing default areas (garage and office) before disconnecting
          await _ensureDefaultAreas(accessToken, websocket);
        } else {
          _error = 'No areas found in response';
        }
      } else {
        _error = 'Failed to fetch areas: ${response?['error'] ?? 'Unknown error'}';
      }

      // Disconnect WebSocket after all operations
      websocket.disconnect();
    } catch (e) {
      _error = 'Error fetching areas: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Ensure default areas (garage and office) exist, create them if missing
  Future<void> _ensureDefaultAreas(
    String accessToken,
    HomeAssistantWebSocket websocket,
  ) async {
    try {
      final areaNames = getAreaNames();
      final normalizedAreaNames = areaNames.map((name) => name.toLowerCase()).toList();

      bool areasCreated = false;

      // Check for garage
      if (!normalizedAreaNames.contains('garage')) {
        final created = await _createArea(websocket, 'Garage');
        if (created) {
          areasCreated = true;
        }
      }

      // Check for office
      if (!normalizedAreaNames.contains('office')) {
        final created = await _createArea(websocket, 'Office');
        if (created) {
          areasCreated = true;
        }
      }

      // If we created any areas, refresh the list to get the updated areas
      if (areasCreated) {
        final response = await websocket.sendCommand(
          'config/area_registry/list',
          {'id': 2, 'type': 'config/area_registry/list'},
        );

        if (response != null && response['success'] == true) {
          final areasList = response['result'] as List<dynamic>?;
          if (areasList != null) {
            _areas = areasList
                .map((areaJson) =>
                    Area.fromJson(areaJson as Map<String, dynamic>))
                .toList();

            _hasLoaded = true;
            _error = null;
            notifyListeners();
          }
        }
      }
    } catch (e) {
      // Error ensuring default areas
    }
  }

  /// Create a new area in Home Assistant
  Future<bool> _createArea(
    HomeAssistantWebSocket websocket,
    String areaName,
  ) async {
    try {
      final response = await websocket.sendCommand(
        'config/area_registry/create',
        {
          'id': 3,
          'type': 'config/area_registry/create',
          'name': areaName,
        },
      );

      if (response != null && response['success'] == true) {
        final areaData = response['result'] as Map<String, dynamic>?;
        if (areaData != null) {
          final newArea = Area.fromJson(areaData);
          _areas.add(newArea);
          return true;
        }
      }
        return false;
    } catch (e) {
      return false;
    }
  }

  /// Set areas from external data (e.g., from existing WebSocket connection)
  void setAreasFromData(List<dynamic> areasList) {
    _areas = areasList
        .map((areaJson) => Area.fromJson(areaJson as Map<String, dynamic>))
        .toList();
    _hasLoaded = true;
    _error = null;
    _isLoading = false;
    notifyListeners();
  }

  /// Clear areas
  void clearAreas() {
    _areas = [];
    _hasLoaded = false;
    _error = null;
    notifyListeners();
  }
}


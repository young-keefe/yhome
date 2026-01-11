import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../services/server_manager.dart';

class WizDevice {
  final String flowId;
  final String handler;
  final String stepId;
  final String? deviceName;
  final String? deviceHost;
  final String? deviceMac;
  final Map<String, dynamic>? context;
  final Map<String, dynamic>? dataSchema;
  final Map<String, dynamic>? descriptionPlaceholders;

  WizDevice({
    required this.flowId,
    required this.handler,
    required this.stepId,
    this.deviceName,
    this.deviceHost,
    this.deviceMac,
    this.context,
    this.dataSchema,
    this.descriptionPlaceholders,
  });

  factory WizDevice.fromJson(Map<String, dynamic> json) {
    return WizDevice(
      flowId: json['flow_id']?.toString() ?? '',
      handler: json['handler']?.toString() ?? '',
      stepId: json['step_id']?.toString() ?? '',
      deviceName: json['description_placeholders']?['name']?.toString(),
      deviceHost: json['description_placeholders']?['host']?.toString(),
      deviceMac: json['description_placeholders']?['mac']?.toString(),
      context: json['context'] as Map<String, dynamic>?,
      dataSchema: json['data_schema'] != null
          ? _parseDataSchema(json['data_schema'] as List<dynamic>)
          : null,
      descriptionPlaceholders: json['description_placeholders'] as Map<String, dynamic>?,
    );
  }

  static Map<String, dynamic>? _parseDataSchema(List<dynamic> schema) {
    if (schema.isEmpty) return null;
    
    final result = <String, dynamic>{};
    for (final item in schema) {
      if (item is Map<String, dynamic>) {
        final name = item['name']?.toString();
        if (name != null) {
          result[name] = item;
        }
      }
    }
    return result;
  }
}

class WizDevicesViewModel extends ChangeNotifier {
  final List<WizDevice> _devices = [];
  bool _isScanning = false;
  String? _error;
  Timer? _pollTimer;

  List<WizDevice> get devices => List.unmodifiable(_devices);
  bool get isScanning => _isScanning;
  String? get error => _error;

  Future<void> startScanning(String accessToken) async {
    if (_isScanning) return;

    _isScanning = true;
    _error = null;
    _devices.clear();
    notifyListeners();

    try {
      // Start polling for flows
      await _subscribeToFlowEvents(accessToken);

      // Also check for existing flows immediately
      await _fetchExistingFlows(accessToken);
    } catch (e) {
      _error = 'Error starting scan: ${e.toString()}';
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<void> _subscribeToFlowEvents(String accessToken) async {
    // Start polling for flows
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (!_isScanning) {
        timer.cancel();
        return;
      }
      await _fetchExistingFlows(accessToken);
    });
  }

  Future<void> _fetchExistingFlows(String accessToken) async {
    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url = '$baseUrl/api/config/config_entries/flow/progress';

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['result'] != null) {
          final flows = data['result'] as List<dynamic>?;
          if (flows != null) {
            for (final flow in flows) {
              if (flow is Map<String, dynamic>) {
                final handler = flow['handler']?.toString();
                if (handler == 'wiz') {
                  await _fetchFlowDetails(flow['flow_id']?.toString() ?? '', accessToken);
                }
              }
            }
          }
        }
      }
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> _fetchFlowDetails(String flowId, String accessToken) async {
    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url = '$baseUrl/api/config/config_entries/flow/$flowId';

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        // Check for error message
        if (data['message']?.toString() == 'Invalid flow specified') {
          return;
        }

        final device = WizDevice.fromJson(data);
        
        // Check if device already exists
        final existingIndex = _devices.indexWhere((d) => d.flowId == flowId);
        if (existingIndex >= 0) {
          _devices[existingIndex] = device;
        } else {
          _devices.add(device);
        }
        notifyListeners();
      }
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> initializeManualFlow(String accessToken) async {
    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url = '$baseUrl/api/config/config_entries/flow';

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
          'accept': 'application/json',
        },
        body: jsonEncode({
          'handler': 'wiz',
          'show_advanced_options': false,
        }),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final device = WizDevice.fromJson(data);
        
        // Check if device already exists
        final existingIndex = _devices.indexWhere((d) => d.flowId == device.flowId);
        if (existingIndex >= 0) {
          _devices[existingIndex] = device;
        } else {
          _devices.add(device);
        }
        notifyListeners();
      } else {
        _error = 'Failed to initialize flow: ${response.statusCode}';
        notifyListeners();
      }
    } catch (e) {
      _error = 'Error initializing flow: ${e.toString()}';
      notifyListeners();
    }
  }

  void stopScanning() {
    _isScanning = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    notifyListeners();
  }

  @override
  void dispose() {
    stopScanning();
    super.dispose();
  }
}


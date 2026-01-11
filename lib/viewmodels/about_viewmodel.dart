import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/discovered_server.dart';
import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';

class AboutViewModel extends ChangeNotifier {
  bool _isLoading = false;
  String? _errorMessage;

  // Home Assistant Information
  Map<String, dynamic>? _coreState;
  Map<String, dynamic>? _config;
  List<String>? _components;
  Map<String, dynamic>? _systemHealth;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get coreState => _coreState;
  Map<String, dynamic>? get config => _config;
  List<String>? get components => _components;
  Map<String, dynamic>? get systemHealth => _systemHealth;

  String? get ipAddress {
    final serverManager = ServerManager();
    return serverManager.serverIpAddress;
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

  Future<void> loadAboutInfo() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        _errorMessage = 'No access token available';
        _isLoading = false;
        notifyListeners();
        return;
      }

      final baseUrl = _getBaseUrl();
      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      // Fetch all information in parallel
      await Future.wait([
        _fetchCoreState(baseUrl, headers),
        _fetchConfig(baseUrl, headers),
        _fetchComponents(baseUrl, headers),
        _fetchSystemHealth(accessToken),
      ]);

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Error loading information: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _fetchCoreState(String baseUrl, Map<String, String> headers) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/core/state'),
        headers: headers,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        _coreState = jsonDecode(response.body);
      }
    } catch (e) {
      // Silently fail - not critical
    }
  }

  Future<void> _fetchConfig(String baseUrl, Map<String, String> headers) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/config'),
        headers: headers,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        _config = jsonDecode(response.body);
      }
    } catch (e) {
      // Silently fail - not critical
    }
  }

  Future<void> _fetchComponents(String baseUrl, Map<String, String> headers) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/components'),
        headers: headers,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is List) {
          _components = List<String>.from(data);
        }
      }
    } catch (e) {
      // Silently fail - not critical
    }
  }

  Future<void> _fetchSystemHealth(String accessToken) async {
    try {
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);
      if (!connected) {
        return;
      }

      final response = await websocket.sendCommand(
        'system_health/info',
        {'id': 1, 'type': 'system_health/info'},
      );

      if (response != null && response['success'] == true) {
        _systemHealth = response['result'];
      }

      websocket.disconnect();
    } catch (e) {
      // Silently fail - not critical
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}


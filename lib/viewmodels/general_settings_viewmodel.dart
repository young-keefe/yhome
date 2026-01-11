import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/discovered_server.dart';
import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../utils/locale_utils.dart';

class GeneralSettingsViewModel extends ChangeNotifier {
  bool _isLoading = false;
  String? _errorMessage;
  
  // Settings data
  String _homeName = '';
  String _temperatureUnit = 'metric'; // 'metric' or 'imperial'
  Position? _currentPosition;
  String _address = '';
  bool _hasLocationPermission = false;

  // Getters
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get homeName => _homeName;
  String get temperatureUnit => _temperatureUnit;
  Position? get currentPosition => _currentPosition;
  String get address => _address;
  bool get hasLocationPermission => _hasLocationPermission;
  bool get isFahrenheit => _temperatureUnit == 'imperial';
  bool get isCelsius => _temperatureUnit == 'metric';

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

  Future<void> loadSettings() async {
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

      // Fetch config
      final response = await http.get(
        Uri.parse('$baseUrl/api/config'),
        headers: headers,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final config = jsonDecode(response.body);
        
        // Load home name
        _homeName = config['location_name']?.toString() ?? '';
        
        // Load temperature unit from unit_system
        final unitSystem = config['unit_system'];
        if (unitSystem is Map) {
          final tempUnit = unitSystem['temperature'];
          if (tempUnit == '°F') {
            _temperatureUnit = 'imperial';
          } else {
            _temperatureUnit = 'metric';
          }
        } else {
          // Fallback: check country code
          _temperatureUnit = LocaleUtils.getUnitSystem();
        }

        // Load location from config (latitude and longitude)
        if (config['latitude'] != null && config['longitude'] != null) {
          try {
            final lat = (config['latitude'] is num)
                ? (config['latitude'] as num).toDouble()
                : double.tryParse(config['latitude'].toString());
            final lon = (config['longitude'] is num)
                ? (config['longitude'] as num).toDouble()
                : double.tryParse(config['longitude'].toString());

            if (lat != null && lon != null) {
              _currentPosition = Position(
                latitude: lat,
                longitude: lon,
                timestamp: DateTime.now(),
                accuracy: 0,
                altitude: config['elevation'] != null
                    ? ((config['elevation'] is num)
                        ? (config['elevation'] as num).toDouble()
                        : double.tryParse(config['elevation'].toString()) ?? 0)
                    : 0,
                altitudeAccuracy: 0,
                heading: 0,
                headingAccuracy: 0,
                speed: 0,
                speedAccuracy: 0,
              );

              // Get address for the loaded location
              await _getAddressFromCoordinates(lat, lon);
            }
          } catch (e) {
            // Error parsing location, continue without it
          }
        }
      }

      // Check location permission (for getting current location if needed)
      _hasLocationPermission = await checkLocationPermission();

      _isLoading = false;
      // Notify listeners after all data is loaded
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Error loading settings: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  void setHomeName(String name) {
    _homeName = name;
    notifyListeners();
  }

  void setTemperatureUnit(String unit) {
    _temperatureUnit = unit;
    notifyListeners();
  }

  Future<bool> checkLocationPermission() async {
    final status = await Permission.location.status;
    _hasLocationPermission = status.isGranted;
    notifyListeners();
    return _hasLocationPermission;
  }

  Future<bool> requestLocationPermission() async {
    final status = await Permission.location.request();
    _hasLocationPermission = status.isGranted;
    notifyListeners();
    return _hasLocationPermission;
  }

  Future<void> getCurrentLocation() async {
    if (!_hasLocationPermission) {
      return;
    }

    try {
      _isLoading = true;
      notifyListeners();

      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      // Get address for current location
      await _getAddressFromCoordinates(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
      );

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Error getting location: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _getAddressFromCoordinates(double lat, double lon) async {
    try {
      final response = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lon',
        ),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final displayName = data['display_name']?.toString() ?? '';
        _address = displayName;
        notifyListeners();
      }
    } catch (e) {
      // Silently fail - address is optional
    }
  }

  Future<String?> getAddressFromCoordinates(double lat, double lon) async {
    try {
      final response = await http.get(
        Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lon',
        ),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['display_name']?.toString();
      }
    } catch (e) {
      // Return null on error
    }
    return null;
  }

  void setLocationFromCoordinates(double lat, double lon) {
    _currentPosition = Position(
      latitude: lat,
      longitude: lon,
      timestamp: DateTime.now(),
      accuracy: 0,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
    notifyListeners();
  }

  Future<bool> saveSettings() async {
    try {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();

      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        _errorMessage = 'No access token available';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Connect to WebSocket
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) {
        _errorMessage = 'Failed to connect to Home Assistant WebSocket';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Prepare core configuration data - following set_location_viewmodel pattern exactly
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();

      // Prepare all configuration data together
      // Use string format for unit_system (matching set_location_viewmodel which works)
      // Use the current _homeName value (should be set from UI before this call)
      final locationName = _homeName.isNotEmpty ? _homeName : 'Home';
      
      final configData = <String, dynamic>{
        'location_name': locationName,
        'unit_system': _temperatureUnit, // Send as string: 'imperial' or 'metric'
        'time_zone': LocaleUtils.getTimezone(),
        'currency': LocaleUtils.getCurrencyCode(),
        'country': LocaleUtils.getCountryCode(),
        'language': LocaleUtils.getLanguageCode(),
        'internal_url': baseUrl,
      };

      // Add location - required by API (following set_location_viewmodel pattern)
      // Always include location if available
      if (_currentPosition != null) {
        configData['latitude'] = _currentPosition!.latitude;
        configData['longitude'] = _currentPosition!.longitude;
        configData['elevation'] = _currentPosition!.altitude > 0 
            ? _currentPosition!.altitude 
            : 0;
      }

      // Send WebSocket command to update core configuration
      final result = await websocket.updateCoreConfig(configData);

      // Disconnect WebSocket
      websocket.disconnect();

      if (result['success'] == true) {
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        // Extract error message from response
        final error = result['error'];
        if (error is Map && error['message'] != null) {
          _errorMessage = 'Failed to update: ${error['message']}';
        } else {
          _errorMessage = 'Failed to update Home Assistant configuration. Please check all fields are valid.';
        }
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error saving settings: $e';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}


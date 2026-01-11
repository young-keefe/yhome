import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';

import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../utils/locale_utils.dart';
import '../viewmodels/create_profile_viewmodel.dart';

class SetLocationViewModel extends ChangeNotifier {
  bool _isLoading = false;
  String? _errorMessage;
  Position? _currentPosition;
  String _address = '';
  bool _hasLocationPermission = false;
  Map<String, dynamic>? _reverseGeocodingResponse;

  // Getters
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  Position? get currentPosition => _currentPosition;
  String get address => _address;
  bool get hasLocationPermission => _hasLocationPermission;
  Map<String, dynamic>? get reverseGeocodingResponse => _reverseGeocodingResponse;

  // Private methods
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String? error) {
    _errorMessage = error;
    notifyListeners();
  }

  void _setAddress(String addr) {
    _address = addr;
    notifyListeners();
  }

  void _setCurrentPosition(Position? position) {
    _currentPosition = position;
    notifyListeners();
  }

  void _setHasLocationPermission(bool hasPermission) {
    _hasLocationPermission = hasPermission;
    notifyListeners();
  }

  // Reverse geocoding API call
  Future<void> _getAddressFromCoordinates(double lat, double lon) async {
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse.php?lat=$lat&lon=$lon&accept-language=en&zoom=18&format=jsonv2&email=abuse@home-assistant.io',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _reverseGeocodingResponse = data;
        
        // Extract display name for address field
        final displayName = data['display_name'] ?? '';
        _setAddress(displayName);
      } else {
        // Fallback to coordinates if API fails
        _setAddress('$lat, $lon');
      }
    } catch (e) {
      // Fallback to coordinates if API fails
      _setAddress('$lat, $lon');
    }
  }

  // Check if location permission is granted
  Future<bool> checkLocationPermission() async {
    try {
      final status = await Permission.location.status;
      final hasPermission = status == PermissionStatus.granted;
      _setHasLocationPermission(hasPermission);
      return hasPermission;
    } catch (e) {
      _setError('Error checking location permission: $e');
      return false;
    }
  }

  // Request location permission
  Future<bool> requestLocationPermission() async {
    try {
      _setLoading(true);
      _setError(null);

      final status = await Permission.location.request();
      final hasPermission = status == PermissionStatus.granted;
      
      _setHasLocationPermission(hasPermission);
      
      if (hasPermission) {
        // Get current location after permission is granted
        await getCurrentLocation();
      } else {
        _setError('Location permission denied. Please enable location access in settings.');
      }

      return hasPermission;
    } catch (e) {
      _setError('Error requesting location permission: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Get current location
  Future<void> getCurrentLocation() async {
    try {
      _setLoading(true);
      _setError(null);

      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _setError('Location services are disabled. Please enable location services.');
        return;
      }

      // Check location permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _setError('Location permissions are denied');
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _setError('Location permissions are permanently denied, we cannot request permissions.');
        return;
      }

      // Get current position
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      _setCurrentPosition(position);
      _setHasLocationPermission(true);
      
      // Get address from coordinates using reverse geocoding
      await _getAddressFromCoordinates(position.latitude, position.longitude);
      
    } catch (e) {
      _setError('Error getting current location: $e');
    } finally {
      _setLoading(false);
    }
  }

  // Set location manually (for address input)
  void setManualLocation(String address) {
    _setAddress(address);
    _setError(null);
  }

  // Clear error
  void clearError() {
    _setError(null);
  }

  // Save location and update Home Assistant core configuration
  Future<bool> saveLocation() async {
    if (_currentPosition == null) {
      _setError('No location data available');
      return false;
    }

    try {
      _setLoading(true);
      _setError(null);

      // Get access token from CreateProfileViewModel
      final createProfileViewModel = CreateProfileViewModel();
      final tokenData = await createProfileViewModel.getStoredTokenData();
      
      if (tokenData == null || tokenData['access_token'] == null) {
        _setError('No access token available. Please create profile first.');
        return false;
      }

      final accessToken = tokenData['access_token'];
      
      // Connect to WebSocket
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);
      
      if (!connected) {
        _setError('Failed to connect to Home Assistant WebSocket');
        return false;
      }

      // Prepare core configuration data
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      
      // Use all supported fields as confirmed by web interface
      final configData = {
        'latitude': _currentPosition!.latitude,
        'longitude': _currentPosition!.longitude,
        'elevation': 0,
        'unit_system': LocaleUtils.getUnitSystem(),
        'location_name': 'Home',
        'time_zone': LocaleUtils.getTimezone(),
        'external_url': null,
        'internal_url': baseUrl,
        'currency': LocaleUtils.getCurrencyCode(),
        'country': LocaleUtils.getCountryCode(),
        'language': LocaleUtils.getLanguageCode(),
      };

      // Send WebSocket command to update core configuration
      final result = await websocket.updateCoreConfig(configData);
      
      // Disconnect WebSocket
      websocket.disconnect();
      
      if (result['success'] == true) {
        // Call onboarding core_config POST with empty body using authentication
        try {
          final serverManager = ServerManager();
          final baseUrl = serverManager.getApiBaseUrl();
          final url = Uri.parse('$baseUrl/api/onboarding/core_config');

          final response = await http.post(
            url,
            headers: {
              'accept': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          );

          // POST /api/onboarding/core_config status: ${response.statusCode}');
          // POST /api/onboarding/core_config body: ${response.body}');
        } catch (e) {
          // Error calling /api/onboarding/core_config: $e');
        }

        // Call onboarding analytics POST with empty body using authentication
        try {
          final serverManager = ServerManager();
          final baseUrl = serverManager.getApiBaseUrl();
          final url = Uri.parse('$baseUrl/api/onboarding/analytics');

          final response = await http.post(
            url,
            headers: {
              'accept': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          );

          // POST /api/onboarding/analytics status: ${response.statusCode}');
          // POST /api/onboarding/analytics body: ${response.body}');
        } catch (e) {
          // Error calling /api/onboarding/analytics: $e');
        }

        // Call onboarding integration POST with client_id and redirect_uri
        try {
          final serverManager = ServerManager();
          final baseUrl = serverManager.getApiBaseUrl();
          final url = Uri.parse('$baseUrl/api/onboarding/integration');

          final clientId = Platform.isIOS
              ? 'https://home-assistant.io/iOS'
              : 'https://home-assistant.io/android';
          const redirectUri = 'homeassistant://auth-callback';

          final payload = {
            'client_id': clientId,
            'redirect_uri': redirectUri,
          };

          final response = await http.post(
            url,
            headers: {
              'accept': 'application/json',
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode(payload),
          );

          // POST /api/onboarding/integration status: ${response.statusCode}');
          // POST /api/onboarding/integration body: ${response.body}');
        } catch (e) {
          // Error calling /api/onboarding/integration: $e');
        }

        return true;
      } else {
        _setError('Failed to update Home Assistant configuration');
        return false;
      }
      
    } catch (e) {
      _setError('Error saving location: $e');
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Refresh location
  Future<void> refreshLocation() async {
    if (_hasLocationPermission) {
      await getCurrentLocation();
    }
  }

  // Public method to get address from coordinates
  Future<String?> getAddressFromCoordinates(double lat, double lon) async {
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse.php?lat=$lat&lon=$lon&accept-language=en&zoom=18&format=jsonv2&email=abuse@home-assistant.io',
      );

      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final displayName = data['display_name'] ?? '';
        return displayName.isNotEmpty ? displayName : '$lat, $lon';
      } else {
        return '$lat, $lon';
      }
    } catch (e) {
      return '$lat, $lon';
    }
  }

  // Public method to set selected location coordinates
  void setSelectedLocation(double lat, double lon) {
    _setCurrentPosition(Position(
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
    ));
  }
}

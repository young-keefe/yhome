import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/server_manager.dart';

class CreateProfileViewModel extends ChangeNotifier {
  bool _isLoading = false;
  String? _errorMessage;
  Map<String, dynamic>? _userData;
  String? _authId;
  bool _userStepDone = false;

  // Getters
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get userData => _userData;
  String? get authId => _authId;
  bool get userStepDone => _userStepDone;

  // Create user API call
  Future<String?> createUser({
    required String username,
    required String name,
    required String password,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();

      // Use proper iOS client_id
      final clientId = Platform.isIOS
          ? 'https://home-assistant.io/iOS'
          : 'https://home-assistant.io/android';

      final response = await http.post(
        Uri.parse('$baseUrl/api/onboarding/users'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': clientId,
          'language': 'en',
          'name': name,
          'password': password,
          'username': username.toLowerCase(),
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _authId = data['auth_code']; // Store the auth_id for later use
        return data['auth_code'];
      } else {
        // Try to parse error message from response
        String errorMessage = 'Failed to create user: ${response.statusCode}';
        bool isUserStepDone = false;
        
        try {
          final errorData = jsonDecode(response.body);
          if (errorData['message'] != null) {
            errorMessage = errorData['message'];
            // Check if this is the "User step already done" case
            if (response.statusCode == 403 && errorMessage.toLowerCase().contains('user step already done')) {
              isUserStepDone = true;
              errorMessage = 'Please login as admin already exists';
            }
          } else if (errorData['error'] != null) {
            errorMessage = errorData['error'];
            if (response.statusCode == 403 && errorMessage.toLowerCase().contains('user step already done')) {
              isUserStepDone = true;
              errorMessage = 'Please login as admin already exists';
            }
          } else if (errorData['detail'] != null) {
            errorMessage = errorData['detail'];
            if (response.statusCode == 403 && errorMessage.toLowerCase().contains('user step already done')) {
              isUserStepDone = true;
              errorMessage = 'Please login as admin already exists';
            }
          }
        } catch (e) {
          // If JSON parsing fails, use the response body as error message
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
            if (response.statusCode == 403 && errorMessage.toLowerCase().contains('user step already done')) {
              isUserStepDone = true;
              errorMessage = 'Please login as admin already exists';
            }
          }
        }
        
        // Set special flag for user step done case
        if (isUserStepDone) {
          _userStepDone = true;
        }
        
        _setError(errorMessage);
        return null;
      }
    } catch (e) {
      if (e.toString().contains('Exception:')) {
        // Re-throw API errors as-is
        _setError(e.toString().replaceFirst('Exception: ', ''));
        return null;
      } else {
        _setError('Network error: $e');
        return null;
      }
    } finally {
      _setLoading(false);
    }
  }

  // Get token API call
  Future<Map<String, dynamic>?> getToken(String authCode) async {
    _setLoading(true);
    _clearError();

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();

      // Use proper iOS client_id
      final clientId = Platform.isIOS
          ? 'https://home-assistant.io/iOS'
          : 'https://home-assistant.io/android';

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/auth/token'),
      );

      request.fields['client_id'] = clientId;
      request.fields['code'] = authCode;
      request.fields['grant_type'] = 'authorization_code';

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final tokenData = jsonDecode(response.body);
        _userData = tokenData;
        return tokenData;
      } else {
        // Try to parse error message from response
        String errorMessage = 'Failed to get token: ${response.statusCode}';
        try {
          final errorData = jsonDecode(response.body);
          if (errorData['message'] != null) {
            errorMessage = errorData['message'];
          } else if (errorData['error'] != null) {
            errorMessage = errorData['error'];
          } else if (errorData['detail'] != null) {
            errorMessage = errorData['detail'];
          }
        } catch (e) {
          // If JSON parsing fails, use the response body as error message
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
          }
        }
        _setError(errorMessage);
        return null;
      }
    } catch (e) {
      if (e.toString().contains('Exception:')) {
        // Re-throw API errors as-is
        _setError(e.toString().replaceFirst('Exception: ', ''));
        return null;
      } else {
        _setError('Network error: $e');
        return null;
      }
    } finally {
      _setLoading(false);
    }
  }

  // Complete profile creation flow
  Future<bool> createProfile({
    required String username,
    required String name,
    required String password,
  }) async {
    // First API call: Create user
    final authCode = await createUser(
      username: username,
      name: name,
      password: password,
    );

    if (authCode != null) {
      // Second API call: Get token
      final tokenData = await getToken(authCode);
      if (tokenData != null) {
        // Store additional user data
        _userData?['username'] = username.toLowerCase();
        _userData?['name'] = name;
        return true;
      }
    }
    return false;
  }

  // Store user data locally using SharedPreferences
  Future<void> storeUserData() async {
    if (_userData != null) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final serverManager = ServerManager();
        final serverKey = _getServerKey(serverManager.selectedServer);

        // Store all token data with server-specific keys
        await prefs.setString('${serverKey}_access_token', _userData!['access_token'] ?? '');
        await prefs.setString('${serverKey}_token_type', _userData!['token_type'] ?? '');
        await prefs.setString('${serverKey}_refresh_token', _userData!['refresh_token'] ?? '');
        await prefs.setInt('${serverKey}_expires_in', _userData!['expires_in'] ?? 0);
        await prefs.setString('${serverKey}_ha_auth_provider', _userData!['ha_auth_provider'] ?? '');
        await prefs.setInt('${serverKey}_token_timestamp', DateTime.now().millisecondsSinceEpoch);

        // Store last logged in server information
        await prefs.setString('last_logged_in_server_ip', serverManager.selectedServer?.ipAddress ?? '');
        await prefs.setInt('last_logged_in_server_port', serverManager.selectedServer?.port ?? 8123);
        await prefs.setString('last_logged_in_server_name', serverManager.selectedServer?.name ?? '');
        await prefs.setString('last_logged_in_server_base_url', serverManager.selectedServer?.baseUrl ?? '');
        
        // Store username for this server
        await prefs.setString('${serverKey}_username', _userData!['username'] ?? '');

      } catch (e) {
        // Error storing user data
      }
    }
  }

  // Generate a unique key for the selected server
  String _getServerKey(server) {
    if (server == null) return 'default';
    return '${server.ipAddress}_${server.port ?? 8123}';
  }

  // Get stored token data from SharedPreferences
  Future<Map<String, dynamic>?> getStoredTokenData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serverManager = ServerManager();
      final serverKey = _getServerKey(serverManager.selectedServer);

      final accessToken = prefs.getString('${serverKey}_access_token');
      if (accessToken == null || accessToken.isEmpty) {
        return null;
      }

      return {
        'access_token': accessToken,
        'token_type': prefs.getString('${serverKey}_token_type') ?? '',
        'refresh_token': prefs.getString('${serverKey}_refresh_token') ?? '',
        'expires_in': prefs.getInt('${serverKey}_expires_in') ?? 0,
        'ha_auth_provider': prefs.getString('${serverKey}_ha_auth_provider') ?? '',
        'token_timestamp': prefs.getInt('${serverKey}_token_timestamp') ?? 0,
      };
    } catch (e) {
      return null;
    }
  }

  // Helper methods
  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  void _setError(String error) {
    _errorMessage = error;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Clear all state
  void clearState() {
    _isLoading = false;
    _errorMessage = null;
    _userData = null;
    _userStepDone = false;
    notifyListeners();
  }
}

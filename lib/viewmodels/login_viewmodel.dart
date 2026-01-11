import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/discovered_server.dart';
import '../services/server_manager.dart';

class LoginViewModel extends ChangeNotifier {
  bool _isLoading = false;
  String? _errorMessage;
  Map<String, dynamic>? _loginData;
  String? _flowId;
  Map<String, dynamic>? _providers;

  // Getters
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  Map<String, dynamic>? get loginData => _loginData;
  String? get flowId => _flowId;
  Map<String, dynamic>? get providers => _providers;

  // Generate a unique key for the selected server
  String _getServerKey(DiscoveredServer? server) {
    if (server == null) return 'default';
    return '${server.ipAddress}_${server.port ?? 8123}';
  }

  // Get auth providers
  Future<bool> getProviders() async {
    _setLoading(true);
    _clearError();

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();

      final response = await http.get(
        Uri.parse('$baseUrl/auth/providers'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _providers = data;
        return true;
      } else {
        String errorMessage = 'Failed to get providers: ${response.statusCode}';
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
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
          }
        }
        _setError(errorMessage);
        return false;
      }
    } catch (e) {
      if (e.toString().contains('Exception:')) {
        _setError(e.toString().replaceFirst('Exception: ', ''));
        return false;
      } else {
        _setError('Network error: $e');
        return false;
      }
    } finally {
      _setLoading(false);
    }
  }

  // Initialize login flow
  Future<bool> initializeLoginFlow() async {
    _setLoading(true);
    _clearError();

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();

      // Use proper iOS client_id and redirect_uri
      final clientId = Platform.isIOS
          ? 'https://home-assistant.io/iOS'
          : 'https://home-assistant.io/android';
      const redirectUri = 'homeassistant://auth-callback';

      // Get handler from providers
      if (_providers == null || _providers!['providers'] == null) {
        _setError('No providers available');
        return false;
      }

      final providersList = _providers!['providers'] as List;
      if (providersList.isEmpty) {
        _setError('No authentication providers found');
        return false;
      }

      // Use the first provider's handler
      final firstProvider = providersList[0] as Map<String, dynamic>;
      final handler = [firstProvider['type'], firstProvider['id']];

      final response = await http.post(
        Uri.parse('$baseUrl/auth/login_flow'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'client_id': clientId,
          'handler': handler,
          'redirect_uri': redirectUri,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _flowId = data['flow_id'];
        return true;
      } else {
        String errorMessage =
            'Failed to initialize login flow: ${response.statusCode}';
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
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
          }
        }
        _setError(errorMessage);
        return false;
      }
    } catch (e) {
      if (e.toString().contains('Exception:')) {
        _setError(e.toString().replaceFirst('Exception: ', ''));
        return false;
      } else {
        _setError('Network error: $e');
        return false;
      }
    } finally {
      _setLoading(false);
    }
  }

  // Login API call using the stored flow ID
  Future<bool> login({
    required String username,
    required String password,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      if (_flowId == null) {
        _setError(
          'No login flow available. Please initialize login flow first.',
        );
        return false;
      }

      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();

      // Use proper iOS client_id
      final clientId = Platform.isIOS
          ? 'https://home-assistant.io/iOS'
          : 'https://home-assistant.io/android';

      // Step 1: Login with credentials
      final loginResponse = await http.post(
        Uri.parse('$baseUrl/auth/login_flow/$_flowId'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'password': password,
          'client_id': clientId,
        }),
      );

      if (loginResponse.statusCode == 200) {
        final loginData = jsonDecode(loginResponse.body);

        // Check if login was successful and we got a result
        if (loginData['type'] == 'create_entry' &&
            loginData['result'] != null) {
          final resultCode = loginData['result'];

          // Step 2: Exchange result code for token
          final tokenSuccess = await _exchangeCodeForToken(
            resultCode,
            username,
          );
          if (tokenSuccess) {
            return true;
          } else {
            return false;
          }
        } else {
          _setError('Login failed: Invalid response format');
          return false;
        }
      } else {
        // Try to parse error message from response
        String errorMessage = 'Login failed: ${loginResponse.statusCode}';
        try {
          final errorData = jsonDecode(loginResponse.body);
          if (errorData['message'] != null) {
            errorMessage = errorData['message'];
          } else if (errorData['error'] != null) {
            errorMessage = errorData['error'];
          } else if (errorData['detail'] != null) {
            errorMessage = errorData['detail'];
          }
        } catch (e) {
          // If JSON parsing fails, use the response body as error message
          if (loginResponse.body.isNotEmpty) {
            errorMessage = loginResponse.body;
          }
        }
        _setError(errorMessage);
        return false;
      }
    } catch (e) {
      if (e.toString().contains('Exception:')) {
        // Re-throw API errors as-is
        _setError(e.toString().replaceFirst('Exception: ', ''));
        return false;
      } else {
        _setError('Network error: $e');
        return false;
      }
    } finally {
      _setLoading(false);
    }
  }

  // Exchange result code for access token
  Future<bool> _exchangeCodeForToken(String resultCode, String username) async {
    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();

      // Use iOS client_id for token exchange
      final clientId = Platform.isIOS
          ? 'https://home-assistant.io/iOS'
          : 'https://home-assistant.io/android';

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/auth/token'),
      );

      request.fields['client_id'] = clientId;
      request.fields['code'] = resultCode;
      request.fields['grant_type'] = 'authorization_code';

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final tokenData = jsonDecode(response.body);
        _loginData = tokenData;

        // Store token data in SharedPreferences
        await _storeTokenData(tokenData, username);
        return true;
      } else {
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
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
          }
        }
        _setError(errorMessage);
        return false;
      }
    } catch (e) {
      if (e.toString().contains('Exception:')) {
        _setError(e.toString().replaceFirst('Exception: ', ''));
        return false;
      } else {
        _setError('Network error: $e');
        return false;
      }
    }
  }

  // Store token data in SharedPreferences with server-specific keys
  Future<void> _storeTokenData(
    Map<String, dynamic> tokenData,
    String username,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serverManager = ServerManager();
      final serverKey = _getServerKey(serverManager.selectedServer);

      // Store all token data with server-specific keys
      await prefs.setString(
        '${serverKey}_access_token',
        tokenData['access_token'] ?? '',
      );
      await prefs.setString(
        '${serverKey}_token_type',
        tokenData['token_type'] ?? '',
      );
      await prefs.setString(
        '${serverKey}_refresh_token',
        tokenData['refresh_token'] ?? '',
      );
      await prefs.setInt(
        '${serverKey}_expires_in',
        tokenData['expires_in'] ?? 0,
      );
      await prefs.setString(
        '${serverKey}_ha_auth_provider',
        tokenData['ha_auth_provider'] ?? '',
      );

      // Store timestamp for token expiry calculation
      await prefs.setInt(
        '${serverKey}_token_timestamp',
        DateTime.now().millisecondsSinceEpoch,
      );

      // Store last logged in server information
      await prefs.setString(
        'last_logged_in_server_ip',
        serverManager.selectedServer?.ipAddress ?? '',
      );
      await prefs.setInt(
        'last_logged_in_server_port',
        serverManager.selectedServer?.port ?? 8123,
      );
      await prefs.setString(
        'last_logged_in_server_name',
        serverManager.selectedServer?.name ?? '',
      );
      await prefs.setString(
        'last_logged_in_server_base_url',
        serverManager.selectedServer?.baseUrl ?? '',
      );

      // Store username for this server
      await prefs.setString('${serverKey}_username', username);

      // Token data stored successfully
    } catch (e) {
      // Error storing token data: $e');
    }
  }

  // Get stored token data from SharedPreferences with server-specific keys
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
        'ha_auth_provider':
            prefs.getString('${serverKey}_ha_auth_provider') ?? '',
        'token_timestamp': prefs.getInt('${serverKey}_token_timestamp') ?? 0,
      };
    } catch (e) {
      // Error getting stored token data: $e');
      return null;
    }
  }

  // Check if user is logged in and token is valid
  Future<bool> isLoggedIn() async {
    final tokenData = await getStoredTokenData();
    if (tokenData == null) {
      return false;
    }

    // Check if token is expired
    final tokenTimestamp = tokenData['token_timestamp'] as int;
    final expiresIn = tokenData['expires_in'] as int;
    final expiryTime =
        tokenTimestamp + (expiresIn * 1000); // Convert seconds to milliseconds
    final currentTime = DateTime.now().millisecondsSinceEpoch;

    return currentTime < expiryTime;
  }

  // Check if user has valid token for a specific server
  Future<bool> hasValidTokenForServer(DiscoveredServer server) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serverKey = _getServerKey(server);

      final accessToken = prefs.getString('${serverKey}_access_token');
      if (accessToken == null || accessToken.isEmpty) {
        return false;
      }

      final tokenTimestamp = prefs.getInt('${serverKey}_token_timestamp') ?? 0;
      final expiresIn = prefs.getInt('${serverKey}_expires_in') ?? 0;

      if (tokenTimestamp == 0 || expiresIn == 0) {
        return false;
      }

      final expiryTime = tokenTimestamp + (expiresIn * 1000);
      final currentTime = DateTime.now().millisecondsSinceEpoch;

      return currentTime < expiryTime;
    } catch (e) {
      // Error checking token validity for server: $e');
      return false;
    }
  }

  // Check login status and handle token refresh if needed
  Future<bool> checkLoginStatusAndRefresh() async {
    final tokenData = await getStoredTokenData();
    if (tokenData == null) {
      return false; // No token data, user needs to login
    }

    // Check if token is expired
    final tokenTimestamp = tokenData['token_timestamp'] as int;
    final expiresIn = tokenData['expires_in'] as int;
    final expiryTime = tokenTimestamp + (expiresIn * 1000);
    final currentTime = DateTime.now().millisecondsSinceEpoch;

    if (currentTime < expiryTime) {
      // Token is still valid
      return true;
    } else {
      // Token is expired, try to refresh
      final refreshTokenValue = tokenData['refresh_token'] as String;
      if (refreshTokenValue.isNotEmpty) {
        return await _refreshAccessToken(refreshTokenValue);
      } else {
        // No refresh token available, user needs to login again
        await clearStoredTokenData();
        return false;
      }
    }
  }

  // Refresh access token using refresh token
  Future<bool> _refreshAccessToken(String refreshToken) async {
    _setLoading(true);
    _clearError();

    try {
      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();

      // Use platform-specific client_id
      final clientId = Platform.isIOS
          ? 'https://home-assistant.io/iOS'
          : 'https://home-assistant.io/android';

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/auth/token'),
      );

      request.fields['grant_type'] = 'refresh_token';
      request.fields['refresh_token'] = refreshToken;
      request.fields['client_id'] = clientId;

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final tokenData = jsonDecode(response.body);

        // Get stored username for this server
        final prefs = await SharedPreferences.getInstance();
        final serverKey = _getServerKey(serverManager.selectedServer);
        final username = prefs.getString('${serverKey}_username') ?? '';

        // Store the new token data
        await _storeTokenData(tokenData, username);
        return true;
      } else {
        String errorMessage = 'Failed to refresh token: ${response.statusCode}';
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
          if (response.body.isNotEmpty) {
            errorMessage = response.body;
          }
        }
        _setError(errorMessage);

        // If refresh fails, clear stored data and require re-login
        await clearStoredTokenData();
        return false;
      }
    } catch (e) {
      if (e.toString().contains('Exception:')) {
        _setError(e.toString().replaceFirst('Exception: ', ''));
      } else {
        _setError('Network error: $e');
      }

      // If refresh fails, clear stored data and require re-login
      await clearStoredTokenData();
      return false;
    } finally {
      _setLoading(false);
    }
  }

  // Clear stored token data for the current server
  Future<void> clearStoredTokenData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serverManager = ServerManager();
      final serverKey = _getServerKey(serverManager.selectedServer);

      await prefs.remove('${serverKey}_access_token');
      await prefs.remove('${serverKey}_token_type');
      await prefs.remove('${serverKey}_refresh_token');
      await prefs.remove('${serverKey}_expires_in');
      await prefs.remove('${serverKey}_ha_auth_provider');
      await prefs.remove('${serverKey}_token_timestamp');
      await prefs.remove('${serverKey}_username');

      // Token data cleared successfully for server: $serverKey');
    } catch (e) {
      // Error clearing token data: $e');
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

  // Get last logged in server information from SharedPreferences
  Future<DiscoveredServer?> getLastLoggedInServer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ip = prefs.getString('last_logged_in_server_ip');
      final port = prefs.getInt('last_logged_in_server_port');
      final name = prefs.getString('last_logged_in_server_name');
      final baseUrl = prefs.getString('last_logged_in_server_base_url');

      // 🔍 Retrieving last logged in server from SharedPreferences:');
      // 🔍 IP: $ip');
      // 🔍 Port: $port');
      // 🔍 Name: $name');
      // 🔍 Base URL: $baseUrl');

      if (ip != null && ip.isNotEmpty) {
        final server = DiscoveredServer(
          name: name ?? 'Last Server',
          ipAddress: ip,
          port: port ?? 8123,
          baseUrl: baseUrl,
          version: null,
          locationName: 'Last Logged In Server',
        );
        return server;
      }
      // ❌ No last logged in server found (IP is null or empty)');
      return null;
    } catch (e) {
      // 💥 Error getting last logged in server: $e');
      return null;
    }
  }

  // Clear last logged in server information
  Future<void> clearLastLoggedInServer() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('last_logged_in_server_ip');
      await prefs.remove('last_logged_in_server_port');
      await prefs.remove('last_logged_in_server_name');
      await prefs.remove('last_logged_in_server_base_url');
      // Last logged in server information cleared');
    } catch (e) {
      // Error clearing last logged in server: $e');
    }
  }

  // Restore last logged in server to ServerManager
  Future<bool> restoreLastLoggedInServer() async {
    try {
      final lastServer = await getLastLoggedInServer();
      if (lastServer != null) {
        final serverManager = ServerManager();
        serverManager.setServerFromLastLogin(
          lastServer.ipAddress,
          lastServer.port ?? 8123,
          lastServer.name,
          lastServer.baseUrl,
        );
        return true;
      }
      return false;
    } catch (e) {
      // Error restoring last logged in server: $e');
      return false;
    }
  }

  // Get stored username for a specific server
  Future<String?> getStoredUsernameForServer(DiscoveredServer server) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serverKey = _getServerKey(server);
      return prefs.getString('${serverKey}_username');
    } catch (e) {
      // Error getting stored username: $e');
      return null;
    }
  }

  // Restore login state for auto-login
  Future<bool> restoreLoginStateForServer(DiscoveredServer server) async {
    try {
      // Set the server in ServerManager first
      final serverManager = ServerManager();
      serverManager.setSelectedServer(server);

      // Get stored token data for this server
      final tokenData = await getStoredTokenData();
      if (tokenData == null) {
        return false;
      }

      // Get stored username for this server
      final username = await getStoredUsernameForServer(server);

      // Restore login data state
      _loginData = tokenData;

      // Initialize providers if needed
      if (_providers == null) {
        await getProviders();
      }

      notifyListeners();
      return true;
    } catch (e) {
      // Error restoring login state: $e');
      return false;
    }
  }

  // Clear all state
  void clearState() {
    _isLoading = false;
    _errorMessage = null;
    _loginData = null;
    _flowId = null;
    _providers = null;
    notifyListeners();
  }
}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';

class ProfileViewModel extends ChangeNotifier {
  int _selectedBottomNavIndex = 4; // Profile is selected by default
  bool _isMediaPlaying = false;
  double _mediaProgress = 0.3; // 30% progress
  bool _isRestarting = false;
  bool _isShuttingDown = false;
  String? _errorMessage;

  // Current user info
  String _currentUserName = '';
  String _currentUserRole = '';
  bool _isLoadingUserInfo = false;
  Map<String, dynamic>? _currentUserDetails;

  int get selectedBottomNavIndex => _selectedBottomNavIndex;
  bool get isMediaPlaying => _isMediaPlaying;
  double get mediaProgress => _mediaProgress;
  bool get isRestarting => _isRestarting;
  bool get isShuttingDown => _isShuttingDown;
  String? get errorMessage => _errorMessage;
  String get currentUserName => _currentUserName;
  String get currentUserRole => _currentUserRole;
  bool get isLoadingUserInfo => _isLoadingUserInfo;
  Map<String, dynamic>? get currentUserDetails => _currentUserDetails;
  late SharedPreferences prefs;

  // Check if current user is owner (has system-admin group)
  bool get isOwner {
    if (_currentUserDetails == null) {
      // Fallback: check role
      return _currentUserRole == 'Admin';
    }
    final groupIds = _currentUserDetails!['group_ids'] as List<dynamic>? ?? [];
    final groupIdStrings = groupIds.map((id) => id.toString()).toList();
    return groupIdStrings.contains('system-admin');
  }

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

  // Get access token from SharedPreferences
  Future<String?> _getAccessToken() async {
    try {
      prefs = await SharedPreferences.getInstance();
      final serverManager = ServerManager();
      final selectedServer = serverManager.selectedServer;

      if (selectedServer == null) {
        return null;
      }

      // Get server key matching home_assistant_websocket.dart format
      final serverKey =
          '${selectedServer.ipAddress}_${selectedServer.port ?? 8123}';
      return prefs.getString('${serverKey}_access_token');
    } catch (e) {
      return null;
    }
  }

  // Restart Home Assistant
  Future<bool> restartHomeAssistant({bool safeMode = false}) async {
    _isRestarting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        _errorMessage = 'Access token not found. Please login again.';
        _isRestarting = false;
        notifyListeners();
        return false;
      }

      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url = Uri.parse('$baseUrl/api/services/homeassistant/restart');

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final body = jsonEncode({'safe_mode': safeMode});

      final response = await http
          .post(url, headers: headers, body: body)
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        _isRestarting = false;
        _errorMessage = null;
        notifyListeners();
        return true;
      } else {
        String errorMsg = 'Failed to restart Home Assistant';
        try {
          final errorData = jsonDecode(response.body);
          if (errorData['message'] != null) {
            errorMsg = errorData['message'];
          }
        } catch (e) {
          if (response.body.isNotEmpty) {
            errorMsg = response.body;
          }
        }
        _errorMessage = errorMsg;
        _isRestarting = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = 'Network error: ${e.toString()}';
      _isRestarting = false;
      notifyListeners();
      return false;
    }
  }

  // Shutdown Home Assistant
  Future<bool> shutdownHomeAssistant() async {
    _isShuttingDown = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        _errorMessage = 'Access token not found. Please login again.';
        _isShuttingDown = false;
        notifyListeners();
        return false;
      }

      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final url = Uri.parse('$baseUrl/api/services/homeassistant/stop');

      final headers = {
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'application/json',
      };

      final response = await http
          .post(url, headers: headers, body: jsonEncode({}))
          .timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        _isShuttingDown = false;
        _errorMessage = null;
        notifyListeners();
        return true;
      } else {
        String errorMsg = 'Failed to shutdown Home Assistant';
        try {
          final errorData = jsonDecode(response.body);
          if (errorData['message'] != null) {
            errorMsg = errorData['message'];
          }
        } catch (e) {
          if (response.body.isNotEmpty) {
            errorMsg = response.body;
          }
        }
        _errorMessage = errorMsg;
        _isShuttingDown = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = 'Network error: ${e.toString()}';
      _isShuttingDown = false;
      notifyListeners();
      return false;
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Map Home Assistant group IDs to role names
  String _mapGroupToRole(List<dynamic> groupIds) {
    if (groupIds.isEmpty) {
      return 'User'; // Default role if no groups
    }

    // Convert all group IDs to strings for comparison
    final groupIdStrings = groupIds.map((id) => id.toString()).toList();

    if (groupIdStrings.contains('system-admin')) {
      return 'Admin';
    } else if (groupIdStrings.contains('system-read-only')) {
      return 'Limited';
    } else {
      return 'User';
    }
  }

  // Get stored username from SharedPreferences
  Future<String?> _getStoredUsername() async {
    try {
      prefs = await SharedPreferences.getInstance();
      final serverManager = ServerManager();
      final selectedServer = serverManager.selectedServer;

      if (selectedServer == null) {
        return null;
      }

      final serverKey =
          '${selectedServer.ipAddress}_${selectedServer.port ?? 8123}';
      return prefs.getString('${serverKey}_username');
    } catch (e) {
      return null;
    }
  }

  // Load current user info
  Future<void> loadCurrentUserInfo() async {
    prefs = await SharedPreferences.getInstance();
    _isLoadingUserInfo = true;
    _errorMessage = null;
    notifyListeners();

    try {
      // Get stored username
      final storedUsername = await _getStoredUsername();
      if (storedUsername == null || storedUsername.isEmpty) {
        _currentUserName = '';
        _currentUserRole = '';
        _isLoadingUserInfo = false;
        notifyListeners();
        return;
      }

      // Get access token
      final accessToken = await _getAccessToken();
      if (accessToken == null || accessToken.isEmpty) {
        _currentUserName = storedUsername;
        _currentUserRole = '';
        _isLoadingUserInfo = false;
        notifyListeners();
        return;
      }

      // Use WebSocket to get all users
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);
      if (!connected) {
        _currentUserName = storedUsername;
        _currentUserRole = '';
        _isLoadingUserInfo = false;
        notifyListeners();
        return;
      }

      // Get all users
      final usersResponse = await websocket.sendCommand('config/auth/list', {});

      websocket.disconnect();

      if (usersResponse != null &&
          usersResponse['success'] == true &&
          usersResponse['result'] != null) {
        final users = usersResponse['result'] as List<dynamic>;

        // Try to match user by stored username
        // Since we don't have a direct way to get current user ID,
        // we'll match by username (stored username should match the user's name or credentials)
        for (var userData in users) {
          final user = userData as Map<String, dynamic>;
          final userName = user['name'] as String? ?? '';

          // Match by name (case-insensitive)
          if (userName.toLowerCase() == storedUsername.toLowerCase()) {
            final displayName = userName.isNotEmpty ? userName : storedUsername;
            final groupIds = user['group_ids'] as List<dynamic>? ?? [];
            final role = _mapGroupToRole(groupIds);

            _currentUserName = displayName;
            _currentUserRole = role;
            _currentUserDetails = user;
            _isLoadingUserInfo = false;
            notifyListeners();
            return;
          }
        }

        // If no exact match, try partial match or use first user as fallback
        // (in case username doesn't match name exactly)
        for (var userData in users) {
          final user = userData as Map<String, dynamic>;
          final userName = user['name'] as String? ?? '';

          // Try partial match (username might be part of name or vice versa)
          if (userName.toLowerCase().contains(storedUsername.toLowerCase()) ||
              storedUsername.toLowerCase().contains(userName.toLowerCase())) {
            final displayName = userName.isNotEmpty ? userName : storedUsername;
            final groupIds = user['group_ids'] as List<dynamic>? ?? [];
            final role = _mapGroupToRole(groupIds);

            _currentUserName = displayName;
            _currentUserRole = role;
            _currentUserDetails = user;
            _isLoadingUserInfo = false;
            notifyListeners();
            return;
          }
        }

        // Last resort: if we have users but no match, use the first user
        // (this shouldn't happen, but better than showing nothing)
        if (users.isNotEmpty) {
          final firstUser = users[0] as Map<String, dynamic>;
          final userName = firstUser['name'] as String? ?? storedUsername;
          final groupIds = firstUser['group_ids'] as List<dynamic>? ?? [];
          final role = _mapGroupToRole(groupIds);

          _currentUserName = userName;
          _currentUserRole = role;
          _currentUserDetails = firstUser;
          _isLoadingUserInfo = false;
          notifyListeners();
          return;
        }
      }

      // Fallback: use stored username if we couldn't find user info
      _currentUserName = storedUsername;
      _currentUserRole = '';
      _currentUserDetails = null;
    } catch (e) {
      // On error, use stored username
      final storedUsername = await _getStoredUsername();
      _currentUserName = storedUsername ?? '';
      _currentUserRole = '';
      _currentUserDetails = null;
    } finally {
      _isLoadingUserInfo = false;
      notifyListeners();
    }
  }
}

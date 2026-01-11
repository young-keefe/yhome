import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../screens/people_screen.dart';
import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';

class PeopleViewModel extends ChangeNotifier {
  final List<PersonItem> _people = [];
  bool _isLoading = false;
  String? _errorMessage;

  List<PersonItem> get people => _people;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  HomeAssistantWebSocket? _websocket;

  // Map Home Assistant group IDs to role names
  String _mapGroupToRole(List<dynamic> groupIds) {
    if (groupIds.contains('system-admin')) {
      return 'Admin';
    } else if (groupIds.contains('system-read-only')) {
      return 'Limited';
    } else {
      return 'User';
    }
  }

  // Map role names to Home Assistant group IDs
  List<String> _mapRoleToGroups(String role) {
    switch (role) {
      case 'Admin':
        return ['system-admin'];
      case 'Limited':
        return ['system-read-only'];
      default:
        return ['system-users'];
    }
  }

  // Get access token from SharedPreferences
  Future<String?> _getAccessToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serverManager = ServerManager();
      final selectedServer = serverManager.selectedServer;

      if (selectedServer == null) {
        return null;
      }

      final serverKey =
          '${selectedServer.ipAddress}_${selectedServer.port ?? 8123}';
      return prefs.getString('${serverKey}_access_token');
    } catch (e) {
      return null;
    }
  }

  // Initialize WebSocket connection
  Future<bool> _ensureWebSocketConnected() async {
    if (_websocket == null) {
      _websocket = HomeAssistantWebSocket();
    }

    final accessToken = await _getAccessToken();
    if (accessToken == null || accessToken.isEmpty) {
      _errorMessage = 'Access token not found. Please login again.';
      notifyListeners();
      return false;
    }

    final connected = await _websocket!.connect(accessToken);
    if (!connected) {
      _errorMessage = 'Failed to connect to Home Assistant';
      notifyListeners();
      return false;
    }

    return true;
  }

  // List all users (Read)
  Future<bool> loadUsers() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final connected = await _ensureWebSocketConnected();
      if (!connected) {
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final response = await _websocket!.sendCommand(
        'config/auth/list',
        {},
      );

      if (response == null) {
        _errorMessage = 'Failed to load users';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      if (response['success'] == true && response['result'] != null) {
        final users = response['result'] as List<dynamic>;
        _people.clear();

        // Get states to check which users have person entities
        // Person entities have a user_id attribute in their state
        final statesResponse = await _websocket!.sendCommand(
          'get_states',
          {},
        );

        // Extract user IDs that already have person entities
        Set<String> usersWithPersonEntities = {};
        if (statesResponse != null &&
            statesResponse['success'] == true &&
            statesResponse['result'] != null) {
          final states = statesResponse['result'] as List<dynamic>?;
          if (states != null) {
            for (var state in states) {
              if (state is Map<String, dynamic>) {
                final entityId = state['entity_id']?.toString() ?? '';
                if (entityId.startsWith('person.')) {
                  // Check if this person entity has a user_id attribute
                  final attributes = state['attributes'] as Map<String, dynamic>?;
                  final userId = attributes?['user_id']?.toString();
                  if (userId != null) {
                    usersWithPersonEntities.add(userId);
                  }
                }
              }
            }
          }
        }

        // Process users and create person entities for those that don't have them
        for (var userData in users) {
          final user = userData as Map<String, dynamic>;
          final userId = user['id'] as String;
          final userName = user['name'] as String? ?? '';
          final groupIds = user['group_ids'] as List<dynamic>? ?? [];
          final role = _mapGroupToRole(groupIds);

          _people.add(
            PersonItem(
              id: userId,
              name: userName,
              role: role,
            ),
          );

          // Create person entity if user doesn't have one
          if (!usersWithPersonEntities.contains(userId) && userName.isNotEmpty) {
            try {
              final createPersonResponse = await _websocket!.sendCommand(
                'person/create',
                {
                  'name': userName,
                  'user_id': userId,
                },
              );
            } catch (e) {
              // Error creating person entity
            }
          }
        }

        _isLoading = false;
        _errorMessage = null;
        notifyListeners();
        return true;
      } else {
        final error = response['error'];
        _errorMessage = error?['message'] ?? 'Failed to load users';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = 'Error loading users: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Create user with credentials (Create)
  Future<Map<String, dynamic>?> createUser({
    required String name,
    required String username,
    required String password,
    required String role,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final connected = await _ensureWebSocketConnected();
      if (!connected) {
        _isLoading = false;
        notifyListeners();
        return null;
      }

      final groupIds = _mapRoleToGroups(role);

      // Step 1: Create user
      final createUserResponse = await _websocket!.sendCommand(
        'config/auth/create',
        {
          'name': name,
          'group_ids': groupIds,
          'local_only': false,
        },
      );

      if (createUserResponse == null ||
          createUserResponse['success'] != true) {
        final error = createUserResponse?['error'];
        _errorMessage = error?['message'] ?? 'Failed to create user';
        _isLoading = false;
        notifyListeners();
        return null;
      }

      final userId = createUserResponse['result']?['user']?['id'] as String?;
      if (userId == null) {
        _errorMessage = 'Failed to get user ID from response';
        _isLoading = false;
        notifyListeners();
        return null;
      }

      // Step 2: Create credentials
      final createCredResponse = await _websocket!.sendCommand(
        'config/auth_provider/homeassistant/create',
        {
          'user_id': userId,
          'username': username,
          'password': password,
        },
      );

      if (createCredResponse == null ||
          createCredResponse['success'] != true) {
        final error = createCredResponse?['error'];
        _errorMessage = error?['message'] ?? 'Failed to create credentials';
        _isLoading = false;
        notifyListeners();
        return null;
      }

      // Step 3: Create person entity linked to the user using person/create websocket API
      try {
        final createPersonResponse = await _websocket!.sendCommand(
          'person/create',
          {
            'name': name,
            'user_id': userId,
          },
        );

        // Person entities are optional, user creation is the main goal
      } catch (e) {
        // Error creating person entity, continue anyway - user was created successfully
      }

      // Reload users list
      await loadUsers();

      _isLoading = false;
      _errorMessage = null;
      notifyListeners();
      return {'user_id': userId, 'success': true};
    } catch (e) {
      _errorMessage = 'Error creating user: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  // Update user (Update)
  Future<bool> updateUser({
    required String userId,
    required String name,
    required String role,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final connected = await _ensureWebSocketConnected();
      if (!connected) {
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final groupIds = _mapRoleToGroups(role);

      final response = await _websocket!.sendCommand(
        'config/auth/update',
        {
          'user_id': userId,
          'name': name,
          'group_ids': groupIds,
        },
      );

      if (response == null || response['success'] != true) {
        final error = response?['error'];
        _errorMessage = error?['message'] ?? 'Failed to update user';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Reload users list
      await loadUsers();

      _isLoading = false;
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Error updating user: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Delete user (Delete)
  Future<bool> deleteUser(String userId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final connected = await _ensureWebSocketConnected();
      if (!connected) {
        _isLoading = false;
        notifyListeners();
        return false;
      }

      final response = await _websocket!.sendCommand(
        'config/auth/delete',
        {
          'user_id': userId,
        },
      );

      if (response == null || response['success'] != true) {
        final error = response?['error'];
        _errorMessage = error?['message'] ?? 'Failed to delete user';
        _isLoading = false;
        notifyListeners();
        return false;
      }

      // Reload users list
      await loadUsers();

      _isLoading = false;
      _errorMessage = null;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Error deleting user: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  PersonItem? getPersonById(String id) {
    try {
      return _people.firstWhere((person) => person.id == id);
    } catch (e) {
      return null;
    }
  }

  // Legacy methods for backward compatibility (now call API)
  Future<bool> deletePerson(String id) async {
    return await deleteUser(id);
  }

  Future<bool> updatePerson(String id, String name, String role) async {
    return await updateUser(userId: id, name: name, role: role);
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:multicast_dns/multicast_dns.dart';
import '../models/discovered_server.dart';
import '../services/server_manager.dart';
import 'login_viewmodel.dart';

class ServerDiscoveryViewModel extends ChangeNotifier {
  static const int _discoveryTimeoutSeconds = 60;
  // Home Assistant's official zeroconf service type as per documentation:
  // https://developers.home-assistant.io/docs/api/native-app-integration/setup/#authenticating-the-user
  static const String _serviceType = '_home-assistant._tcp';
  static const List<String> _fallbackServiceTypes = [
    '_home-assistant._tcp', // Official Home Assistant service type
    '_http._tcp',           // Fallback for HTTP services
    '_https._tcp',          // Fallback for HTTPS services
  ];
  
  final List<DiscoveredServer> _discoveredServers = [];
  bool _isDiscovering = false;
  bool _hasError = false;
  String _errorMessage = '';
  Timer? _discoveryTimer;
  Timer? _lastServerCheckTimer;
  MDnsClient? _mdnsClient;
  bool _mdnsDisabled = false; // Flag to disable mDNS if it fails
  bool _hasTriggeredAutoLogin = false;
  bool _shouldShowNoServicesError = false;
  DiscoveredServer? _autoLoginServer;

  List<DiscoveredServer> get discoveredServers => List.unmodifiable(_discoveredServers);
  bool get isDiscovering => _isDiscovering;
  bool get hasError => _hasError;
  String get errorMessage => _errorMessage;
  bool get hasServers => _discoveredServers.isNotEmpty;
  bool get shouldShowNoServicesError => _shouldShowNoServicesError;
  bool get hasTriggeredAutoLogin => _hasTriggeredAutoLogin;
  DiscoveredServer? get autoLoginServer => _autoLoginServer;

  /// Start service discovery for 60 seconds
  Future<void> startDiscovery() async {
    if (_isDiscovering) return;

    _isDiscovering = true;
    _hasError = false;
    _errorMessage = '';
    _discoveredServers.clear();
    notifyListeners();

    try {
      _mdnsClient = MDnsClient();
      
      // Try to start mDNS client - may fail on iOS if network doesn't support multicast
      try {
      await _mdnsClient!.start();
      } on SocketException catch (e) {
        // mDNS not available (common on iOS if not on WiFi or network doesn't support multicast)
        // Continue with fallback discovery methods
        _mdnsClient = null;
        _hasError = false; // Don't show error, fallback methods will work
        _errorMessage = '';
      } catch (e) {
        // Other errors starting mDNS
        _mdnsClient = null;
        _hasError = false; // Don't show error, fallback methods will work
        _errorMessage = '';
      }

      // Start discovery timer
      _discoveryTimer = Timer(Duration(seconds: _discoveryTimeoutSeconds), () {
        stopDiscovery();
      });

      // Start periodic check for last logged-in server (every 5 seconds)
      _lastServerCheckTimer = Timer.periodic(Duration(seconds: 5), (timer) {
        if (!_isDiscovering) {
          timer.cancel();
          return;
        }
        _checkLastLoggedInServer();
      });

      // Start mDNS discovery for multiple service types (only if mDNS client started successfully and not disabled)
      if (_mdnsClient != null && !_mdnsDisabled) {
        // Run each service type discovery in its own isolated Future to prevent errors from crashing
      for (final serviceType in _fallbackServiceTypes) {
          // Use runZonedGuarded to catch all errors including unhandled ones
          runZonedGuarded(() {
            // Run in unawaited Future with comprehensive error handling
            Future(() async {
              try {
                await _discoverServiceType(serviceType);
              } catch (e, stack) {
                // If mDNS fails, disable it for future attempts
                if (e is SocketException || 
                    e.toString().contains('No route to host') ||
                    e.toString().contains('errno = 65')) {
                  _mdnsDisabled = true;
                }
                // Silently handle all errors - fallback methods will work
                // SocketException is expected on iOS when multicast is not available
              }
            }).catchError((error, stack) {
              // If mDNS fails, disable it for future attempts
              if (error is SocketException || 
                  error.toString().contains('No route to host') ||
                  error.toString().contains('errno = 65')) {
                _mdnsDisabled = true;
              }
              // Catch any errors from the Future itself
            }, test: (error) => true); // Catch all errors
          }, (error, stack) {
            // Catch all unhandled errors in the zone
            if (error is SocketException || 
                error.toString().contains('No route to host') ||
                error.toString().contains('errno = 65')) {
              _mdnsDisabled = true;
            }
            // Silently handle - fallback methods will work
          });
        }
      }
      
      // Always try manual IP scan to catch servers that come online after discovery starts
      // This is especially important if mDNS failed
      await scanCommonIPs();
      
      // Also check for the last logged-in server specifically
      await _checkLastLoggedInServer();
      
    } catch (e) {
      _hasError = true;
      _errorMessage = 'Failed to start service discovery: $e';
      notifyListeners();
    }
  }

  /// Discover a specific service type using mDNS (isolated to prevent errors from crashing)
  Future<void> _discoverServiceType(String serviceType) async {
    if (_mdnsClient == null || !_isDiscovering || _mdnsDisabled) return;
    
    // Wrap the entire method in runZonedGuarded to catch any unhandled errors
    await runZonedGuarded(() async {
      try {
        Stream<ResourceRecord>? stream;
        
        // Wrap lookup in a try-catch that catches all possible errors
        try {
          // The lookup() call itself might throw synchronously or asynchronously
          // Use a Future to catch async errors
          stream = await Future(() {
            try {
              return _mdnsClient!.lookup(
          ResourceRecordQuery.serverPointer(serviceType),
        );
            } catch (e) {
              // Re-throw to be caught by outer catch
              throw e;
            }
          }).timeout(
            Duration(milliseconds: 100),
            onTimeout: () {
              _mdnsDisabled = true;
              throw TimeoutException('mDNS lookup timed out', Duration(milliseconds: 100));
            },
          );
        } on SocketException catch (e) {
          // mDNS lookup failed - multicast not available on this network/device
          // Disable mDNS for future attempts
          _mdnsDisabled = true;
          // Silently return - fallback methods will work
          return;
        } on TimeoutException catch (e) {
          // Timeout - disable mDNS
          _mdnsDisabled = true;
          return;
        } on Exception catch (e) {
          // Catch any other exceptions from lookup
          // Check if it's a network-related error
          if (e.toString().contains('No route to host') || 
              e.toString().contains('errno = 65')) {
            _mdnsDisabled = true;
          }
          return;
        } catch (e) {
          // Catch any other errors (including non-Exception errors)
          // Check if it's a network-related error
          if (e.toString().contains('No route to host') || 
              e.toString().contains('errno = 65')) {
            _mdnsDisabled = true;
          }
          return;
        }

        if (stream == null) return;

      try {
        await for (final ResourceRecord record in stream) {
        if (record is! PtrResourceRecord) continue;
        final ptr = record as PtrResourceRecord;
        if (!_isDiscovering) break;

        try {
          // Resolve the service info
            Stream<ResourceRecord>? srvStream;
            try {
              srvStream = _mdnsClient!.lookup(
            ResourceRecordQuery.service(ptr.domainName),
          );
            } on SocketException catch (e) {
              // Socket error during service lookup - skip this service
              continue;
            } catch (e) {
              // Other error during service lookup - skip this service
              continue;
            }

            if (srvStream == null) continue;

            try {
          await for (final ResourceRecord srvRecord in srvStream) {
            if (srvRecord is! SrvResourceRecord) continue;
            final srv = srvRecord as SrvResourceRecord;
            if (!_isDiscovering) break;

            // Get the hostname
            final hostname = srv.target;
            
            // Get TXT records for additional info
            Map<String, String> attributes = {};
            String? baseUrl;
            String? version;
            String? locationName;
                
                try {
                  final txtStream = _mdnsClient!.lookup(
                    ResourceRecordQuery.text(ptr.domainName),
                  );

            await for (final ResourceRecord txtRecord in txtStream) {
              if (!_isDiscovering) break;
              if (txtRecord is! TxtResourceRecord) continue;
              final txt = txtRecord as TxtResourceRecord;
              
              // Parse TXT record text (format: "key1=value1" "key2=value2")
              final txtText = txt.text;
              final parts = txtText.split(' ');
              for (final String part in parts) {
                if (part.contains('=')) {
                  final keyValue = part.split('=');
                  if (keyValue.length == 2) {
                    final key = keyValue[0].trim();
                    final value = keyValue[1].trim();
                    attributes[key] = value;
                    
                    if (key == 'base_url') {
                      baseUrl = value;
                    } else if (key == 'version') {
                      version = value;
                    } else if (key == 'location_name') {
                      locationName = value;
                    }
                  }
                }
              }
                  }
                } on SocketException catch (e) {
                  // Socket error getting TXT records - continue without them
                } catch (e) {
                  // Other error getting TXT records - continue without them
            }

            String ipAddress = hostname;
            final resolvedIP = await _resolveHostnameToIPv4(hostname);
            if (resolvedIP != null) {
              ipAddress = resolvedIP;
            }

            // Ensure baseUrl uses IPv4 even if TXT base_url points to .local
            String? finalBaseUrl = baseUrl;
            if (finalBaseUrl != null && ipAddress.isNotEmpty) {
              try {
                final uri = Uri.parse(finalBaseUrl);
                final host = uri.host;
                // If TXT base_url host is not an IP, replace with resolved IP
                if (!_isIpAddress(host)) {
                  final scheme = uri.scheme.isNotEmpty ? uri.scheme : 'http';
                  final port = uri.hasPort ? uri.port : srv.port;
                  finalBaseUrl = Uri(
                    scheme: scheme,
                    host: ipAddress,
                    port: port,
                    path: uri.path.isEmpty ? '/' : uri.path,
                  ).toString();
                }
              } catch (_) {
                // If parsing fails, fall back to building from resolved IP
                finalBaseUrl = 'http://$ipAddress:${srv.port}';
              }
            }
            if (finalBaseUrl == null && ipAddress.isNotEmpty) {
              // Create baseUrl using IPv4 address and discovered port
              finalBaseUrl = 'http://$ipAddress:${srv.port}';
            }

            // Create discovered server
            final server = DiscoveredServer(
              name: _extractServiceName(ptr.domainName),
              ipAddress: ipAddress,
              baseUrl: finalBaseUrl,
              version: version,
              locationName: locationName,
              port: srv.port,
            );

            // Filter to only show home assistance servers
            if (_isHomeAssistanceServer(server)) {
              // Add to list if not already present (check both IP and port)
              if (!_discoveredServers.any((s) => s.name == server.name && s.ipAddress == server.ipAddress && s.port == server.port)) {
                _discoveredServers.add(server);
                notifyListeners();
                
                // Trigger auto-login check for every server discovered
                triggerAutoLoginCheck();
              }
            }
          }
            } on SocketException catch (e) {
              // Socket error during service record processing - skip this service
              // Continue to next record
        } catch (e) {
              // Other error during service record processing - skip this service
              // Continue to next record
            }
          } catch (e) {
            // Error resolving service - continue to next record
          }
        }
      } on SocketException catch (e) {
        // Socket error during stream consumption - common on iOS
        // Silently return - fallback methods will work
        return;
    } catch (e) {
        // Other errors during stream consumption - silently return
        return;
      }
      } catch (e) {
        // Catch any other unexpected errors in the outer try block
        return;
      }
    }, (error, stack) {
      // Catch all unhandled errors in the zone
      if (error is SocketException || 
          error.toString().contains('No route to host') ||
          error.toString().contains('errno = 65')) {
        _mdnsDisabled = true;
      }
      // Silently handle - fallback methods will work
    });
  }

  /// Reset timer and restart discovery
  Future<void> resetTimer() async {
    // Cancel current timers and stop discovery
    _discoveryTimer?.cancel();
    _discoveryTimer = null;
    _lastServerCheckTimer?.cancel();
    _lastServerCheckTimer = null;
    
    if (_isDiscovering) {
      _mdnsClient?.stop();
      _mdnsClient = null;
    }
    
    // Clear current results
    _discoveredServers.clear();
    _hasError = false;
    _errorMessage = '';
    _isDiscovering = false;
    
    notifyListeners();
    
    // Restart discovery
    await startDiscovery();
  }

  /// Stop service discovery
  void stopDiscovery() {
    if (!_isDiscovering) return;

    _isDiscovering = false;
    _discoveryTimer?.cancel();
    _discoveryTimer = null;
    _lastServerCheckTimer?.cancel();
    _lastServerCheckTimer = null;
    
    _mdnsClient?.stop();
    _mdnsClient = null;

    // If no servers were found, show error
    if (_discoveredServers.isEmpty && !_hasError) {
      _hasError = true;
      _errorMessage = 'No services found on the local network';
      _shouldShowNoServicesError = true;
    }

    notifyListeners();
  }

  /// Check for auto-login when discovery completes
  Future<DiscoveredServer?> checkForAutoLogin() async {
      // === CHECKING FOR AUTO-LOGIN ===');
    
    if (_discoveredServers.isEmpty) {
      // 'No discovered servers available for auto-login');
      return null;
    }

    try {
      final loginViewModel = LoginViewModel();
      final lastLoggedInServer = await loginViewModel.getLastLoggedInServer();
      
      if (lastLoggedInServer == null) {
        return null;
      }

      // '🔍 Last logged in server: ${lastLoggedInServer.ipAddress}:${lastLoggedInServer.port}');
      // '🔍 Last logged in server name: ${lastLoggedInServer.name}');

      // Check if any discovered server matches the last logged in server
      for (int i = 0; i < _discoveredServers.length; i++) {
        final discoveredServer = _discoveredServers[i];
        // '🔍 Checking server $i: ${discoveredServer.name} at ${discoveredServer.ipAddress}:${discoveredServer.port}');
        
        if (discoveredServer.ipAddress == lastLoggedInServer.ipAddress &&
            discoveredServer.port == lastLoggedInServer.port) {
          
          // '✅ Found matching server: ${discoveredServer.ipAddress}:${discoveredServer.port}');
          
          // Check if user has valid token for this server
          final hasValidToken = await loginViewModel.hasValidTokenForServer(discoveredServer);
          // '🔑 Token validity check: $hasValidToken');
          
          if (hasValidToken) {
            // '✅ Valid token found for server, proceeding with auto-login');
            
            // Restore login state for this server
            final loginStateRestored = await loginViewModel.restoreLoginStateForServer(discoveredServer);
            // '🔄 Login state restoration: $loginStateRestored');
            
            if (loginStateRestored) {
              // '✅ Login state restored successfully for auto-login');
              
              // Check API health before proceeding
              final apiHealthCheck = await _checkApiHealth(discoveredServer);
              if (apiHealthCheck) {
                // '✅ API health check passed, proceeding with auto-login');
                return discoveredServer;
              } else {
                // '❌ API health check failed, staying on server discovery screen');
                return null;
              }
            } else {
              // '❌ Failed to restore login state for server');
            }
          } else {
            // '❌ No valid token found for server');
          }
        } else {
          // '❌ Server $i does not match last logged in server');
        }
      }
      
      // '❌ No matching server with valid token found');
      return null;
    } catch (e) {
      // '💥 Error during auto-login check: $e');
      return null;
    }
  }

  /// Check API health by calling the /api/ endpoint
  Future<bool> _checkApiHealth(DiscoveredServer server) async {
      // === CHECKING API HEALTH ===');
      // 🔍 Checking API health for server: ${server.ipAddress}:${server.port}');
    
    try {
      final loginViewModel = LoginViewModel();
      final tokenData = await loginViewModel.getStoredTokenData();
      
      if (tokenData == null) {
        // '❌ No token data available for API health check');
        return false;
      }
      
      final accessToken = tokenData['access_token'] as String;
      final baseUrl = server.baseUrl ?? 'http://${server.ipAddress}:${server.port ?? 8123}';
      final apiUrl = '$baseUrl/api/';
      
      // '🔍 Making API health check request to: $apiUrl');
      
      final response = await http.get(
        Uri.parse(apiUrl),
        headers: {
          'accept': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
      ).timeout(const Duration(seconds: 10));
      
      // '🔍 API health check response status: ${response.statusCode}');
      // '🔍 API health check response body: ${response.body}');
      
      if (response.statusCode == 200) {
        try {
          final responseData = jsonDecode(response.body);
          if (responseData['message'] == 'API running.') {
            // '✅ API health check successful - API is running');
            return true;
          } else {
            // '❌ API health check failed - unexpected response message: ${responseData['message']}');
            return false;
          }
        } catch (e) {
          // '❌ API health check failed - invalid JSON response: $e');
          return false;
        }
      } else if (response.statusCode == 401) {
        // '🔑 API health check returned 401 - attempting token refresh');
        
        // Try to refresh the token
        final refreshSuccess = await _attemptTokenRefresh(loginViewModel);
        if (refreshSuccess) {
          // '✅ Token refresh successful, retrying API health check');
          // Retry the API health check with refreshed token
          return await _retryApiHealthCheck(server, loginViewModel);
        } else {
          // '❌ Token refresh failed, logging out user in background');
          await _logoutUserInBackground(loginViewModel);
          return false;
        }
      } else {
        // '❌ API health check failed with status: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      // '💥 Error during API health check: $e');
      return false;
    }
  }

  /// Retry API health check after token refresh
  Future<bool> _retryApiHealthCheck(DiscoveredServer server, LoginViewModel loginViewModel) async {
    try {
      final tokenData = await loginViewModel.getStoredTokenData();
      if (tokenData == null) {
        // '❌ No token data available after refresh');
        return false;
      }
      
      final accessToken = tokenData['access_token'] as String;
      final baseUrl = server.baseUrl ?? 'http://${server.ipAddress}:${server.port ?? 8123}';
      final apiUrl = '$baseUrl/api/';
      
      // '🔍 Retrying API health check request to: $apiUrl');
      
      final response = await http.get(
        Uri.parse(apiUrl),
        headers: {
          'accept': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
      ).timeout(const Duration(seconds: 10));
      
      // '🔍 Retry API health check response status: ${response.statusCode}');
      
      if (response.statusCode == 200) {
        try {
          final responseData = jsonDecode(response.body);
          if (responseData['message'] == 'API running.') {
            // '✅ Retry API health check successful - API is running');
            return true;
          } else {
            // '❌ Retry API health check failed - unexpected response message: ${responseData['message']}');
            return false;
          }
        } catch (e) {
          // '❌ Retry API health check failed - invalid JSON response: $e');
          return false;
        }
      } else {
        // '❌ Retry API health check failed with status: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      // '💥 Error during retry API health check: $e');
      return false;
    }
  }

  /// Attempt to refresh the access token
  Future<bool> _attemptTokenRefresh(LoginViewModel loginViewModel) async {
    try {
      // '🔄 Attempting token refresh...');
      
      // Use the existing token refresh logic from LoginViewModel
      final refreshSuccess = await loginViewModel.checkLoginStatusAndRefresh();
      
      if (refreshSuccess) {
        // '✅ Token refresh successful');
        return true;
      } else {
        // '❌ Token refresh failed');
        return false;
      }
    } catch (e) {
      // '💥 Error during token refresh: $e');
      return false;
    }
  }

  /// Logout user in background without showing UI
  Future<void> _logoutUserInBackground(LoginViewModel loginViewModel) async {
    try {
      // '🚪 Logging out user in background...');
      
      // Clear stored token data
      await loginViewModel.clearStoredTokenData();
      
      // '✅ User logged out successfully in background');
    } catch (e) {
      // '💥 Error during background logout: $e');
    }
  }

  /// Trigger auto-login check for every server discovered
  /// Attempt auto-login directly from SharedPreferences without discovery
  /// This is called first before starting discovery to speed up login
  Future<DiscoveredServer?> attemptDirectAutoLogin() async {
      // === ATTEMPTING DIRECT AUTO-LOGIN FROM SHARED PREFERENCES ===');
    
    try {
      final loginViewModel = LoginViewModel();
      final lastLoggedInServer = await loginViewModel.getLastLoggedInServer();
      
      if (lastLoggedInServer == null) {
        return null;
      }

      // '🔍 Last logged in server found: ${lastLoggedInServer.ipAddress}:${lastLoggedInServer.port}');
      // '🔍 Last logged in server name: ${lastLoggedInServer.name}');
      
      // Check if user has valid token for this server
      final hasValidToken = await loginViewModel.hasValidTokenForServer(lastLoggedInServer);
      // '🔑 Token validity check: $hasValidToken');
      
      if (!hasValidToken) {
        // '❌ No valid token found for last logged in server');
        return null;
      }

      // '✅ Valid token found for server, proceeding with auto-login');
      
      // Restore login state for this server
      final loginStateRestored = await loginViewModel.restoreLoginStateForServer(lastLoggedInServer);
      // '🔄 Login state restoration: $loginStateRestored');
      
      if (!loginStateRestored) {
        // '❌ Failed to restore login state for server');
        return null;
      }

      // '✅ Login state restored successfully for auto-login');
      
      // Check API health before proceeding
      final apiHealthCheck = await _checkApiHealth(lastLoggedInServer);
      if (apiHealthCheck) {
        // '✅ API health check passed, proceeding with auto-login');
        // Add to discovered servers list for consistency
        if (!_discoveredServers.any((s) => 
          s.ipAddress == lastLoggedInServer.ipAddress && s.port == lastLoggedInServer.port)) {
          _discoveredServers.add(lastLoggedInServer);
          notifyListeners();
        }
        return lastLoggedInServer;
      } else {
        // '❌ API health check failed, will start discovery');
        return null;
      }
    } catch (e) {
      // '💥 Error during direct auto-login attempt: $e');
      return null;
    }
  }

  /// Trigger direct auto-login from SharedPreferences
  /// This should be called first before starting discovery
  Future<void> triggerDirectAutoLogin() async {
      // === TRIGGERING DIRECT AUTO-LOGIN FROM SHARED PREFERENCES ===');
    
    try {
      final autoLoginServer = await attemptDirectAutoLogin();
      if (autoLoginServer != null) {
        // '✅ DIRECT AUTO-LOGIN SUCCESSFUL for server: ${autoLoginServer.ipAddress}:${autoLoginServer.port}');
        _autoLoginServer = autoLoginServer;
        _hasTriggeredAutoLogin = true;
        // The UI layer will handle navigation when it detects this change
        notifyListeners();
      } else {
        // '❌ Direct auto-login failed, will proceed with discovery');
      }
    } catch (e) {
      // '💥 Error during direct auto-login: $e');
    }
  }

  Future<void> triggerAutoLoginCheck() async {
      // === TRIGGERING AUTO-LOGIN CHECK ===');
      // Discovered servers count: ${_discoveredServers.length}');
    for (int i = 0; i < _discoveredServers.length; i++) {
      final server = _discoveredServers[i];
      // 'Server $i: ${server.name} at ${server.ipAddress}:${server.port}');
    }
    
    try {
      final autoLoginServer = await checkForAutoLogin();
      if (autoLoginServer != null) {
        // '✅ AUTO-LOGIN SUCCESSFUL for server: ${autoLoginServer.ipAddress}:${autoLoginServer.port}');
        _autoLoginServer = autoLoginServer;
        _hasTriggeredAutoLogin = true;
        // The UI layer will handle navigation when it detects this change
        notifyListeners();
      } else {
        // '❌ Auto-login check completed - no matching server found');
      }
    } catch (e) {
      // '💥 Error during auto-login check: $e');
    }
  }

  /// Check specifically for the last logged-in server
  Future<void> _checkLastLoggedInServer() async {
    try {
      final loginViewModel = LoginViewModel();
      final lastLoggedInServer = await loginViewModel.getLastLoggedInServer();
      
      if (lastLoggedInServer == null) {
        // '🔍 No last logged-in server to check for');
        return;
      }
      
      // '🔍 Checking specifically for last logged-in server: ${lastLoggedInServer.ipAddress}:${lastLoggedInServer.port}');
      
      // Check if this server is already discovered
      final alreadyDiscovered = _discoveredServers.any((s) => 
        s.ipAddress == lastLoggedInServer.ipAddress && s.port == lastLoggedInServer.port);
      
      if (alreadyDiscovered) {
        // '✅ Last logged-in server already discovered');
        return;
      }
      
      // Try to connect to the last logged-in server directly
      // '🔍 Last logged-in server not discovered, trying direct connection...');
      await checkSpecificIP(lastLoggedInServer.ipAddress);
      
    } catch (e) {
      // '💥 Error checking last logged-in server: $e');
    }
  }


  /// Resolve hostname to IP address, prioritizing IPv4 for human readability
  Future<String?> _resolveHostnameToIPv4(String hostname) async {
    try {
      // 'Resolving IP address for hostname: $hostname');
      // Only resolve mDNS hosts (*.local). For others, skip resolution.
      final hn = hostname.toLowerCase().trim();
      final isMdns = hn.endsWith('.local') || hn.endsWith('.local.');
      if (!isMdns) {
        return null;
      }

      // For .local and mDNS names, prefer mDNS resolution first
      if (isMdns) {
        try {
          final client = MDnsClient();
          await client.start();
          // Try IPv4 address records
          await for (final rec in client.lookup<IPAddressResourceRecord>(
            ResourceRecordQuery.addressIPv4(hostname),
          )) {
            final ip = rec.address.address;
            client.stop();
            // 'mDNS IPv4 resolved: $ip');
            return ip;
          }
          // Fallback to IPv6 address records
          await for (final rec in client.lookup<IPAddressResourceRecord>(
            ResourceRecordQuery.addressIPv6(hostname),
          )) {
            final ip = rec.address.address;
            client.stop();
            // 'mDNS IPv6 resolved: $ip');
            return ip;
          }
          client.stop();
        } catch (e) {
          // 'mDNS resolution failed for $hostname: $e');
        }
      }

      // No resolution result
    } catch (e) {
      // 'Failed to resolve IP for $hostname: $e');
    }
    return null;
  }

  bool _isIpAddress(String host) {
    // Simple check for IPv4 dotted quad or IPv6 presence of ':'
    if (host.contains(':')) return true; // IPv6
    final parts = host.split('.');
    if (parts.length != 4) return false;
    for (final p in parts) {
      final n = int.tryParse(p);
      if (n == null || n < 0 || n > 255) return false;
    }
    return true;
  }

  /// Get current device's IPv4 address
  Future<String?> _getCurrentDeviceIP() async {
    try {
      // Get all network interfaces
      for (final interface in await NetworkInterface.list()) {
        for (final addr in interface.addresses) {
          // Look for IPv4 addresses that are not loopback
          if (addr.type == InternetAddressType.IPv4 && !addr.isLoopback) {
            // 'Found device IP: ${addr.address}');
            return addr.address;
          }
        }
      }
    } catch (e) {
      // 'Error getting device IP: $e');
    }
    return null;
  }

  /// Generate IP list based on current device's subnet
  Future<List<String>> _generateIPList() async {
    final deviceIP = await _getCurrentDeviceIP();
    if (deviceIP == null) {
      // 'Could not determine device IP, using fallback list');
      return [
        '192.168.1.1',
        '192.168.1.2',
        '192.168.1.3',
        '192.168.1.4',
        '192.168.1.5',
        '192.168.0.1',
        '192.168.0.2',
        '192.168.0.3',
        '192.168.0.4',
        '192.168.0.5',
      ];
    }

    // Parse the IP address to get subnet
    final parts = deviceIP.split('.');
    if (parts.length != 4) {
      // 'Invalid IP format: $deviceIP');
      return [];
    }

    final subnet = '${parts[0]}.${parts[1]}.${parts[2]}';
      // Detected subnet: $subnet.x');

    // Generate IP list for the current subnet
    final ipList = <String>[];
    
    // Add common router/gateway IPs
    ipList.add('$subnet.1');
    
    // Add IPs from 2 to 20 in the current subnet
    for (int i = 2; i <= 20; i++) {
      ipList.add('$subnet.$i');
    }
    
    // If we're not on 192.168.x.x, also check common subnets
    if (!deviceIP.startsWith('192.168.')) {
      // Add common 192.168.x.x subnets
      for (int i = 1; i <= 5; i++) {
        ipList.add('192.168.$i.1');
        for (int j = 2; j <= 10; j++) {
          ipList.add('192.168.$i.$j');
        }
      }
    }

      // Generated IP list with ${ipList.length} addresses');
    return ipList;
  }

  /// Manual scan for common Young Home IPs
  Future<void> scanCommonIPs() async {
      // Starting manual IP scan for Young Home addresses...');
    
    final commonIPs = await _generateIPList();

    for (final ip in commonIPs) {
      if (!_isDiscovering) break;
      
      try {
        // 'Checking IP: $ip:8123');
        final socket = await Socket.connect(ip, 8123, timeout: Duration(seconds: 3));
        await socket.close();
        
        // If we can connect, it might be Young Home
        final server = DiscoveredServer(
          name: 'Young Home',
          ipAddress: ip,
          baseUrl: 'http://$ip:8123',
          version: 'Unknown',
          locationName: 'Discovered via IP scan',
        );

        if (!_discoveredServers.any((s) => s.ipAddress == server.ipAddress && s.port == server.port)) {
          // 'Found potential Young Home at: $ip');
          _discoveredServers.add(server);
          notifyListeners();
        }
      } catch (e) {
        // 'No service at $ip:8123 - $e');
      }
    }
    
      // Manual IP scan completed. Found ${_discoveredServers.length} servers');
  }

  /// Direct check for specific IP with port scanning
  Future<void> checkSpecificIP(String ip) async {
      // Checking specific IP: $ip with port scan');
    
    final commonPorts = [8123, 80, 443, 8080, 8443, 5000, 3000];
    
    for (final port in commonPorts) {
      try {
        // 'Checking $ip:$port');
        final socket = await Socket.connect(ip, port, timeout: Duration(seconds: 3));
        await socket.close();
        
        final server = DiscoveredServer(
          name: 'Young Home',
          ipAddress: ip,
          baseUrl: 'http://$ip:$port',
          version: 'Unknown',
          locationName: 'Manual Entry (Port $port)',
          port: port,
        );

        // Apply home assistance filtering
        if (_isHomeAssistanceServer(server)) {
          if (!_discoveredServers.any((s) => s.ipAddress == server.ipAddress && s.port == server.port)) {
            // 'Found home assistance service at: $ip:$port');
            _discoveredServers.add(server);
            notifyListeners();
            
            // Trigger auto-login check for every server discovered
            // 'Server discovered via IP scan (${_discoveredServers.length} total), triggering auto-login check...');
            triggerAutoLoginCheck();
          }
        } else {
          // 'Filtered out non-home assistance service at: $ip:$port');
        }
        break; // Found a service, stop scanning
      } catch (e) {
        // 'No service at $ip:$port - $e');
      }
    }
  }

  /// Add a manually entered server
  void addManualServer(DiscoveredServer server) {
    // Apply home assistance filtering for manual entries too
    if (_isHomeAssistanceServer(server)) {
      if (!_discoveredServers.any((s) => s.ipAddress == server.ipAddress && s.port == server.port)) {
        // 'Adding manual home assistance server: ${server.name} at ${server.ipAddress}:${server.port}');
        _discoveredServers.add(server);
        notifyListeners();
        
        // Trigger auto-login check for every server discovered
        // 'Server added manually (${_discoveredServers.length} total), triggering auto-login check...');
        triggerAutoLoginCheck();
      } else {
        // 'Home assistance server already exists: ${server.name} at ${server.ipAddress}:${server.port}');
      }
    } else {
      // 'Filtered out non-home assistance manual server: ${server.name} at ${server.ipAddress}');
    }
  }

  /// Check if a discovered server is a home assistance server
  /// Based on Home Assistant's official discovery patterns from:
  /// https://developers.home-assistant.io/docs/api/native-app-integration/setup/#authenticating-the-user
  bool _isHomeAssistanceServer(DiscoveredServer server) {
    final name = server.name.toLowerCase();
    final locationName = server.locationName?.toLowerCase() ?? '';
    
    // Home Assistant official discovery indicators
    final homeAssistantKeywords = [
      'home assistant',
      'homeassistant',
      'hass',
      'young home', // Your specific brand
    ];
    
    // Check if name contains official Home Assistant keywords
    for (final keyword in homeAssistantKeywords) {
      if (name.contains(keyword)) {
        return true;
      }
    }
    
    // Check if location name contains Home Assistant keywords
    for (final keyword in homeAssistantKeywords) {
      if (locationName.contains(keyword)) {
        return true;
      }
    }
    
    // Filter out common non-home assistance devices (based on typical network discovery)
    final nonHomeAssistantKeywords = [
      'printer',
      'canon',
      'hp',
      'brother',
      'epson',
      'lexmark',
      'xerox',
      'ricoh',
      'kyocera',
      'scanner',
      'fax',
      'copier',
      'mfp',
      'laserjet',
      'deskjet',
      'inkjet',
      'colorjet',
      'multifunction',
      'network printer',
      'wireless printer',
      'airprint',
      'google',
      'chromecast',
      'roku',
      'apple tv',
      'fire tv',
      'smart tv',
      'router',
      'modem',
      'access point',
      'nas',
      'synology',
      'qnap',
      'netgear',
      'linksys',
      'd-link',
      'tp-link',
      'asus',
      'buffalo',
      'western digital',
      'seagate',
      'my cloud',
      'time machine',
      'backup',
      'media server',
      'plex',
      'kodi',
      'emby',
      'jellyfin',
    ];
    
    // Check if name contains non-home assistance keywords
    for (final keyword in nonHomeAssistantKeywords) {
      if (name.contains(keyword)) {
        return false;
      }
    }
    
    // Check for Home Assistant's default port (8123)
    // According to Home Assistant docs, this is the standard port
    if (server.port != null && server.port == 8123) {
      return true;
    }
    
    // Check for Home Assistant specific base URL patterns
    if (server.baseUrl != null) {
      final baseUrl = server.baseUrl!.toLowerCase();
      if (baseUrl.contains('home-assistant') || 
          baseUrl.contains('homeassistant') ||
          baseUrl.contains('hass') ||
          baseUrl.contains('young-home') ||
          baseUrl.contains('younghome')) {
        return true;
      }
    }
    
    // Check for Home Assistant's official service type in the discovery
    // Home Assistant uses _home-assistant._tcp.local. for zeroconf discovery
    if (name.contains('_home-assistant._tcp') || 
        name.contains('home-assistant._tcp') ||
        locationName.contains('_home-assistant._tcp') ||
        locationName.contains('home-assistant._tcp')) {
      return true;
    }
    
    // For manual entries and custom setups, be more permissive
    // but still filter out obvious non-home assistance devices
    if (name == 'home' || name == 'assistant' || name == 'automation') {
      return true;
    }
    
    // If we can't determine and it's not obviously a non-home device,
    // be conservative and include it for custom setups
    return true;
  }

  /// Network diagnostics
  Future<void> runNetworkDiagnostics() async {
      // === Network Diagnostics ===');
    
    // Get current device IP
    final deviceIP = await _getCurrentDeviceIP();
      // Current device IP: ${deviceIP ?? 'Unknown'}');
    
    // Check if we can resolve common hostnames
    try {
      final addresses = await InternetAddress.lookup('google.com');
      // 'Internet connectivity: OK (${addresses.first.address})');
    } catch (e) {
      // 'Internet connectivity: FAILED - $e');
    }
    
    // Check local network connectivity using device's subnet
    if (deviceIP != null) {
      final parts = deviceIP.split('.');
      if (parts.length == 4) {
        final gatewayIP = '${parts[0]}.${parts[1]}.${parts[2]}.1';
        try {
          final addresses = await InternetAddress.lookup(gatewayIP);
          // 'Local network ($gatewayIP): OK');
        } catch (e) {
          // 'Local network ($gatewayIP): FAILED - $e');
        }
      }
    }
    
    // Try ping-like test on device's own IP
    if (deviceIP != null) {
      final testPorts = [22, 80, 443, 8080, 8123];
      for (final port in testPorts) {
        try {
          final socket = await Socket.connect(deviceIP, port, timeout: Duration(seconds: 2));
          await socket.close();
          // '$deviceIP:$port: REACHABLE');
        } catch (e) {
          // '$deviceIP:$port: UNREACHABLE - $e');
        }
      }
    }
    
      // === End Network Diagnostics ===');
  }

  /// Clear discovered servers and reset state
  void clearDiscoveredServers() {
    _discoveredServers.clear();
    _hasError = false;
    _errorMessage = '';
    notifyListeners();
  }

  /// Extract service name from domain name
  String _extractServiceName(String domainName) {
    // Remove service type and domain suffix
    final parts = domainName.split('.');
    if (parts.isNotEmpty) {
      return parts[0];
    }
    return domainName;
  }

  @override
  void dispose() {
    stopDiscovery();
    super.dispose();
  }
}
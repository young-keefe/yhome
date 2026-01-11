import '../models/discovered_server.dart';

class ServerManager {
  static final ServerManager _instance = ServerManager._internal();
  factory ServerManager() => _instance;
  ServerManager._internal();

  DiscoveredServer? _selectedServer;

  // Getters
  DiscoveredServer? get selectedServer => _selectedServer;
  String? get serverBaseUrl => _selectedServer?.baseUrl;
  String? get serverIpAddress => _selectedServer?.ipAddress;
  int? get serverPort => _selectedServer?.port;

  // Setters
  void setSelectedServer(DiscoveredServer server) {
    _selectedServer = server;
  }

  void clearSelectedServer() {
    _selectedServer = null;
  }

  // Helper method to get the base URL for API calls
  String getApiBaseUrl() {
    if (_selectedServer?.baseUrl != null) {
      return _selectedServer!.baseUrl!;
    } else if (_selectedServer?.ipAddress != null) {
      final port = _selectedServer!.port ?? 8123; // Use discovered port or default to 8123
      final ipAddress = _selectedServer!.ipAddress!;
      
      // Check if it's an IPv6 address (contains colons and no dots)
      if (ipAddress.contains(':') && !ipAddress.contains('.')) {
        // IPv6 address - wrap in square brackets
        return 'http://[$ipAddress]:$port';
      } else {
        // IPv4 address - use as is
        return 'http://$ipAddress:$port';
      }
    } else {
      return 'http://localhost:8123'; // Fallback
    }
  }

  // Helper method to get the client_id for API calls
  String getClientId() {
    return getApiBaseUrl() + '/';
  }

  // Set server from last logged in server data
  void setServerFromLastLogin(String ip, int port, String name, String? baseUrl) {
    _selectedServer = DiscoveredServer(
      name: name,
      ipAddress: ip,
      port: port,
      baseUrl: baseUrl,
      version: null,
      locationName: 'Last Logged In Server',
    );
  }
}

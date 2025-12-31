import 'package:flutter/foundation.dart';
import '../models/discovered_server.dart';
import '../services/service_discovery_service.dart';

enum DiscoveryState {
  initial,
  searching,
  serversFound,
  noServersFound,
  error,
}

class ServerDiscoveryViewModel extends ChangeNotifier {
  final ServiceDiscoveryService _discoveryService;
  
  DiscoveryState _state = DiscoveryState.initial;
  List<DiscoveredServer> _servers = [];
  String? _errorMessage;
  
  DiscoveryState get state => _state;
  List<DiscoveredServer> get servers => _servers;
  String? get errorMessage => _errorMessage;
  bool get isSearching => _state == DiscoveryState.searching;
  bool get hasServers => _servers.isNotEmpty;

  ServerDiscoveryViewModel(this._discoveryService) {
    _initializeDiscovery();
  }

  void _initializeDiscovery() {
    _discoveryService.discoveredServers.listen(
      (servers) {
        _servers = servers;
        if (servers.isNotEmpty) {
          _state = DiscoveryState.serversFound;
        } else {
          _state = DiscoveryState.searching;
        }
        notifyListeners();
      },
      onError: (error) {
        _errorMessage = error.toString();
        _state = DiscoveryState.error;
        notifyListeners();
      },
    );
  }

  Future<void> startDiscovery() async {
    _state = DiscoveryState.searching;
    _servers.clear();
    _errorMessage = null;
    notifyListeners();
    
    try {
      await _discoveryService.startDiscovery();
      
      // Set timeout for no servers found
      Future.delayed(const Duration(seconds: 10), () {
        if (_state == DiscoveryState.searching && _servers.isEmpty) {
          _state = DiscoveryState.noServersFound;
          notifyListeners();
        }
      });
    } catch (e) {
      _errorMessage = e.toString();
      _state = DiscoveryState.error;
      notifyListeners();
    }
  }

  Future<void> stopDiscovery() async {
    await _discoveryService.stopDiscovery();
  }

  void selectServer(DiscoveredServer server) {
    debugPrint('Selected server: ${server.name} at ${server.ipAddress}');
    // TODO: Navigate to server details or authentication
  }

  @override
  void dispose() {
    _discoveryService.stopDiscovery();
    super.dispose();
  }
}

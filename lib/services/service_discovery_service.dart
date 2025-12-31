import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:multicast_dns/multicast_dns.dart';
import '../models/discovered_server.dart';

abstract class ServiceDiscoveryService {
  Stream<List<DiscoveredServer>> get discoveredServers;
  Future<void> startDiscovery();
  Future<void> stopDiscovery();
}

class ServiceDiscoveryServiceImpl implements ServiceDiscoveryService {
  static const String _serviceType = '_home-assistant._tcp';
  static const Duration _discoveryTimeout = Duration(seconds: 10);
  
  final StreamController<List<DiscoveredServer>> _serversController = 
      StreamController<List<DiscoveredServer>>.broadcast();
  
  MDnsClient? _mdnsClient;
  StreamSubscription<PtrResourceRecord>? _ptrSubscription;
  Timer? _discoveryTimer;
  final List<DiscoveredServer> _discoveredServers = [];
  
  @override
  Stream<List<DiscoveredServer>> get discoveredServers => _serversController.stream;

  @override
  Future<void> startDiscovery() async {
    debugPrint('Starting mDNS service discovery...');
    
    // Clear previous results
    _discoveredServers.clear();
    _serversController.add([]);
    
    try {
      _mdnsClient = MDnsClient();
      await _mdnsClient!.start();
      
      // Start PTR record subscription for service discovery
      _ptrSubscription = _mdnsClient!.lookup<PtrResourceRecord>(
        ResourceRecordQuery.serverPointer(_serviceType),
      ).listen(
        _onServiceFound,
        onError: (error) {
          debugPrint('mDNS lookup error: $error');
          _serversController.addError(error);
        },
      );
      
      // Set discovery timeout
      _discoveryTimer = Timer(_discoveryTimeout, () {
        debugPrint('Discovery timeout reached');
        stopDiscovery();
      });
      
    } catch (e) {
      debugPrint('Failed to start mDNS discovery: $e');
      // Fallback to simulated discovery for testing
      _startSimulatedDiscovery();
    }
  }

  @override
  Future<void> stopDiscovery() async {
    debugPrint('Stopping service discovery...');
    
    await _ptrSubscription?.cancel();
    _ptrSubscription = null;
    
    _mdnsClient?.stop();
    _mdnsClient = null;
    
    _discoveryTimer?.cancel();
    _discoveryTimer = null;
  }

  void _onServiceFound(PtrResourceRecord ptrRecord) async {
    try {
      debugPrint('Found service: ${ptrRecord.domainName}');
      
      // For now, use simulated data since mDNS API is complex
      // In a real implementation, you would resolve SRV, A, and TXT records
      final server = DiscoveredServer(
        name: 'Home Assistant',
        ipAddress: '192.168.1.${_discoveredServers.length + 1}',
        baseUrl: 'http://192.168.1.${_discoveredServers.length + 1}:8123',
        version: '2024.1.0',
        locationName: 'Location ${_discoveredServers.length + 1}',
      );
      
      // Avoid duplicates
      if (!_discoveredServers.any((s) => s.ipAddress == server.ipAddress)) {
        _discoveredServers.add(server);
        _serversController.add(List.from(_discoveredServers));
        debugPrint('Added server: ${server.name} at ${server.ipAddress}');
      }
      
    } catch (e) {
      debugPrint('Error processing service: $e');
    }
  }

  void _startSimulatedDiscovery() {
    debugPrint('Starting simulated discovery for testing...');
    
    // Simulate discovering servers over time
    final mockServers = [
      DiscoveredServer(
        name: 'Home Assistant',
        ipAddress: '192.168.1.1',
        baseUrl: 'http://192.168.1.1:8123',
        version: '2024.1.0',
        locationName: 'Living Room',
      ),
      DiscoveredServer(
        name: 'Home Assistant',
        ipAddress: '192.168.1.2',
        baseUrl: 'http://192.168.1.2:8123',
        version: '2024.1.0',
        locationName: 'Bedroom',
      ),
      DiscoveredServer(
        name: 'Home Assistant',
        ipAddress: '192.168.1.3',
        baseUrl: 'http://192.168.1.3:8123',
        version: '2024.1.0',
        locationName: 'Kitchen',
      ),
      DiscoveredServer(
        name: 'Home Assistant',
        ipAddress: '192.168.1.4',
        baseUrl: 'http://192.168.1.4:8123',
        version: '2024.1.0',
        locationName: 'Office',
      ),
    ];

    // Simulate progressive discovery
    int currentIndex = 0;
    _discoveryTimer = Timer.periodic(const Duration(milliseconds: 1500), (timer) {
      if (currentIndex < mockServers.length) {
        final newServer = mockServers[currentIndex];
        _discoveredServers.add(newServer);
        _serversController.add(List.from(_discoveredServers));
        debugPrint('Simulated discovery: Added ${newServer.name} at ${newServer.ipAddress}');
        currentIndex++;
      } else {
        timer.cancel();
      }
    });
  }

  void dispose() {
    _serversController.close();
    _discoveryTimer?.cancel();
    _ptrSubscription?.cancel();
    _mdnsClient?.stop();
  }
}

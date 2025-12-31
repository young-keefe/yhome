import 'package:flutter/foundation.dart';

class DetectedDevice {
  final String id;
  final String name;
  final String type;
  final bool isConnected;

  DetectedDevice({
    required this.id,
    required this.name,
    required this.type,
    this.isConnected = false,
  });
}

class DetectedDevicesViewModel extends ChangeNotifier {
  List<DetectedDevice> _devices = [];
  bool _isLoading = false;
  String? _errorMessage;
  
  List<DetectedDevice> get devices => _devices;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  int get deviceCount => _devices.length;
  
  DetectedDevicesViewModel() {
    _loadDevices();
  }
  
  void _loadDevices() {
    _isLoading = true;
    notifyListeners();
    
    // Simulate loading devices
    Future.delayed(const Duration(seconds: 2), () {
      _devices = [
        DetectedDevice(id: '1', name: 'Smart Light 1', type: 'Light'),
        DetectedDevice(id: '2', name: 'Smart Light 2', type: 'Light'),
        DetectedDevice(id: '3', name: 'Smart Light 3', type: 'Light'),
        DetectedDevice(id: '4', name: 'Smart Light 4', type: 'Light'),
        DetectedDevice(id: '5', name: 'Smart Light 5', type: 'Light'),
        DetectedDevice(id: '6', name: 'Smart Light 6', type: 'Light'),
        DetectedDevice(id: '7', name: 'Smart Light 7', type: 'Light'),
        DetectedDevice(id: '8', name: 'Smart Light 8', type: 'Light'),
        DetectedDevice(id: '9', name: 'Smart Light 9', type: 'Light'),
        DetectedDevice(id: '10', name: 'Smart Light 10', type: 'Light'),
        DetectedDevice(id: '11', name: 'Smart Light 11', type: 'Light'),
        DetectedDevice(id: '12', name: 'Smart Light 12', type: 'Light'),
      ];
      _isLoading = false;
      notifyListeners();
    });
  }
  
  void toggleDeviceConnection(String deviceId) {
    final index = _devices.indexWhere((device) => device.id == deviceId);
    if (index != -1) {
      _devices[index] = DetectedDevice(
        id: _devices[index].id,
        name: _devices[index].name,
        type: _devices[index].type,
        isConnected: !_devices[index].isConnected,
      );
      notifyListeners();
    }
  }
  
  Future<bool> finishSetup() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      // Simulate API call to save device configurations
      await Future.delayed(const Duration(seconds: 2));
      
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Failed to complete setup: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
  
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class DeviceDetailsViewModel extends ChangeNotifier {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _areaController = TextEditingController();
  final TextEditingController _labelController = TextEditingController();

  TextEditingController get nameController => _nameController;
  TextEditingController get areaController => _areaController;
  TextEditingController get labelController => _labelController;

  void saveDeviceDetails() {
    // Handle saving device details
    // This would typically involve API calls or local storage
    
    // Clear the form after saving
    _nameController.clear();
    _areaController.clear();
    _labelController.clear();
    
    notifyListeners();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _areaController.dispose();
    _labelController.dispose();
    super.dispose();
  }
}

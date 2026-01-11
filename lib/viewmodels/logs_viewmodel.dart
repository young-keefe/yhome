import 'package:flutter/material.dart';
import '../screens/logs_screen.dart';

class LogsViewModel extends ChangeNotifier {
  String _selectedFilter = 'All';
  List<LogItem> _logs = [];

  String get selectedFilter => _selectedFilter;
  List<LogItem> get logs => _logs;

  LogsViewModel() {
    _initializeLogs();
  }

  void setFilter(String filter) {
    _selectedFilter = filter;
    notifyListeners();
  }

  void _initializeLogs() {
    _logs = [
      LogItem(
        type: 'Info',
        message: 'Device "Living Room Light" connected successfully',
        time: '2 minutes ago',
        details: 'Device ID: LR_LIGHT_001, IP: 192.168.1.105',
      ),
      LogItem(
        type: 'Warning',
        message: 'Low battery detected on "Bedroom Sensor"',
        time: '15 minutes ago',
        details: 'Battery level: 15%, estimated remaining: 2 days',
      ),
      LogItem(
        type: 'Error',
        message: 'Failed to connect to "Kitchen Camera"',
        time: '1 hour ago',
        details: 'Connection timeout after 30 seconds. Check network connectivity.',
      ),
      LogItem(
        type: 'Info',
        message: 'Scene "Good Morning" activated',
        time: '2 hours ago',
        details: 'Triggered by: Sunrise automation at 6:30 AM',
      ),
      LogItem(
        type: 'Info',
        message: 'User "John Doe" logged in',
        time: '3 hours ago',
        details: 'Login from: Mobile App, Location: Home',
      ),
      LogItem(
        type: 'Warning',
        message: 'Temperature sensor offline',
        time: '4 hours ago',
        details: 'Sensor "Garage Temperature" has not reported for 2 hours',
      ),
      LogItem(
        type: 'Info',
        message: 'Automation "Night Mode" executed',
        time: '6 hours ago',
        details: 'All lights dimmed to 20%, security cameras activated',
      ),
      LogItem(
        type: 'Error',
        message: 'Failed to sync with cloud service',
        time: '8 hours ago',
        details: 'Network error: Unable to reach cloud servers',
      ),
      LogItem(
        type: 'Info',
        message: 'Device "Front Door Lock" unlocked',
        time: '12 hours ago',
        details: 'Unlocked by: Mobile App, User: Jane Doe',
      ),
      LogItem(
        type: 'Info',
        message: 'System backup completed',
        time: '1 day ago',
        details: 'Backup size: 2.3GB, Duration: 15 minutes',
      ),
    ];
  }

  List<LogItem> get filteredLogs {
    if (_selectedFilter == 'All') {
      return _logs;
    }
    return _logs.where((log) => log.type.toLowerCase() == _selectedFilter.toLowerCase()).toList();
  }
}

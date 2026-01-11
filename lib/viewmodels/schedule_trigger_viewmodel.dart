import 'package:flutter/foundation.dart';

class ScheduleTriggerViewModel extends ChangeNotifier {
  final List<String> _selectedDays = [];
  bool _isAm = true;
  String _endsType = 'never';

  final bool isEditMode;
  final String? editAutomationId;
  final dynamic automateViewModel; // AutomateViewModel, but using dynamic to avoid circular dependency

  List<String> get selectedDays => _selectedDays;
  bool get isAm => _isAm;
  String get endsType => _endsType;

  ScheduleTriggerViewModel({
    this.isEditMode = false,
    this.editAutomationId,
    this.automateViewModel,
  }) {
    // Pre-fill schedule details if in edit mode
    if (isEditMode && editAutomationId != null && automateViewModel != null) {
      _preFillScheduleForEdit();
    }
  }

  void toggleDay(String day) {
    if (_selectedDays.contains(day)) {
      _selectedDays.remove(day);
    } else {
      _selectedDays.add(day);
    }
    notifyListeners();
  }

  void setAmPm(bool isAm) {
    _isAm = isAm;
    notifyListeners();
  }

  void setEndsType(String type) {
    _endsType = type;
    notifyListeners();
  }

  /// Pre-fill schedule details from automation triggers in edit mode
  Future<void> _preFillScheduleForEdit() async {
    if (automateViewModel == null || editAutomationId == null) {
      return;
    }

    try {
      final result = await (automateViewModel as dynamic).getAutomationFromServer(editAutomationId!);
      if (result == null || result.containsKey('error')) {
        return;
      }

      // Support both 'trigger' (singular) and 'triggers' (plural) for backward compatibility
      final triggers = result['triggers'] as List<dynamic>? ?? result['trigger'] as List<dynamic>? ?? [];

      // Find time/time_pattern triggers
      for (var trigger in triggers) {
        if (trigger is Map<String, dynamic>) {
          // Support both 'platform' (old) and 'trigger' (new) format
          final platform = trigger['platform']?.toString() ?? trigger['trigger']?.toString();
          
          if (platform == 'time' || platform == 'time_pattern') {
            // Parse time trigger
            if (platform == 'time') {
              final at = trigger['at']?.toString();
              if (at != null) {
                // Parse time (format: "HH:MM:SS" or "HH:MM")
                final timeParts = at.split(':');
                if (timeParts.length >= 2) {
                  final hour = int.tryParse(timeParts[0]) ?? 7;
                  final minute = int.tryParse(timeParts[1]) ?? 0;
                  
                  _isAm = hour < 12;
                  // Store hour in 12-hour format for UI
                  final hour12 = hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour);
                }
              }
              
              // Parse days of week if available
              final weekdays = trigger['weekday'] as List<dynamic>?;
              if (weekdays != null && weekdays.isNotEmpty) {
                _selectedDays.clear();
                for (var day in weekdays) {
                  final dayStr = day.toString().toLowerCase();
                  // Map Home Assistant weekday format to our two-letter codes
                  final dayMap = {
                    'mon': 'Mo', // Monday
                    'tue': 'Tu', // Tuesday
                    'wed': 'We', // Wednesday
                    'thu': 'Th', // Thursday
                    'fri': 'Fr', // Friday
                    'sat': 'Sa', // Saturday
                    'sun': 'Su', // Sunday
                  };
                  if (dayMap.containsKey(dayStr)) {
                    _selectedDays.add(dayMap[dayStr]!);
                  }
                }
              }
            }
          }
        }
      }

      notifyListeners();
    } catch (e) {
      // Error pre-filling schedule
    }
  }
}


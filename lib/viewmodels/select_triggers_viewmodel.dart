import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../screens/select_triggers_screen.dart';

// TriggerItem is defined in select_triggers_screen.dart

class SelectTriggersViewModel extends ChangeNotifier {
  final List<TriggerItem> _triggers = [
    TriggerItem(
      id: 'schedule',
      name: 'Schedule',
      description: 'At a specific time and day in the week',
      icon: Icons.access_time,
      isSelected: false,
    ),
    TriggerItem(
      id: 'device',
      name: 'Device',
      description: 'When something happens to a device',
      icon: Icons.devices,
      isSelected: false,
    ),
  ];

  final bool isEditMode;
  final String? editAutomationId;
  final dynamic automateViewModel; // AutomateViewModel, but using dynamic to avoid circular dependency

  List<TriggerItem> get triggers => _triggers;
  
  List<TriggerItem> get selectedTriggers => _triggers.where((trigger) => trigger.isSelected).toList();

  SelectTriggersViewModel({
    this.isEditMode = false,
    this.editAutomationId,
    this.automateViewModel,
  }) {
    // Pre-select triggers if in edit mode
    if (isEditMode && editAutomationId != null && automateViewModel != null) {
      _preSelectTriggersForEdit();
    }
  }

  void toggleTriggerSelection(String triggerId) {
    final triggerIndex = _triggers.indexWhere((trigger) => trigger.id == triggerId);
    if (triggerIndex != -1) {
      _triggers[triggerIndex].isSelected = !_triggers[triggerIndex].isSelected;
      notifyListeners();
    }
  }

  /// Pre-select triggers based on automation config in edit mode
  Future<void> _preSelectTriggersForEdit() async {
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

      // Determine which trigger types are present
      bool hasSchedule = false;
      bool hasDevice = false;

      for (var trigger in triggers) {
        if (trigger is Map<String, dynamic>) {
          // Support both 'platform' (old) and 'trigger' (new) format
          final platform = trigger['platform']?.toString() ?? trigger['trigger']?.toString();
          
          if (platform == 'time' || platform == 'time_pattern') {
            hasSchedule = true;
          } else if (platform == 'device' || platform == 'state') {
            hasDevice = true;
          }
        }
      }

      // Pre-select triggers
      for (var trigger in _triggers) {
        if (trigger.id == 'schedule' && hasSchedule) {
          trigger.isSelected = true;
        } else if (trigger.id == 'device' && hasDevice) {
          trigger.isSelected = true;
        }
      }

      notifyListeners();
    } catch (e) {
      // Error pre-selecting triggers
    }
  }
}

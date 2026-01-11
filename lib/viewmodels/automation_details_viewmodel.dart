import 'package:flutter/foundation.dart';

class AutomationDetailsViewModel extends ChangeNotifier {
  String _automationName = 'Dim Living Room';
  String _automationDescription = 'Dims the living room lights to prepare for a movie.';

  String get automationName => _automationName;
  String get automationDescription => _automationDescription;

  void setAutomationName(String name) {
    _automationName = name;
    notifyListeners();
  }

  void setAutomationDescription(String description) {
    _automationDescription = description;
    notifyListeners();
  }
}

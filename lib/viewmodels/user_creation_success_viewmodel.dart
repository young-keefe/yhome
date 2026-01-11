import 'package:flutter/foundation.dart';

class UserCreationSuccessViewModel extends ChangeNotifier {
  bool _isVisible = true;

  bool get isVisible => _isVisible;

  void hidePopup() {
    _isVisible = false;
    notifyListeners();
  }
}

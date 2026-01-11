import 'package:flutter/foundation.dart';

class ErrorPopupViewModel extends ChangeNotifier {
  bool _isVisible = true;

  bool get isVisible => _isVisible;

  void hidePopup() {
    _isVisible = false;
    notifyListeners();
  }
}

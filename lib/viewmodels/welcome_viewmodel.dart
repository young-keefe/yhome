import 'package:flutter/foundation.dart';
import '../services/session_manager.dart';

class WelcomeViewModel extends ChangeNotifier {
  bool _isLoading = false;
  
  bool get isLoading => _isLoading;
  
  void startOnboarding() {
    _isLoading = true;
    notifyListeners();
    
    // Mark first time as completed
    SessionManager.setFirstTimeCompleted();
    
    // Simulate some processing time
    Future.delayed(const Duration(milliseconds: 500), () {
      _isLoading = false;
      notifyListeners();
    });
  }
  
}

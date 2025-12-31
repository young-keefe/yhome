import 'package:flutter/foundation.dart';
import '../services/session_manager.dart';

class LoginViewModel extends ChangeNotifier {
  String _username = '';
  String _password = '';
  
  bool _isPasswordVisible = false;
  bool _isLoading = false;
  String? _errorMessage;
  
  // Getters
  String get username => _username;
  String get password => _password;
  bool get isPasswordVisible => _isPasswordVisible;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  
  bool get isFormValid => _username.isNotEmpty && _password.isNotEmpty;
  
  // Setters
  void setUsername(String value) {
    _username = value;
    _clearError();
    notifyListeners();
  }
  
  void setPassword(String value) {
    _password = value;
    _clearError();
    notifyListeners();
  }
  
  void togglePasswordVisibility() {
    _isPasswordVisible = !_isPasswordVisible;
    notifyListeners();
  }
  
  void _clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }
  
  Future<bool> login() async {
    if (!isFormValid) {
      _errorMessage = 'Please fill in all fields';
      notifyListeners();
      return false;
    }
    
    _isLoading = true;
    notifyListeners();
    
    try {
      // Simulate API call
      await Future.delayed(const Duration(seconds: 2));
      
      // Simulate login validation
      if (_username == 'user_one' && _password == 'H0bbit\$11!') {
        // Save login state and username
        await SessionManager.setLoggedIn(true);
        await SessionManager.saveUsername(_username);
        
        _isLoading = false;
        notifyListeners();
        return true;
      } else {
        _errorMessage = 'Invalid Username or Password';
        _isLoading = false;
        notifyListeners();
        return false;
      }
    } catch (e) {
      _errorMessage = 'Login failed: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}

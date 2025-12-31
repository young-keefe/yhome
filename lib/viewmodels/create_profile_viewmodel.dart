import 'package:flutter/foundation.dart';
import '../services/session_manager.dart';

class CreateProfileViewModel extends ChangeNotifier {
  String _username = '';
  String _password = '';
  String _confirmPassword = '';
  String _displayName = '';
  
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isLoading = false;
  String? _errorMessage;
  
  // Getters
  String get username => _username;
  String get password => _password;
  String get confirmPassword => _confirmPassword;
  String get displayName => _displayName;
  bool get isPasswordVisible => _isPasswordVisible;
  bool get isConfirmPasswordVisible => _isConfirmPasswordVisible;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  
  bool get isFormValid => 
      _username.isNotEmpty && 
      _password.isNotEmpty && 
      _confirmPassword.isNotEmpty && 
      _displayName.isNotEmpty &&
      _password == _confirmPassword;
  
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
  
  void setConfirmPassword(String value) {
    _confirmPassword = value;
    _clearError();
    notifyListeners();
  }
  
  void setDisplayName(String value) {
    _displayName = value;
    _clearError();
    notifyListeners();
  }
  
  void togglePasswordVisibility() {
    _isPasswordVisible = !_isPasswordVisible;
    notifyListeners();
  }
  
  void toggleConfirmPasswordVisibility() {
    _isConfirmPasswordVisible = !_isConfirmPasswordVisible;
    notifyListeners();
  }
  
  void _clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }
  
  bool validateForm() {
    if (_username.isEmpty) {
      _errorMessage = 'Username is required';
      notifyListeners();
      return false;
    }
    
    if (_password.isEmpty) {
      _errorMessage = 'Password is required';
      notifyListeners();
      return false;
    }
    
    if (_confirmPassword.isEmpty) {
      _errorMessage = 'Please confirm your password';
      notifyListeners();
      return false;
    }
    
    if (_displayName.isEmpty) {
      _errorMessage = 'Display name is required';
      notifyListeners();
      return false;
    }
    
    if (_password != _confirmPassword) {
      _errorMessage = 'Passwords do not match';
      notifyListeners();
      return false;
    }
    
    if (_password.length < 6) {
      _errorMessage = 'Password must be at least 6 characters';
      notifyListeners();
      return false;
    }
    
    return true;
  }
  
  Future<bool> createProfile() async {
    if (!validateForm()) {
      return false;
    }
    
    _isLoading = true;
    notifyListeners();
    
    try {
      // Simulate API call
      await Future.delayed(const Duration(seconds: 2));
      
      // Mark user as logged in after profile creation
      await SessionManager.setLoggedIn(true);
      await SessionManager.saveUsername(_username);
      
      // Simulate success
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Failed to create profile: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
  
}

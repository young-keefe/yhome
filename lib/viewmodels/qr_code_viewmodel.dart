import 'package:flutter/foundation.dart';

class QRCodeViewModel extends ChangeNotifier {
  bool _isScanning = false;
  String _scannedCode = '';

  bool get isScanning => _isScanning;
  String get scannedCode => _scannedCode;

  void startScanning() {
    _isScanning = true;
    notifyListeners();
  }

  void stopScanning() {
    _isScanning = false;
    notifyListeners();
  }

  void setScannedCode(String code) {
    _scannedCode = code;
    notifyListeners();
  }
}

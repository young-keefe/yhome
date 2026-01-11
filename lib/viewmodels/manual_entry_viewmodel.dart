import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class ManualEntryViewModel extends ChangeNotifier {
  final TextEditingController _codeController = TextEditingController();

  TextEditingController get codeController => _codeController;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }
}

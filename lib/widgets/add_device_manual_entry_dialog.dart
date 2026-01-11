import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'add_device_error_dialog.dart';
import 'add_device_success_dialog.dart';

class AddDeviceManualEntryDialog extends StatefulWidget {
  const AddDeviceManualEntryDialog({super.key});

  @override
  State<AddDeviceManualEntryDialog> createState() =>
      _AddDeviceManualEntryDialogState();
}

class _AddDeviceManualEntryDialogState
    extends State<AddDeviceManualEntryDialog> {
  final TextEditingController _codeController = TextEditingController();

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDarkMode = AppTheme.isDarkMode;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: screenWidth * 0.9,
        margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.00),
        decoration: BoxDecoration(
          color: AppTheme.popupBackground,
          borderRadius: BorderRadius.circular(screenWidth * 0.04),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            _buildHeader(context, screenWidth, screenHeight, isDarkMode),

            // Content
            Padding(
              padding: EdgeInsets.all(screenWidth * 0.05),
              child: Column(
                children: [
                  // Title
                  Text(
                    'Manual Entry',
                    style: AppTextStyles.h4(
                      color: AppTheme.popupTitleColor,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  SizedBox(height: screenHeight * 0.01),

                  // Subtitle
                  Text(
                    'Enter in the code on your device',
                    style: AppTextStyles.body(
                      color: AppTheme.popupTextColor,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  SizedBox(height: screenHeight * 0.04),

                  // Code Input Field
                  _buildCodeInputField(screenWidth, screenHeight, isDarkMode),

                  SizedBox(height: screenHeight * 0.04),

                  // Submit Button
                  _buildSubmitButton(
                    context,
                    screenWidth,
                    screenHeight,
                    isDarkMode,
                  ),

                  SizedBox(height: screenHeight * 0.02),

                  // Enter Manually Instead Button (Cancel/Back)
                  _buildCancelButton(
                    context,
                    screenWidth,
                    screenHeight,
                    isDarkMode,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return Padding(
      padding: EdgeInsets.all(screenWidth * 0.05),
      child: Row(
        children: [
          // Close button
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Icon(
              Icons.close,
              color: AppTheme.popupTitleColor,
              size: screenWidth * 0.06,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCodeInputField(
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.04,
        vertical: screenHeight * 0.015,
      ),
      decoration: BoxDecoration(
        color: AppTheme.popupBackground,
        borderRadius: BorderRadius.circular(screenWidth * 0.02),
        border: Border.all(
          color: AppTheme.popupTextColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: TextField(
        controller: _codeController,
        decoration: InputDecoration(
          border: InputBorder.none,
          hintText: 'Code',
          hintStyle: AppTextStyles.body(
            color: AppTheme.popupTextColor.withOpacity(0.5),
          ),
        ),
        style: AppTextStyles.body(
          color: AppTheme.popupTextColor,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildSubmitButton(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return GestureDetector(
      onTap: () {
        if (_codeController.text.isNotEmpty) {
          Navigator.of(context).pop();
          // Simulate connection attempt - show success or error randomly
          final isSuccess = DateTime.now().millisecond % 2 == 0;
          showDialog(
            context: context,
            barrierDismissible: true,
            builder: (context) => isSuccess
                ? const AddDeviceSuccessDialog()
                : const AddDeviceErrorDialog(),
          );
        }
      },
      child: Container(
        width: double.infinity,
        height: screenHeight * 0.06,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
        ),
        child: Center(
          child: Text(
            'Submit',
            style: AppTextStyles.body(
              color: AppTheme.popupButtonTextColor,
            ).copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildCancelButton(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(),
      child: Container(
        width: double.infinity,
        height: screenHeight * 0.06,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
        ),
        child: Center(
          child: Text(
            'Cancel',
            style: AppTextStyles.body(
              color: AppTheme.popupButtonTextColor,
            ).copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

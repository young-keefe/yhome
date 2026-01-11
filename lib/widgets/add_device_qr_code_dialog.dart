import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'add_device_manual_entry_dialog.dart';

class AddDeviceQRCodeDialog extends StatelessWidget {
  const AddDeviceQRCodeDialog({super.key});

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
                    'QR Code',
                    style: AppTextStyles.h4(
                      color: AppTheme.popupTitleColor,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  SizedBox(height: screenHeight * 0.01),

                  // Subtitle
                  Text(
                    'Make sure the camera is steady and the area is well lit',
                    style: AppTextStyles.body(
                      color: AppTheme.popupTextColor,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  SizedBox(height: screenHeight * 0.04),

                  // Camera View Area
                  _buildCameraView(
                    context,
                    screenWidth,
                    screenHeight,
                    isDarkMode,
                  ),

                  SizedBox(height: screenHeight * 0.04),

                  // Enter Manually Instead Button
                  _buildManualEntryButton(
                    context,
                    screenWidth,
                    screenHeight,
                    isDarkMode,
                  ),

                  SizedBox(height: screenHeight * 0.02),

                  // Cancel Button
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

  Widget _buildCameraView(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return GestureDetector(
      onTap: () {
        // Simulate successful QR scan
        Navigator.of(context).pop();
        // TODO: Navigate to success dialog
      },
      child: Container(
        width: double.infinity,
        height: screenHeight * 0.3,
        decoration: BoxDecoration(
          color: AppTheme.popupBackground,
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
          border: Border.all(
            color: AppTheme.popupTextColor.withOpacity(0.3),
            width: 1,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.qr_code_scanner,
                color: AppTheme.popupTitleColor,
                size: screenWidth * 0.15,
              ),
              SizedBox(height: screenHeight * 0.02),
              Text(
                'Tap to simulate QR scan',
                style: AppTextStyles.body(
                  color: AppTheme.popupTextColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildManualEntryButton(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).pop();
        showDialog(
          context: context,
          barrierDismissible: true,
          builder: (context) => const AddDeviceManualEntryDialog(),
        );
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
            'Enter Manually',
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

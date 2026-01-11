import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'add_device_manual_entry_dialog.dart';
import 'add_device_qr_code_dialog.dart';

class AddDeviceErrorDialog extends StatelessWidget {
  const AddDeviceErrorDialog({super.key});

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
                    'Connection Failed',
                    style: AppTextStyles.h4(
                      color: AppTheme.popupTitleColor,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  SizedBox(height: screenHeight * 0.01),

                  // Subtitle
                  Text(
                    'Unable to connect to your device',
                    style: AppTextStyles.body(
                      color: AppTheme.popupTextColor,
                    ),
                    textAlign: TextAlign.center,
                  ),

                  SizedBox(height: screenHeight * 0.04),

                  // Error Content
                  _buildErrorContent(
                    context,
                    screenWidth,
                    screenHeight,
                    isDarkMode,
                  ),

                  SizedBox(height: screenHeight * 0.04),

                  // Try Again Button
                  _buildTryAgainButton(
                    context,
                    screenWidth,
                    screenHeight,
                    isDarkMode,
                  ),

                  SizedBox(height: screenHeight * 0.02),

                  // Enter with QR Code Instead Button
                  _buildQRCodeButton(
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

  Widget _buildErrorContent(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    return Container(
      width: screenWidth * 0.9,
      padding: EdgeInsets.all(screenWidth * 0.05),
      decoration: BoxDecoration(
        color: AppTheme.popupBackground,
        borderRadius: BorderRadius.circular(screenWidth * 0.03),
        border: Border.all(
          color: AppTheme.popupDeleteButtonTextColor.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Text(
            'Something Went Wrong',
            style: AppTextStyles.h4(
              color: AppTheme.popupTitleColor,
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: screenHeight * 0.01),
          Text(
            'Unable to connect to your device. Please try again.',
            style: AppTextStyles.body(
              color: AppTheme.popupTextColor,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTryAgainButton(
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
            'Try Again',
            style: AppTextStyles.body(
              color: AppTheme.popupButtonTextColor,
            ).copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildQRCodeButton(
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
          builder: (context) => const AddDeviceQRCodeDialog(),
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
            'Scan QR Code',
            style: AppTextStyles.body(
              color: AppTheme.popupButtonTextColor,
            ).copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ConfirmationDialog extends StatelessWidget {
  final String title;
  final String message;
  final String primaryButtonText;
  final String secondaryButtonText;
  final VoidCallback onPrimaryAction;
  final VoidCallback onSecondaryAction;
  final bool isDestructive;

  const ConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    required this.primaryButtonText,
    required this.secondaryButtonText,
    required this.onPrimaryAction,
    required this.onSecondaryAction,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = AppTheme.isDarkMode;
    final screenWidth = MediaQuery.of(context).size.width;
    
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
      child: Container(
        width: screenWidth * 0.9,
        decoration: BoxDecoration(
          color: AppTheme.popupBackground,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: EdgeInsets.all(screenWidth * 0.06),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Title
              Text(
                title,
                style: TextStyle(
                  fontSize: screenWidth * 0.05,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.popupTitleColor,
                ),
                textAlign: TextAlign.center,
              ),
              
              SizedBox(height: screenWidth * 0.04),
              
              // Message
              Text(
                message,
                style: TextStyle(
                  fontSize: screenWidth * 0.04,
                  color: AppTheme.popupTextColor,
                ),
                textAlign: TextAlign.center,
              ),
              
              SizedBox(height: screenWidth * 0.06),
              
              // Action Buttons
              Row(
                children: [
                  // Secondary Button (Cancel)
                  Expanded(
                    child: TextButton(
                      onPressed: onSecondaryAction,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: Colors.transparent,
                      ),
                      child: Text(
                        secondaryButtonText,
                        style: TextStyle(
                          fontSize: screenWidth * 0.04,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.popupButtonTextColor,
                        ),
                      ),
                    ),
                  ),
                  
                  SizedBox(width: screenWidth * 0.04),
                  
                  // Primary Button (Delete/Edit)
                  Expanded(
                    child: TextButton(
                      onPressed: onPrimaryAction,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: Colors.transparent,
                      ),
                      child: Text(
                        primaryButtonText,
                        style: TextStyle(
                          fontSize: screenWidth * 0.04,
                          fontWeight: FontWeight.w500,
                          color: isDestructive 
                              ? AppTheme.popupDeleteButtonTextColor 
                              : AppTheme.popupButtonTextColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SuccessDialog extends StatelessWidget {
  final String title;
  final String message;
  final String buttonText;
  final VoidCallback onButtonPressed;

  const SuccessDialog({
    super.key,
    required this.title,
    required this.message,
    required this.buttonText,
    required this.onButtonPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isDarkMode = AppTheme.isDarkMode;
    final screenWidth = MediaQuery.of(context).size.width;
    
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
      child: Container(
        width: screenWidth * 0.9,
        decoration: BoxDecoration(
          color: AppTheme.popupBackground,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: EdgeInsets.all(screenWidth * 0.06),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Title
              Text(
                title,
                style: TextStyle(
                  fontSize: screenWidth * 0.05,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.popupTitleColor,
                ),
                textAlign: TextAlign.center,
              ),
              
              SizedBox(height: screenWidth * 0.04),
              
              // Message
              Text(
                message,
                style: TextStyle(
                  fontSize: screenWidth * 0.04,
                  color: AppTheme.popupTextColor,
                ),
                textAlign: TextAlign.center,
              ),
              
              SizedBox(height: screenWidth * 0.06),
              
              // Action Button
              TextButton(
                onPressed: onButtonPressed,
                style: TextButton.styleFrom(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  backgroundColor: Colors.transparent,
                ),
                child: Text(
                  buttonText,
                  style: TextStyle(
                    fontSize: screenWidth * 0.04,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.popupButtonTextColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

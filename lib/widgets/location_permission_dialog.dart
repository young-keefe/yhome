import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class LocationPermissionDialog extends StatelessWidget {
  final VoidCallback onOkPressed;

  const LocationPermissionDialog({super.key, required this.onOkPressed});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.formCardBackground,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: AppTheme.onboardingTitleColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.location_on,
                size: 30,
                color: AppTheme.onboardingTitleColor,
              ),
            ),

            const SizedBox(height: 20),

            // Title
            Text(
              'Please allow location permission',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppTheme.onboardingTitleColor,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 12),

            // Description
            Text(
              'Young home app need location permission to continue',
              style: TextStyle(
                fontSize: 14,
                color: AppTheme.hintsColor,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 24),

            // OK Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: onOkPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.welcomeStartButtonBg,
                  foregroundColor: AppTheme.welcomeStartButtonText,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'OK',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.welcomeStartButtonText,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

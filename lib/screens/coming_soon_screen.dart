import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../widgets/bottom_navigation_widget.dart';

class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppTheme.themeNotifier,
      builder: (context, isDarkMode, child) {
        return Scaffold(
          backgroundColor: AppTheme.peopleBackground,
          body: SafeArea(
            child: Column(
              children: [
                // Header with Back Button
                _buildHeader(context),

                // Main content - centered "Coming Soon" text
                Expanded(
                  child: Center(
                    child: Text(
                      'Coming Soon',
                      style: AppTextStyles.h2(color: AppTheme.peopleTextColor)
                          .copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              36,
                            ),
                            fontWeight: FontWeight.bold,
                          ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                // Bottom Navigation
                const BottomNavigationWidget(currentIndex: 3),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s20,
        ),
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Row(
        children: [
          // Back Button
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Icon(
                Icons.arrow_back,
                size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                color: AppTheme.peopleTextColor,
              ),
            ),
          ),
          SizedBox(
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          // Title
          Text(
            AppConstants.remoteAccess,
            style: AppTextStyles.h4(color: AppTheme.peopleTextColor).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 24),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

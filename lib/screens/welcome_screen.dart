import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../widgets/responsive_widgets.dart';
import '../viewmodels/welcome_viewmodel.dart';
import 'create_profile_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => WelcomeViewModel(),
      child: const _WelcomeScreenContent(),
    );
  }
}

class _WelcomeScreenContent extends StatelessWidget {
  const _WelcomeScreenContent();

  @override
  Widget build(BuildContext context) {
    // Set status bar style
    AppTheme.updateStatusBarStyle();
    
    return Scaffold(
      backgroundColor: AppTheme.welcomeBackground,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: ResponsiveUtils.getResponsiveContainerWidth(context),
            ),
            child: Padding(
              padding: ResponsiveUtils.getResponsiveHorizontalPadding(context),
              child: Column(
                children: [
                  // Top spacing - responsive based on screen height
                  SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s48)),

                  // Page indicator dots
                  _buildPageIndicator(context),

                  // Flexible spacer to push content to center
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Welcome title
                        Text(
                          'Welcome',
                          style: AppTextStyles.h1(color: AppTheme.welcomeTextColor).copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(context, 48),
                          ),
                        ),

                        // Spacing between title and button
                        SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s32)),

                        // Start button
                        Consumer<WelcomeViewModel>(
                          builder: (context, viewModel, child) {
                            return Container(
                              width: ResponsiveUtils.getResponsiveButtonWidth(context),
                              height: ResponsiveUtils.getResponsiveButtonHeight(context),
                              decoration: BoxDecoration(
                                color: AppTheme.welcomeStartButtonBg,
                                borderRadius: BorderRadius.circular(
                                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.shadowColor,
                                    blurRadius: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                                    offset: Offset(0, ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s2)),
                                  ),
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: viewModel.isLoading
                                      ? null
                                      : () {
                                          viewModel.startOnboarding();
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  const CreateProfileScreen(),
                                            ),
                                          );
                                        },
                                  borderRadius: BorderRadius.circular(
                                    ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
                                  ),
                                  child: Center(
                                    child: viewModel.isLoading
                                        ? SizedBox(
                                            width: ResponsiveUtils.getResponsiveIconSize(context, 20),
                                            height: ResponsiveUtils.getResponsiveIconSize(context, 20),
                                            child: CircularProgressIndicator(
                                              strokeWidth: ResponsiveUtils.isMobile(context) ? 2 : 3,
                                              valueColor: AlwaysStoppedAnimation<Color>(
                                                AppTheme.welcomeStartButtonText,
                                              ),
                                            ),
                                          )
                                        : Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.arrow_forward_rounded,
                                                size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                                                color: AppTheme.welcomeStartButtonText,
                                              ),
                                              SizedBox(width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
                                              Text(
                                                'Start',
                                                style: AppTextStyles.button(color: AppTheme.welcomeStartButtonText).copyWith(
                                                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // Bottom spacing - responsive based on screen height
                  SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s32)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPageIndicator(BuildContext context) {
    final dotSize = ResponsiveUtils.getResponsiveSpacing(context, 8);
    final dotSpacing = ResponsiveUtils.getResponsiveSpacing(context, 8);
    final activeDotWidth = ResponsiveUtils.getResponsiveSpacing(context, 16);
    final inactiveDotWidth = ResponsiveUtils.getResponsiveSpacing(context, 36);
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: activeDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarActive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: inactiveDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarInactive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: inactiveDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarInactive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: inactiveDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarInactive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
      ],
    );
  }
}

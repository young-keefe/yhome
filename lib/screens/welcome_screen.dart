import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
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
      backgroundColor: AppTheme.backgroundWhite,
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
                  // Flexible spacer to push content to center
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Welcome title
                        Text(
                          'Welcome',
                          style:
                              AppTextStyles.h1(
                                color: AppTheme.createProfileTitleColor,
                              ).copyWith(
                                fontSize: ResponsiveUtils.getResponsiveFontSize(
                                  context,
                                  AppTextStyles.h1().fontSize ?? 48,
                                ),
                                fontWeight: FontWeight.bold,
                              ),
                        ),

                        // Spacing between title and button
                        SizedBox(
                          height: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s32,
                          ),
                        ),

                        // Start button
                        Consumer<WelcomeViewModel>(
                          builder: (context, viewModel, child) {
                            return LayoutBuilder(
                              builder: (context, constraints) {
                                final bool isMobile = ResponsiveUtils.isMobile(
                                  context,
                                );
                                final double buttonWidth = isMobile
                                    ? MediaQuery.of(context).size.width * 0.6
                                    : MediaQuery.of(context).size.width * 0.42;
                                final double borderRadius =
                                    ResponsiveUtils.getResponsiveSpacing(
                                      context,
                                      AppSpacing.s12,
                                    );

                                return Center(
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      maxWidth: buttonWidth,
                                    ),
                                    child: Container(
                                      width: double.infinity,
                                      height:
                                          ResponsiveUtils.getResponsiveButtonHeight(
                                            context,
                                          ),
                                      decoration: BoxDecoration(
                                        color: AppTheme
                                            .splashButtonBackgroundColor,
                                        borderRadius: BorderRadius.circular(
                                          borderRadius,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppTheme.shadowColor,
                                            blurRadius:
                                                ResponsiveUtils.getResponsiveSpacing(
                                                  context,
                                                  AppSpacing.s8,
                                                ),
                                            offset: Offset(
                                              0,
                                              ResponsiveUtils.getResponsiveSpacing(
                                                context,
                                                AppSpacing.s2,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        borderRadius: BorderRadius.circular(
                                          borderRadius,
                                        ),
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
                                            borderRadius,
                                          ),
                                          child: Center(
                                            child: viewModel.isLoading
                                                ? SizedBox(
                                                    width:
                                                        ResponsiveUtils.getResponsiveIconSize(
                                                          context,
                                                          AppSpacing.s20,
                                                        ),
                                                    height:
                                                        ResponsiveUtils.getResponsiveIconSize(
                                                          context,
                                                          AppSpacing.s20,
                                                        ),
                                                    child: CircularProgressIndicator(
                                                      strokeWidth:
                                                          ResponsiveUtils.isMobile(
                                                            context,
                                                          )
                                                          ? 2
                                                          : 3,
                                                      valueColor:
                                                          AlwaysStoppedAnimation<
                                                            Color
                                                          >(AppTheme.textWhite),
                                                    ),
                                                  )
                                                : Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      Icon(
                                                        Icons.arrow_forward,
                                                        color:
                                                            AppTheme.textWhite,
                                                        size:
                                                            ResponsiveUtils.getResponsiveIconSize(
                                                              context,
                                                              AppSpacing.s20,
                                                            ),
                                                      ),
                                                      SizedBox(
                                                        width:
                                                            ResponsiveUtils.getResponsiveSpacing(
                                                              context,
                                                              AppSpacing.s8,
                                                            ),
                                                      ),
                                                      Text(
                                                        'Start',
                                                        style:
                                                            AppTextStyles.button(
                                                              color: AppTheme
                                                                  .textWhite,
                                                            ).copyWith(
                                                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                                                context,
                                                                AppTextStyles.button()
                                                                        .fontSize ??
                                                                    16,
                                                              ),
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  // Bottom spacing and page indicator
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    ),
                  ),

                  // Page indicator dots at bottom
                  _buildPageIndicator(context),

                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPageIndicator(BuildContext context) {
    final dotSize = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s4,
    );
    final dotSpacing = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s8,
    );
    final dotWidth = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s24,
    );
    final activeDotWidth = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: activeDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorHighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: dotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorUnhighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: dotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorUnhighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: dotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorUnhighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
      ],
    );
  }
}

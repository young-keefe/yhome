import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';

class ForgotPasswordDialog extends StatelessWidget {
  const ForgotPasswordDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(
            ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          topRight: Radius.circular(
            ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            margin: EdgeInsets.only(
              top: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
            ),
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s48,
            ),
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s4,
            ),
            decoration: BoxDecoration(
              color: AppTheme.createProfileHintColor,
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s2,
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s24,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Title
                Text(
                  'Forgot your password?',
                  style: AppTextStyles.h3(
                    color: AppTheme.createProfileTitleColor,
                  ).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      AppTextStyles.h3().fontSize ?? 20,
                    ),
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                // Content
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: AppTextStyles.body(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        AppTextStyles.body().fontSize ?? 16,
                      ),
                    ),
                    children: [
                      const TextSpan(text: 'Please contact\n'),
                      TextSpan(
                        text: '000-000-0000',
                        style: TextStyle(
                          color: AppTheme.createProfileIconColor,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      const TextSpan(text: '\nor\n'),
                      TextSpan(
                        text: 'email@email.com',
                        style: TextStyle(
                          color: AppTheme.createProfileIconColor,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      const TextSpan(text: '\nfor assistance'),
                    ],
                  ),
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s24,
                  ),
                ),
                // Close button
                Container(
                  width: double.infinity,
                  height: ResponsiveUtils.getResponsiveButtonHeight(context),
                  decoration: BoxDecoration(
                    color: AppTheme.splashButtonBackgroundColor,
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s12,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.shadowColor,
                        blurRadius: ResponsiveUtils.getResponsiveSpacing(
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
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s12,
                      ),
                    ),
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(
                        ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s12,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          'Close',
                          style: AppTextStyles.button(
                            color: AppTheme.textWhite,
                          ).copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              AppTextStyles.button().fontSize ?? 16,
                            ),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s64,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

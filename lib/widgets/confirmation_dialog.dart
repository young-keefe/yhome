import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';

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
    final destructiveColor = const Color(0xFFFF393C);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Text(
              message,
              style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
            ),
          ),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onSecondaryAction,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                    width: 1,
                  ),
                  padding: EdgeInsets.symmetric(
                    vertical: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s12,
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s12,
                      ),
                    ),
                  ),
                ),
                child: Text(
                  secondaryButtonText,
                  style: AppTextStyles.body(color: AppTheme.createProfileTitleColor)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
            ),
            Expanded(
              child: ElevatedButton(
                onPressed: onPrimaryAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDestructive
                      ? destructiveColor.withValues(alpha: 0.12)
                      : AppTheme.splashButtonBackgroundColor,
                  padding: EdgeInsets.symmetric(
                    vertical: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s12,
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s12,
                      ),
                    ),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  primaryButtonText,
                  style: AppTextStyles.body(
                    color: isDestructive ? destructiveColor : AppTheme.textWhite,
                  ).copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ],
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Text(
              message,
              style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
            ),
          ),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: onButtonPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.splashButtonBackgroundColor,
              padding: EdgeInsets.symmetric(
                vertical: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s12,
                  ),
                ),
              ),
              elevation: 0,
            ),
            child: Text(
              buttonText,
              style: AppTextStyles.body(color: AppTheme.textWhite)
                  .copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
}

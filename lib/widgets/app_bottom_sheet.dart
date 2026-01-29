import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';

Future<T?> showAppBottomSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
  double heightFraction = 0.4,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final screenHeight = MediaQuery.of(sheetContext).size.height;
      final viewInsets = MediaQuery.of(sheetContext).viewInsets.bottom;
      // When keyboard opens, shrink sheet so it sits above keyboard but keep
      // enough height so the sheet stays visible (min 280px).
      const minHeightWhenKeyboard = 280.0;
      final height = (screenHeight * heightFraction - viewInsets)
          .clamp(minHeightWhenKeyboard, screenHeight);
      if (kDebugMode) {
        debugPrint(
          '[BottomSheet] build: screenHeight=$screenHeight '
          'viewInsets.bottom=$viewInsets heightFraction=$heightFraction '
          'computedHeight=$height minHeight=$minHeightWhenKeyboard',
        );
      }
      final radius = BorderRadius.vertical(
        top: Radius.circular(
          ResponsiveUtils.getResponsiveSpacing(sheetContext, AppSpacing.s16),
        ),
      );

      // When keyboard is open, push the sheet up so it sits above the keyboard
      // instead of behind it (we already shrunk height; position must move up).
      return Padding(
        padding: EdgeInsets.only(bottom: viewInsets),
        child: SafeArea(
          top: false,
          child: Container(
            height: height,
            width: double.infinity,
          padding: EdgeInsets.all(
            ResponsiveUtils.getResponsiveSpacing(sheetContext, AppSpacing.s20),
          ),
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            borderRadius: radius,
            border: Border.all(
              color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Column(
            children: [
              Center(
                child: Container(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    sheetContext,
                    AppSpacing.s48,
                  ),
                  height: ResponsiveUtils.getResponsiveSpacing(
                    sheetContext,
                    AppSpacing.s4,
                  ),
                  decoration: BoxDecoration(
                    color:
                        AppTheme.createProfileHintColor.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(
                        sheetContext,
                        AppSpacing.s12,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  sheetContext,
                  AppSpacing.s16,
                ),
              ),
              Expanded(child: builder(sheetContext)),
            ],
          ),
        ),
        ),
      );
    },
  );
}


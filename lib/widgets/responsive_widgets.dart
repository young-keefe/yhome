import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';

class ResponsiveButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry? padding;
  final TextStyle? textStyle;

  const ResponsiveButton({
    super.key,
    required this.text,
    this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
    this.width,
    this.height,
    this.padding,
    this.textStyle,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width ?? (ResponsiveUtils.isMobile(context) ? 120 : 150),
      height: height ?? ResponsiveUtils.getResponsiveButtonHeight(context),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor ?? AppTheme.splashButtonBackgroundColor,
          foregroundColor: foregroundColor ?? AppTheme.textWhite,
          disabledBackgroundColor:
              (backgroundColor ?? AppTheme.splashButtonBackgroundColor)
                  .withValues(alpha: 0.5),
          disabledForegroundColor:
              (foregroundColor ?? AppTheme.textWhite).withValues(alpha: 0.8),
          padding: padding ?? ResponsiveUtils.getResponsivePadding(context),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, 12),
            ),
          ),
        ),
        child: Text(
          text,
          style: textStyle ??
              TextStyle(
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 14),
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
    );
  }
}

class ResponsiveText extends StatelessWidget {
  final String text;
  final double fontSize;
  final FontWeight? fontWeight;
  final Color? color;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  const ResponsiveText({
    super.key,
    required this.text,
    required this.fontSize,
    this.fontWeight,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: ResponsiveUtils.getResponsiveFontSize(context, fontSize),
        fontWeight: fontWeight,
        color: color,
      ),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

class ResponsiveIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color? color;

  const ResponsiveIcon({
    super.key,
    required this.icon,
    required this.size,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Icon(
      icon,
      size: ResponsiveUtils.getResponsiveIconSize(context, size),
      color: color,
    );
  }
}

class ResponsiveSpacing extends StatelessWidget {
  final double spacing;
  final bool isVertical;

  const ResponsiveSpacing({
    super.key,
    required this.spacing,
    this.isVertical = true,
  });

  @override
  Widget build(BuildContext context) {
    final responsiveSpacing = ResponsiveUtils.getResponsiveSpacing(context, spacing);
    return SizedBox(
      height: isVertical ? responsiveSpacing : null,
      width: isVertical ? null : responsiveSpacing,
    );
  }
}

class ResponsiveContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Decoration? decoration;
  final double? width;
  final double? height;

  const ResponsiveContainer({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.color,
    this.decoration,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width ?? ResponsiveUtils.getResponsiveContainerWidth(context),
      height: height,
      padding: padding ?? ResponsiveUtils.getResponsivePadding(context),
      margin: margin,
      color: color,
      decoration: decoration,
      child: child,
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';

class BrightnessSliderWidget extends StatefulWidget {
  final double value;
  final Function(double) onChanged;

  const BrightnessSliderWidget({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  State<BrightnessSliderWidget> createState() => _BrightnessSliderWidgetState();
}

class _BrightnessSliderWidgetState extends State<BrightnessSliderWidget> {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s20,
        ),
      ),
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
      ),
      decoration: BoxDecoration(
        color: AppTheme.listBackgroundColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Title and value
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Brightness',
                style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 18),
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${(widget.value * 100).toInt()}%',
                style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 18),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s20,
            ),
          ),

          // Custom slider with dots
          _buildCustomSlider(),

          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),

          // Numerical scale
          _buildNumericalScale(),
        ],
      ),
    );
  }

  Widget _buildCustomSlider() {
    return Container(
      height: ResponsiveUtils.getResponsiveSpacing(context, 40),
      child: Stack(
        children: [
          // Track background
          Container(
            height: 8,
            decoration: BoxDecoration(
              color: AppTheme.textSecondary.withOpacity(0.3),
              borderRadius: BorderRadius.circular(4),
            ),
          ),

          // Active track
          Container(
            height: 8,
            width: MediaQuery.of(context).size.width * widget.value,
            decoration: BoxDecoration(
              color: AppTheme.primaryGray,
              borderRadius: BorderRadius.circular(4),
            ),
          ),

          // Dots on track
          Positioned.fill(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(11, (index) {
                final dotValue = index / 10.0;
                final isActive = dotValue <= widget.value;

                return Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: isActive
                        ? AppTheme.primaryGray
                        : AppTheme.textSecondary.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                );
              }),
            ),
          ),

          // Slider thumb
          Positioned(
            left:
                (MediaQuery.of(context).size.width -
                    ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    )) *
                widget.value,
            top: 16,
            child: GestureDetector(
              onPanUpdate: (details) {
                final RenderBox box = context.findRenderObject() as RenderBox;
                final localPosition = box.globalToLocal(details.globalPosition);
                final sliderWidth =
                    box.size.width -
                    ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    );
                final newValue = (localPosition.dx / sliderWidth).clamp(
                  0.0,
                  1.0,
                );
                widget.onChanged(newValue);
              },
              child: Container(
                width: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s32,
                ),
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s32,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.primaryGray,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.shadowColor,
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNumericalScale() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(11, (index) {
        final value = index * 10;
        final isActive = value <= (widget.value * 100);

        return Text(
          '$value',
          style:
              AppTextStyles.bodySmall(
                color: isActive ? AppTheme.primaryGray : AppTheme.textSecondary,
              ).copyWith(
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 12),
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              ),
        );
      }),
    );
  }
}

class CustomSliderWidget extends StatefulWidget {
  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final bool showMarkers;
  final Function(double) onChanged;
  final String? unit;

  const CustomSliderWidget({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    this.divisions = 10,
    this.showMarkers = true,
    required this.onChanged,
    this.unit,
  });

  @override
  State<CustomSliderWidget> createState() => _CustomSliderWidgetState();
}

class _CustomSliderWidgetState extends State<CustomSliderWidget> {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppTheme.listBackgroundColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title and value
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.title,
                style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${widget.value.toInt()}${widget.unit ?? ''}',
                style: AppTextStyles.body(color: AppTheme.primaryGray).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 18),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          // Slider
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppTheme.primaryGray,
              inactiveTrackColor: AppTheme.primaryGray.withOpacity(0.3),
              thumbColor: AppTheme.primaryGray,
              overlayColor: AppTheme.primaryGray.withOpacity(0.2),
              valueIndicatorColor: AppTheme.primaryGray,
              valueIndicatorTextStyle: TextStyle(
                color: Colors.white,
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 12),
              ),
            ),
            child: Slider(
              value: widget.value,
              min: widget.min,
              max: widget.max,
              divisions: widget.divisions,
              label: '${widget.value.toInt()}${widget.unit ?? ''}',
              onChanged: widget.onChanged,
            ),
          ),
          // Markers (if enabled)
          if (widget.showMarkers) _buildMarkers(),
        ],
      ),
    );
  }

  Widget _buildMarkers() {
    final markerCount = widget.divisions + 1;
    final step = (widget.max - widget.min) / widget.divisions;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(markerCount, (index) {
        final value = widget.min + (step * index);
        final isActive = (value - widget.value).abs() < step / 2;

        return Column(
          children: [
            Container(
              width: 2,
              height: isActive ? 8 : 4,
              color: isActive
                  ? AppTheme.primaryGray
                  : AppTheme.textSecondary.withOpacity(0.5),
            ),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, 4)),
            Text(
              '${value.toInt()}',
              style: TextStyle(
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 10),
                color: isActive ? AppTheme.primaryGray : AppTheme.textSecondary,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        );
      }),
    );
  }
}

class RangeSliderWidget extends StatefulWidget {
  final String title;
  final RangeValues values;
  final double min;
  final double max;
  final int divisions;
  final bool showMarkers;
  final Function(RangeValues) onChanged;
  final String? unit;

  const RangeSliderWidget({
    super.key,
    required this.title,
    required this.values,
    required this.min,
    required this.max,
    this.divisions = 10,
    this.showMarkers = true,
    required this.onChanged,
    this.unit,
  });

  @override
  State<RangeSliderWidget> createState() => _RangeSliderWidgetState();
}

class _RangeSliderWidgetState extends State<RangeSliderWidget> {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppTheme.listBackgroundColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title and values
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.title,
                style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${widget.values.start.toInt()} - ${widget.values.end.toInt()}${widget.unit ?? ''}',
                style: AppTextStyles.body(color: AppTheme.primaryGray).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 18),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          // Range Slider
          RangeSlider(
            values: widget.values,
            min: widget.min,
            max: widget.max,
            divisions: widget.divisions,
            activeColor: AppTheme.primaryGray,
            inactiveColor: AppTheme.primaryGray.withOpacity(0.3),
            onChanged: widget.onChanged,
          ),
          // Markers (if enabled)
          if (widget.showMarkers) _buildMarkers(),
        ],
      ),
    );
  }

  Widget _buildMarkers() {
    final markerCount = widget.divisions + 1;
    final step = (widget.max - widget.min) / widget.divisions;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(markerCount, (index) {
        final value = widget.min + (step * index);
        final isInRange =
            value >= widget.values.start && value <= widget.values.end;

        return Column(
          children: [
            Container(
              width: 2,
              height: isInRange ? 8 : 4,
              color: isInRange
                  ? AppTheme.primaryGray
                  : AppTheme.textSecondary.withOpacity(0.5),
            ),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, 4)),
            Text(
              '${value.toInt()}',
              style: TextStyle(
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 10),
                color: isInRange
                    ? AppTheme.primaryGray
                    : AppTheme.textSecondary,
                fontWeight: isInRange ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        );
      }),
    );
  }
}

class CircularSliderWidget extends StatefulWidget {
  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final Function(double) onChanged;
  final String? unit;

  const CircularSliderWidget({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    this.divisions = 10,
    required this.onChanged,
    this.unit,
  });

  @override
  State<CircularSliderWidget> createState() => _CircularSliderWidgetState();
}

class _CircularSliderWidgetState extends State<CircularSliderWidget> {
  @override
  Widget build(BuildContext context) {
    final size = ResponsiveUtils.getResponsiveContainerWidth(context) * 0.4;

    return Container(
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppTheme.listBackgroundColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            widget.title,
            style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: CircularSliderPainter(
                value: widget.value,
                min: widget.min,
                max: widget.max,
                divisions: widget.divisions,
                activeColor: AppTheme.primaryGray,
                inactiveColor: AppTheme.primaryGray.withOpacity(0.3),
              ),
              child: GestureDetector(
                onPanUpdate: (details) {
                  final center = Offset(size / 2, size / 2);
                  final radius = size / 2 - 20;
                  final angle = math.atan2(
                    details.localPosition.dy - center.dy,
                    details.localPosition.dx - center.dx,
                  );
                  final normalizedAngle = (angle + math.pi) / (2 * math.pi);
                  final newValue =
                      widget.min +
                      (normalizedAngle * (widget.max - widget.min));
                  widget.onChanged(newValue.clamp(widget.min, widget.max));
                },
                child: Center(
                  child: Text(
                    '${widget.value.toInt()}${widget.unit ?? ''}',
                    style: AppTextStyles.body(color: AppTheme.primaryGray)
                        .copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            24,
                          ),
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CircularSliderPainter extends CustomPainter {
  final double value;
  final double min;
  final double max;
  final int divisions;
  final Color activeColor;
  final Color inactiveColor;

  CircularSliderPainter({
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.activeColor,
    required this.inactiveColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 20;

    // Draw inactive track
    final inactivePaint = Paint()
      ..color = inactiveColor
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, inactivePaint);

    // Draw active track
    final activePaint = Paint()
      ..color = activeColor
      ..strokeWidth = 8
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final normalizedValue = (value - min) / (max - min);
    final sweepAngle = 2 * math.pi * normalizedValue;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweepAngle,
      false,
      activePaint,
    );

    // Draw thumb
    final thumbAngle = -math.pi / 2 + sweepAngle;
    final thumbX = center.dx + radius * math.cos(thumbAngle);
    final thumbY = center.dy + radius * math.sin(thumbAngle);

    final thumbPaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.fill;

    canvas.drawCircle(Offset(thumbX, thumbY), 12, thumbPaint);

    // Draw white border for thumb
    final thumbBorderPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(Offset(thumbX, thumbY), 12, thumbBorderPaint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}

class StepSliderWidget extends StatefulWidget {
  final String title;
  final double value;
  final double min;
  final double max;
  final int steps;
  final List<String> stepLabels;
  final Function(double) onChanged;

  const StepSliderWidget({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.steps,
    required this.stepLabels,
    required this.onChanged,
  });

  @override
  State<StepSliderWidget> createState() => _StepSliderWidgetState();
}

class _StepSliderWidgetState extends State<StepSliderWidget> {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppTheme.listBackgroundColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title,
            style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          // Step buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(widget.steps, (index) {
              final stepValue =
                  widget.min +
                  (index * (widget.max - widget.min) / (widget.steps - 1));
              final isSelected = (stepValue - widget.value).abs() < 0.1;

              return GestureDetector(
                onTap: () => widget.onChanged(stepValue),
                child: Container(
                  width: ResponsiveUtils.getResponsiveSpacing(context, 50),
                  height: ResponsiveUtils.getResponsiveSpacing(context, 50),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.primaryGray
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(context, 25),
                    ),
                    border: Border.all(color: AppTheme.primaryGray, width: 2),
                  ),
                  child: Center(
                    child: Text(
                      widget.stepLabels[index],
                      style: TextStyle(
                        fontSize: ResponsiveUtils.getResponsiveFontSize(
                          context,
                          12,
                        ),
                        fontWeight: FontWeight.bold,
                        color: isSelected ? Colors.white : AppTheme.primaryGray,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Full slider widget with icon, device name, and percentage
/// The dark color (filled portion) moves along with finger interaction
class FullSliderWidget extends StatefulWidget {
  final String text;
  final double percent; // 0.0 to 100.0
  final Function(double) onChanged;
  final String icon; // Icon asset path
  final Color iconBorderColor; // Icon border color
  final double iconBorderWidth; // Icon border width
  final Color iconBackgroundColor; // Icon background color
  final Color backgroundColor; // Background color
  final Color textColor; // Text color on light background
  final Color textInvColor; // Text color on dark background (inverse)
  final Color filledColor; // Filled slider portion color
  final Color iconColor; // Icon color

  const FullSliderWidget({
    super.key,
    required this.text,
    required this.percent,
    required this.onChanged,
    required this.icon,
    this.iconBorderColor = AppTheme.createProfileHintColor,
    this.iconBorderWidth = 1.0,
    this.iconBackgroundColor = AppTheme.createProfileInputBgColor,
    this.backgroundColor = AppTheme.serverCardBackgroundColor,
    this.textColor = AppTheme.createProfileTitleColor,
    this.textInvColor = AppTheme.textWhite,
    this.filledColor = AppTheme.splashButtonBackgroundColor,
    this.iconColor = AppTheme.textWhite,
  });

  @override
  State<FullSliderWidget> createState() => _FullSliderWidgetState();
}

class _FullSliderWidgetState extends State<FullSliderWidget> {
  final GlobalKey _containerKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    // Clamp percent between 0 and 100
    final clampedPercent = widget.percent.clamp(0.0, 100.0);
    final percentValue = clampedPercent / 100.0; // Convert to 0.0-1.0

    // Get responsive dimensions
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s4,
    );
    final availableWidth = screenWidth - (horizontalPadding * 2);

    // Responsive heights and sizes
    final cardHeight = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s80,
    );
    final iconSize = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s36,
    );
    final iconContainerSize = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s56,
    );
    final borderRadius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s16,
    );
    final iconPadding = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );
    final textSpacing = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s4,
    );

    // Login-theme defaults; callers can override via widget params.
    final filledColor = widget.filledColor;
    final lightColor = widget.backgroundColor;
    final textColorOnDark = widget.textInvColor;
    final textColorOnLight = widget.textColor;
    final iconCircleBg = widget.iconBackgroundColor;
    final iconCircleBorder = widget.iconBorderColor;
    final borderWidth = widget.iconBorderWidth;
    final iconColorValue = widget.iconColor;

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Use the actual constraint width for accurate calculation
          final actualWidth = constraints.maxWidth;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (details) {
              final RenderBox? containerBox =
                  _containerKey.currentContext?.findRenderObject()
                      as RenderBox?;
              if (containerBox == null) return;

              // Get the local position relative to the Container
              final localPosition = containerBox.globalToLocal(
                details.globalPosition,
              );
              final containerWidth = containerBox.size.width;

              // Calculate percentage based on actual container width
              final touchX = localPosition.dx.clamp(0.0, containerWidth);
              final newPercent = ((touchX / containerWidth) * 100.0).clamp(
                0.0,
                100.0,
              );
              widget.onChanged(newPercent);
            },
            onTapDown: (details) {
              final RenderBox? containerBox =
                  _containerKey.currentContext?.findRenderObject()
                      as RenderBox?;
              if (containerBox == null) return;

              // Get the local position relative to the Container
              final localPosition = containerBox.globalToLocal(
                details.localPosition,
              );
              final containerWidth = containerBox.size.width;

              // Calculate percentage based on actual container width
              final touchX = localPosition.dx.clamp(0.0, containerWidth);
              final newPercent = ((touchX / containerWidth) * 100.0).clamp(
                0.0,
                100.0,
              );
              widget.onChanged(newPercent);
            },
            child: Container(
              key: _containerKey,
              height: cardHeight,
              width: double.infinity,
              decoration: BoxDecoration(
                color: lightColor, // Base color (unfilled portion)
                borderRadius: BorderRadius.circular(borderRadius),
                border: Border.all(
                  color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                  width: 1,
                ),
              ),
              child: Stack(
                children: [
                  // Dark filled portion that moves with percent
                  // 0% starts from the beginning of the widget
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: ClipRRect(
                      borderRadius: percentValue >= 1.0
                          ? BorderRadius.circular(borderRadius)
                          : BorderRadius.only(
                              topLeft: Radius.circular(borderRadius),
                              bottomLeft: Radius.circular(borderRadius),
                            ),
                      child: Container(
                        width: actualWidth * percentValue,
                        decoration: BoxDecoration(color: filledColor),
                      ),
                    ),
                  ),
                  // Content layer (icon on left, text centered in middle)
                  Stack(
                    children: [
                      // Icon container on the left with tap to toggle
                      Positioned(
                        left: iconPadding,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: GestureDetector(
                            onTap: () {
                              // Toggle: if 0, set to 100; if non-zero, set to 0
                              final newValue = clampedPercent == 0.0 ? 100.0 : 0.0;
                              widget.onChanged(newValue);
                            },
                            child: Container(
                              width: iconContainerSize,
                              height: iconContainerSize,
                              decoration: BoxDecoration(
                                color: iconCircleBg,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: iconCircleBorder.withValues(alpha: 0.3),
                                  width: borderWidth,
                                ),
                              ),
                              child: Center(
                                child: SizedBox(
                                  width: iconSize,
                                  height: iconSize,
                                  child: SvgPicture.asset(
                                    widget.icon,
                                    width: iconSize,
                                    height: iconSize,
                                    colorFilter: ColorFilter.mode(
                                      iconColorValue,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Text and percentage centered in the middle of entire widget
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        bottom: 0,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            // Device name with split colors
                            _buildSplitText(
                              context: context,
                              text: widget.text,
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                16,
                              ),
                              fontWeight: FontWeight.w600,
                              percentValue: percentValue,
                              iconContainerWidth:
                                  0, // Not needed for centered layout
                              availableWidth: actualWidth,
                              textColorOnDark: textColorOnDark,
                              textColorOnLight: textColorOnLight,
                            ),
                            SizedBox(height: textSpacing),
                            // Percentage with split colors
                            _buildSplitText(
                              context: context,
                              text: '${clampedPercent.toInt()}%',
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                14,
                              ),
                              fontWeight: FontWeight.w400,
                              percentValue: percentValue,
                              iconContainerWidth:
                                  0, // Not needed for centered layout
                              availableWidth: actualWidth,
                              textColorOnDark: textColorOnDark,
                              textColorOnLight: textColorOnLight,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Build text with split colors based on slider position
  Widget _buildSplitText({
    required BuildContext context,
    required String text,
    required double fontSize,
    required FontWeight fontWeight,
    required double percentValue,
    required double iconContainerWidth,
    required double availableWidth,
    required Color textColorOnDark,
    required Color textColorOnLight,
  }) {
    // Calculate the total filled width (dark area) - starts from 0
    final totalFilledWidth = availableWidth * percentValue;
    final filledWidth = totalFilledWidth.clamp(0.0, availableWidth);

    // Calculate the gradient stop position relative to the full widget width
    // The gradient should transition at the exact point where the slider fill ends
    final gradientStop = filledWidth / availableWidth;

    return SizedBox(
      height: fontSize * 1.2, // Approximate text height
      width: availableWidth, // Full width so gradient aligns with slider
      child: ShaderMask(
        shaderCallback: (Rect bounds) {
          // Create gradient that transitions at the slider fill position
          // Left side (under slider) uses textInvColor, right side uses textColor
          return LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            stops: [
              gradientStop.clamp(0.0, 1.0),
              gradientStop.clamp(0.0, 1.0),
            ],
            colors: [
              textColorOnDark, // textInvColor for slider portion (left)
              textColorOnLight, // textColor for unfilled portion (right)
            ],
          ).createShader(bounds);
        },
        blendMode: BlendMode.srcIn,
        child: Align(
          alignment: Alignment.center,
          child: Text(
            text,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: fontWeight,
              color: Colors.white, // This will be masked by the shader
              fontFamily: 'Montserrat',
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

/// Switch widget with ON/OFF states, icon, title, and status text
/// Supports light and dark themes with responsive UI
class SwitchWidget extends StatefulWidget {
  final Widget icon;
  final String title;
  final String text; // Status text (e.g., "ON" or "OFF")
  final bool isOn;
  final Function(bool) onChanged;
  final bool removeOuterPadding; // Remove outer padding for use in Row/Grid
  final Color backgroundColor; // Background color
  final Color borderColor; // Border color
  final double borderWidth; // Border thickness
  final Color titleColor; // Title text color
  final Color textColor; // Status text color

  const SwitchWidget({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.isOn,
    required this.onChanged,
    required this.backgroundColor,
    required this.borderColor,
    required this.borderWidth,
    required this.titleColor,
    required this.textColor,
    this.removeOuterPadding = false,
  });

  @override
  State<SwitchWidget> createState() => _SwitchWidgetState();
}

class _SwitchWidgetState extends State<SwitchWidget> {
  @override
  Widget build(BuildContext context) {
    // Get responsive dimensions
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = widget.removeOuterPadding
        ? 0.0
        : ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20);
    final availableWidth = widget.removeOuterPadding
        ? double.infinity
        : screenWidth - (horizontalPadding * 2);

    // Responsive sizes
    final cardHeight = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s96,
    );
    final iconSize = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s32,
    );
    final borderRadius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s16,
    );
    final verticalPadding = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s16,
    );
    final iconSpacing = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );
    final textSpacing = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s8,
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: GestureDetector(
        onTap: () {
          widget.onChanged(!widget.isOn);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          width: widget.removeOuterPadding ? null : availableWidth,
          constraints: BoxConstraints(minHeight: cardHeight),
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: widget.borderColor,
              width: widget.borderWidth,
            ),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
              vertical: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Icon
                SizedBox(width: iconSize, height: iconSize, child: widget.icon),
                SizedBox(height: iconSpacing),
                // Title
                Text(
                  widget.title,
                  style: AppTextStyles.body(color: widget.titleColor).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      16,
                    ),
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: textSpacing),
                // Status text
                Text(
                  widget.text,
                  style: AppTextStyles.body(color: widget.textColor).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      14,
                    ),
                    fontWeight: FontWeight.w400,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ToggleWidget extends StatefulWidget {
  final Widget icon;
  final String title;
  final String text; // Status text (e.g., "ON" or "OFF")
  final bool isOn;
  final VoidCallback onToggle;
  final bool removeOuterPadding; // Remove outer padding for use in Row/Grid
  final Color backgroundColor; // Background color
  final Color borderColor; // Border color
  final double borderWidth; // Border thickness
  final Color titleColor; // Title text color
  final Color textColor; // Status text color

  const ToggleWidget({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    required this.isOn,
    required this.onToggle,
    required this.backgroundColor,
    required this.borderColor,
    required this.borderWidth,
    required this.titleColor,
    required this.textColor,
    this.removeOuterPadding = false,
  });

  @override
  State<ToggleWidget> createState() => _ToggleWidgetState();
}

class _ToggleWidgetState extends State<ToggleWidget> {
  @override
  Widget build(BuildContext context) {
    // Get responsive dimensions
    final screenWidth = MediaQuery.of(context).size.width;
    final horizontalPadding = widget.removeOuterPadding
        ? 0.0
        : ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20);
    final availableWidth = widget.removeOuterPadding
        ? double.infinity
        : screenWidth - (horizontalPadding * 2);

    // Responsive sizes
    final cardHeight = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s96,
    );
    final iconSize = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s32,
    );
    final borderRadius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s16,
    );
    final iconSpacing = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );
    final textSpacing = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s8,
    );

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: GestureDetector(
        onTap: widget.onToggle,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          width: widget.removeOuterPadding ? null : availableWidth,
          constraints: BoxConstraints(minHeight: cardHeight),
          decoration: BoxDecoration(
            color: widget.backgroundColor,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: widget.borderColor,
              width: widget.borderWidth,
            ),
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
              vertical: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Icon
                SizedBox(width: iconSize, height: iconSize, child: widget.icon),
                SizedBox(height: iconSpacing),
                // Title
                Text(
                  widget.title,
                  style: AppTextStyles.body(color: widget.titleColor).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      16,
                    ),
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: textSpacing),
                // Status text
                Text(
                  widget.text,
                  style: AppTextStyles.body(color: widget.textColor).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      14,
                    ),
                    fontWeight: FontWeight.w400,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

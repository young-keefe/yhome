import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../utils/responsive_utils.dart';
import '../theme/app_theme.dart';

/// A circular color wheel widget for selecting colors
class ColorWheel extends StatefulWidget {
  final Color selectedColor;
  final ValueChanged<Color> onColorChanged;
  final double size;

  const ColorWheel({
    super.key,
    required this.selectedColor,
    required this.onColorChanged,
    this.size = 200.0,
  });

  @override
  State<ColorWheel> createState() => _ColorWheelState();
}

class _ColorWheelState extends State<ColorWheel> {
  late Color _selectedColor;
  Offset? _pickerPosition;

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.selectedColor;
    _updatePickerPosition();
  }

  @override
  void didUpdateWidget(ColorWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedColor != widget.selectedColor) {
      _selectedColor = widget.selectedColor;
      _updatePickerPosition();
    }
  }

  void _updatePickerPosition() {
    final hsv = HSVColor.fromColor(_selectedColor);
    final center = widget.size / 2;
    final radius = widget.size / 2 - 20;
    final angle = hsv.hue * math.pi / 180;
    final distance = hsv.saturation * radius;
    
    _pickerPosition = Offset(
      center + distance * math.cos(angle),
      center + distance * math.sin(angle),
    );
  }

  Color _getColorAtPosition(Offset position, double size) {
    final center = size / 2;
    final radius = size / 2 - 20;
    
    final dx = position.dx - center;
    final dy = position.dy - center;
    final distance = math.sqrt(dx * dx + dy * dy);
    
    if (distance > radius) {
      return _selectedColor;
    }
    
    final angle = math.atan2(dy, dx) * 180 / math.pi;
    final hue = (angle + 360) % 360;
    final saturation = (distance / radius).clamp(0.0, 1.0);
    final value = 1.0;
    
    return HSVColor.fromAHSV(1.0, hue, saturation, value).toColor();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final RenderBox box = context.findRenderObject() as RenderBox;
    final localPosition = box.globalToLocal(details.globalPosition);
    final size = widget.size;
    
    final center = size / 2;
    final radius = size / 2 - 20;
    final dx = localPosition.dx - center;
    final dy = localPosition.dy - center;
    final distance = math.sqrt(dx * dx + dy * dy);
    
    if (distance <= radius) {
      final newColor = _getColorAtPosition(localPosition, size);
      setState(() {
        _selectedColor = newColor;
        _pickerPosition = localPosition;
      });
      widget.onColorChanged(newColor);
    }
  }

  void _onPanStart(DragStartDetails details) {
    _onPanUpdate(DragUpdateDetails(
      globalPosition: details.globalPosition,
      localPosition: details.localPosition,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final size = ResponsiveUtils.getResponsiveSpacing(context, widget.size);
    
    return GestureDetector(
      onPanStart: _onPanStart,
      onPanUpdate: _onPanUpdate,
      onTapDown: (details) {
        final RenderBox box = context.findRenderObject() as RenderBox;
        final localPosition = box.globalToLocal(details.globalPosition);
        final newColor = _getColorAtPosition(localPosition, size);
        setState(() {
          _selectedColor = newColor;
          _pickerPosition = localPosition;
        });
        widget.onColorChanged(newColor);
      },
      child: CustomPaint(
        size: Size(size, size),
        painter: _ColorWheelPainter(
          selectedColor: _selectedColor,
          pickerPosition: _pickerPosition,
        ),
      ),
    );
  }
}

class _ColorWheelPainter extends CustomPainter {
  final Color selectedColor;
  final Offset? pickerPosition;

  _ColorWheelPainter({
    required this.selectedColor,
    this.pickerPosition,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 20;
    
    // Draw color wheel sectors
    for (double angle = 0; angle < 360; angle += 2) {
      final hue = angle;
      
      // Draw radial gradient for this angle
      for (double distance = 0; distance < radius; distance += 3) {
        final saturation = (distance / radius).clamp(0.0, 1.0);
        final color = HSVColor.fromAHSV(1.0, hue, saturation, 1.0).toColor();
        
        final x = center.dx + distance * math.cos(angle * math.pi / 180);
        final y = center.dy + distance * math.sin(angle * math.pi / 180);
        
        // Only draw if within bounds
        if ((x - center.dx) * (x - center.dx) + (y - center.dy) * (y - center.dy) <= radius * radius) {
          final paint = Paint()
            ..color = color
            ..style = PaintingStyle.fill;
          
          canvas.drawCircle(Offset(x, y), 3, paint);
        }
      }
    }
    
    // Draw picker indicator
    if (pickerPosition != null) {
      final pickerPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      
      canvas.drawCircle(pickerPosition!, 12, pickerPaint);
      
      final innerPaint = Paint()
        ..color = selectedColor
        ..style = PaintingStyle.fill;
      
      canvas.drawCircle(pickerPosition!, 8, innerPaint);
    }
  }

  @override
  bool shouldRepaint(_ColorWheelPainter oldDelegate) {
    return oldDelegate.selectedColor != selectedColor ||
           oldDelegate.pickerPosition != pickerPosition;
  }
}


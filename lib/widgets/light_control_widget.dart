import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/dashboard_viewmodel.dart';
import 'color_wheel.dart';

/// Generic light control widget that works with any light device
/// Supports on/off, brightness, and color control through Home Assistant's standard light service API
/// Works with any protocol (WiZ, Zigbee, Z-Wave, etc.) as long as the device is exposed as a light entity
class LightControlWidget extends StatefulWidget {
  final String entityId;
  final String deviceName;
  final DashboardViewModel? viewModel;

  const LightControlWidget({
    super.key,
    required this.entityId,
    required this.deviceName,
    this.viewModel,
  });

  @override
  State<LightControlWidget> createState() => _LightControlWidgetState();
}

class _LightControlWidgetState extends State<LightControlWidget> {
  bool _isLoading = false;
  double _colorBrightness = 255.0; // Color brightness (0-255)
  double _whiteBrightness = 255.0; // White brightness (0-255)
  Color _selectedColor = Colors.white;
  bool _isOn = false;
  String _mode = 'color'; // 'color' or 'white'

  // Preset colors matching the image
  final List<Color> _presetColors = [
    const Color(0xFFFF8C42), // Orange
    const Color(0xFFFFB88C), // Light peach
    const Color(0xFFFFB3DE), // Light pink
    Colors.white,
    const Color(0xFF87CEEB), // Light blue
    const Color(0xFF9370DB), // Purple
    const Color(0xFFFF69B4), // Pink
    const Color(0xFFFF7F50), // Coral/orange
  ];

  @override
  void initState() {
    super.initState();
    _loadLightState();
  }

  void _loadLightState() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final viewModel =
          widget.viewModel ??
          Provider.of<DashboardViewModel>(context, listen: false);
      final state = viewModel.getLightState(widget.entityId);

      if (state != null) {
        setState(() {
          _isOn = state['state']?.toString().toLowerCase() == 'on';
          final attributes = state['attributes'] as Map<String, dynamic>?;
          if (attributes != null) {
            // Get color brightness (overall brightness when in color mode)
            final brightness = attributes['brightness'] as int?;
            if (brightness != null) {
              _colorBrightness = brightness.toDouble();
            }

            // Get white brightness (white_value for RGBW lights)
            final whiteValue = attributes['white_value'] as int?;
            if (whiteValue != null) {
              _whiteBrightness = whiteValue.toDouble();
            }

            // Get RGB color if available
            final rgbColor = attributes['rgb_color'] as List<dynamic>?;
            if (rgbColor != null && rgbColor.length >= 3) {
              _selectedColor = Color.fromRGBO(
                rgbColor[0] as int,
                rgbColor[1] as int,
                rgbColor[2] as int,
                1.0,
              );
            }
          }
        });
      }
    });
  }

  Future<void> _toggleLight() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final viewModel =
          widget.viewModel ??
          Provider.of<DashboardViewModel>(context, listen: false);
      final supportsWhiteValue = viewModel.lightSupportsWhiteValue(
        widget.entityId,
      );
      final success = await viewModel.callLightService(
        widget.entityId,
        _isOn ? 'turn_off' : 'turn_on',
        brightness: _isOn ? null : _colorBrightness.toInt(),
        rgbColor: _isOn
            ? null
            : [_selectedColor.red, _selectedColor.green, _selectedColor.blue],
        whiteValue: (_isOn || !supportsWhiteValue)
            ? null
            : _whiteBrightness.toInt(),
      );

      if (success) {
        setState(() {
          _isOn = !_isOn;
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to control light'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _setColorBrightness(double value) async {
    if (_isLoading) return;

    setState(() {
      _colorBrightness = value;
    });

    try {
      final viewModel =
          widget.viewModel ??
          Provider.of<DashboardViewModel>(context, listen: false);
      final supportsWhiteValue = viewModel.lightSupportsWhiteValue(
        widget.entityId,
      );
      await viewModel.callLightService(
        widget.entityId,
        'turn_on',
        brightness: value.toInt(),
        rgbColor: [
          _selectedColor.red,
          _selectedColor.green,
          _selectedColor.blue,
        ],
        whiteValue: supportsWhiteValue ? _whiteBrightness.toInt() : null,
      );
    } catch (e) {
      // Handle error silently for brightness changes
    }
  }

  Future<void> _setWhiteBrightness(double value) async {
    if (_isLoading) return;

    setState(() {
      _whiteBrightness = value;
    });

    try {
      final viewModel =
          widget.viewModel ??
          Provider.of<DashboardViewModel>(context, listen: false);
      final supportsWhiteValue = viewModel.lightSupportsWhiteValue(
        widget.entityId,
      );
      if (!supportsWhiteValue) return; // Don't send if not supported

      await viewModel.callLightService(
        widget.entityId,
        'turn_on',
        brightness: _colorBrightness.toInt(),
        rgbColor: [
          _selectedColor.red,
          _selectedColor.green,
          _selectedColor.blue,
        ],
        whiteValue: value.toInt(),
      );
    } catch (e) {
      // Handle error silently for brightness changes
    }
  }

  Future<void> _setColor(Color color) async {
    if (_isLoading) return;

    setState(() {
      _selectedColor = color;
      _mode = 'color';
    });

    try {
      final viewModel =
          widget.viewModel ??
          Provider.of<DashboardViewModel>(context, listen: false);
      final supportsWhiteValue = viewModel.lightSupportsWhiteValue(
        widget.entityId,
      );
      await viewModel.callLightService(
        widget.entityId,
        'turn_on',
        brightness: _colorBrightness.toInt(),
        rgbColor: [color.red, color.green, color.blue],
        whiteValue: supportsWhiteValue ? _whiteBrightness.toInt() : null,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to set color'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = AppTheme.isDarkMode;
    final viewModel =
        widget.viewModel ??
        Provider.of<DashboardViewModel>(context, listen: false);
    final state = viewModel.getLightState(widget.entityId);
    final supportsColor = viewModel.lightSupportsColor(widget.entityId);
    final supportsWhiteValue = viewModel.lightSupportsWhiteValue(
      widget.entityId,
    );

    // Update state from viewModel
    if (state != null) {
      final currentState = state['state']?.toString().toLowerCase();
      if (currentState == 'on' && !_isOn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _isOn = true;
            });
          }
        });
      } else if (currentState == 'off' && _isOn) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _isOn = false;
            });
          }
        });
      }
    }

    return Container(
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: isDarkMode
            ? AppTheme.darkFormCardBackground
            : AppTheme.lightFormCardBackground,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        border: Border.all(
          color: AppTheme.selectDeviceTypeBorderColor,
          width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s1),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Device name and power button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    widget.deviceName,
                    style: AppTextStyles.body(
                      color: AppTheme.textColor,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                // Power toggle button
                GestureDetector(
                  onTap: _toggleLight,
                  child: Container(
                    width: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s48,
                    ),
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    ),
                    decoration: BoxDecoration(
                      color: _isOn
                          ? AppTheme.popupButtonColor
                          : AppTheme.textColor.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(
                        ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),
                    ),
                    child: Stack(
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeInOut,
                          left: _isOn
                              ? ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s20,
                                )
                              : ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s4,
                                ),
                          top: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s4,
                          ),
                          child: Container(
                            width: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s24,
                            ),
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s24,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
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

            // Color wheel (if color is supported)
            if (supportsColor) ...[
              Center(
                child: ColorWheel(
                  selectedColor: _selectedColor,
                  onColorChanged: _setColor,
                  size: 250.0,
                ),
              ),
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
            ],

            // Color brightness slider
            Row(
              children: [
                Icon(
                  Icons.settings,
                  size: ResponsiveUtils.getResponsiveIconSize(
                    context,
                    AppSpacing.s20,
                  ),
                  color: AppTheme.textColor.withOpacity(0.7),
                ),
                SizedBox(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s8,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Colour brightness *',
                        style: AppTextStyles.bodySmall(
                          color: AppTheme.textColor,
                        ),
                      ),
                      Slider(
                        value: _colorBrightness,
                        min: 0,
                        max: 255,
                        activeColor: AppTheme.popupButtonColor,
                        inactiveColor: AppTheme.textColor.withOpacity(0.3),
                        onChanged: _isOn ? _setColorBrightness : null,
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s8,
                  ),
                ),
                Text(
                  '${(_colorBrightness / 255 * 100).round()}%',
                  style: AppTextStyles.bodySmall(color: AppTheme.textColor),
                ),
              ],
            ),

            // White brightness slider (only if light supports it)
            if (supportsWhiteValue) ...[
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s8,
                ),
              ),
              Row(
                children: [
                  Container(
                    width: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s20,
                    ),
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s20,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.textColor.withOpacity(0.7),
                        width: 1,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s8,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'White brightness *',
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.textColor,
                          ),
                        ),
                        Slider(
                          value: _whiteBrightness,
                          min: 0,
                          max: 255,
                          activeColor: AppTheme.popupButtonColor,
                          inactiveColor: AppTheme.textColor.withOpacity(0.3),
                          onChanged: _isOn ? _setWhiteBrightness : null,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s8,
                    ),
                  ),
                  Text(
                    '${(_whiteBrightness / 255 * 100).round()}%',
                    style: AppTextStyles.bodySmall(color: AppTheme.textColor),
                  ),
                ],
              ),
            ],

            // Mode selection buttons
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildModeButton(
                  icon: Icons.power_settings_new,
                  isSelected: false,
                  onTap: _toggleLight,
                ),
                _buildModeButton(
                  icon: Icons.palette,
                  isSelected: _mode == 'color',
                  onTap: () {
                    setState(() {
                      _mode = 'color';
                    });
                  },
                ),
                _buildModeButton(
                  icon: Icons.wb_incandescent,
                  isSelected: _mode == 'white',
                  onTap: () {
                    setState(() {
                      _mode = 'white';
                    });
                  },
                ),
              ],
            ),

            // Preset color swatches
            if (supportsColor) ...[
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
              Wrap(
                spacing: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
                runSpacing: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
                children: _presetColors
                    .map((color) => _buildPresetColorSwatch(color))
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildModeButton({
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s48),
        height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s48),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.popupButtonColor.withOpacity(0.3)
              : Colors.transparent,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected
                ? AppTheme.popupButtonColor
                : AppTheme.textColor.withOpacity(0.3),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Icon(
          icon,
          size: ResponsiveUtils.getResponsiveIconSize(context, AppSpacing.s20),
          color: AppTheme.textColor,
        ),
      ),
    );
  }

  Widget _buildPresetColorSwatch(Color color) {
    final isSelected = _selectedColor.value == color.value;

    return GestureDetector(
      onTap: _isOn ? () => _setColor(color) : null,
      child: Container(
        width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s48),
        height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s48),
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected
                ? AppTheme.popupButtonColor
                : AppTheme.textColor.withOpacity(0.3),
            width: isSelected ? 3 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: isSelected
            ? Icon(
                Icons.check,
                color: Colors.white,
                size: ResponsiveUtils.getResponsiveIconSize(
                  context,
                  AppSpacing.s16,
                ),
              )
            : null,
      ),
    );
  }
}

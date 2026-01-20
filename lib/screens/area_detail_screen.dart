import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/dashboard_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';
import 'select_device_type_screen.dart';

class AreaDetailScreen extends StatelessWidget {
  final String areaId;
  final String areaName;

  const AreaDetailScreen({
    super.key,
    required this.areaId,
    required this.areaName,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Stack(
          children: [
            // Soft background glow like the design.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0xFFEAF7FF),
                      AppTheme.backgroundWhite,
                    ],
                  ),
                ),
              ),
            ),
            Consumer<DashboardViewModel>(
              builder: (context, viewModel, child) {
                final devices = viewModel.getDevicesForArea(areaId);
                final activeCount = _countActiveDevices(viewModel, devices);

                // Simple split for now:
                // - First 2 devices => slider row
                // - Remaining => toggle grid
                final sliderDevices = devices.take(2).toList();
                final toggleDevices = devices.skip(2).toList();

                return Column(
                  children: [
                    _Header(
                      title: areaName,
                      subtitle:
                          '$activeCount device${activeCount == 1 ? '' : 's'} are active now',
                      onBack: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s20,
                          ),
                        ),
                        child: Column(
                          children: [
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                            _ThermostatSection(),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                            _SliderRow(
                              titleLeft: sliderDevices.isNotEmpty
                                  ? _deviceName(sliderDevices[0])
                                  : 'Device 1',
                              titleRight: sliderDevices.length > 1
                                  ? _deviceName(sliderDevices[1])
                                  : 'Device 2',
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s16,
                              ),
                            ),
                            _DevicesGridHeader(
                              onAdd: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const SelectDeviceTypeScreen(),
                                  ),
                                );
                              },
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                            _ToggleDevicesGrid(
                              devices: toggleDevices,
                              onAdd: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const SelectDeviceTypeScreen(),
                                  ),
                                );
                              },
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _ThermostatModesBar(),
                    const BottomNavigationWidget(currentIndex: 0),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  static String _deviceName(Map<String, dynamic> device) {
    return device['name_by_user']?.toString() ??
        device['name']?.toString() ??
        'Device';
  }

  int _countActiveDevices(DashboardViewModel viewModel, List<Map<String, dynamic>> devices) {
    int count = 0;
    for (final d in devices) {
      final deviceId = d['id']?.toString();
      if (deviceId == null) continue;
      final entityId = viewModel.getPrimaryEntityId(deviceId);
      if (entityId == null) continue;
      final state = viewModel.getEntityState(entityId);
      final s = state?['state']?.toString();
      if (s != null && s != 'off' && s != 'unavailable' && s != 'unknown') {
        count++;
      }
    }
    return count;
  }
}

class _Header extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onBack;

  const _Header({
    required this.title,
    required this.subtitle,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final radius = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s32);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(radius),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: onBack,
            child: Icon(
              Icons.arrow_back,
              color: AppTheme.createProfileIconColor,
              size: ResponsiveUtils.getResponsiveIconSize(context, AppSpacing.s24),
            ),
          ),
          SizedBox(width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: AppTextStyles.h2(color: AppTheme.createProfileTitleColor)
                      .copyWith(fontWeight: FontWeight.w800),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s4)),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySmall(color: AppTheme.createProfileHintColor),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          SizedBox(width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s36)),
        ],
      ),
    );
  }
}

class _ThermostatSection extends StatefulWidget {
  const _ThermostatSection();

  @override
  State<_ThermostatSection> createState() => _ThermostatSectionState();
}

class _ThermostatSectionState extends State<_ThermostatSection> {
  // Local state for dragging (similar to DashboardScreen)
  double? _localTargetTempLow;
  double? _localTargetTempHigh;
  double? _prevRealTargetTempLow;
  double? _prevRealTargetTempHigh;

  @override
  Widget build(BuildContext context) {
    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        // Get first climate device
        final climateDevices = viewModel.devices.where((device) {
          final deviceId = device['id']?.toString() ?? '';
          return viewModel.isClimateDevice(deviceId);
        }).toList();

        Map<String, dynamic>? climateState;
        String? climateEntityId;
        if (climateDevices.isNotEmpty) {
          final firstClimateDevice = climateDevices.first;
          final deviceId = firstClimateDevice['id']?.toString() ?? '';
          climateEntityId = viewModel.getFirstClimateEntityId(deviceId);
          if (climateEntityId != null) {
            climateState = viewModel.getEntityState(climateEntityId);
            if (climateState != null) {
              final attributes =
                  climateState['attributes'] as Map<String, dynamic>? ?? {};
              if (!attributes.containsKey('current_temperature') &&
                  !attributes.containsKey('temperature')) {
                climateState = null;
              }
            }
          }
        }

        final attributes = climateState?['attributes'] as Map<String, dynamic>? ?? {};
        final hvacMode = climateState?['state']?.toString().toLowerCase() ?? 'off';
        final isOn = hvacMode != 'off' && hvacMode != 'unavailable';
        final currentTemp = attributes['current_temperature']?.toDouble() ?? 22.0;

        // Get temperature values
        final realTargetTempLow = attributes['target_temp_low']?.toDouble();
        final realTargetTempHigh = attributes['target_temp_high']?.toDouble();
        final minTemp = attributes['min_temp']?.toDouble() ?? 45.0;
        final maxTemp = attributes['max_temp']?.toDouble() ?? 95.0;

        // Use local values if dragging, otherwise use real values
        double targetTempLow = _localTargetTempLow ?? realTargetTempLow ?? 70.0;
        double targetTempHigh = _localTargetTempHigh ?? realTargetTempHigh ?? 77.0;

        // Detect external changes
        if (_prevRealTargetTempLow != null &&
            realTargetTempLow != null &&
            (_prevRealTargetTempLow! - realTargetTempLow).abs() > 0.5 &&
            _localTargetTempLow != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _localTargetTempLow = null;
              });
            }
          });
        }
        if (_prevRealTargetTempHigh != null &&
            realTargetTempHigh != null &&
            (_prevRealTargetTempHigh! - realTargetTempHigh).abs() > 0.5 &&
            _localTargetTempHigh != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _localTargetTempHigh = null;
              });
            }
          });
        }

        _prevRealTargetTempLow = realTargetTempLow;
        _prevRealTargetTempHigh = realTargetTempHigh;

        final centerCircleSize = ResponsiveUtils.getResponsiveSpacing(context, 200.0);
        final gaugeSize = centerCircleSize * 1.6; // Larger container for gauge outside circle
        final thermostatState = isOn ? 1 : 0;
        // Gradient colors matching the image: red-orange for heating, blue-cyan for cooling
        final redOrangeStart = const Color(0xFFFF6B35); // Red-orange
        final redOrangeEnd = const Color(0xFFE05A5A); // Lighter red
        final blueCyanStart = const Color(0xFF4A90E2); // Blue
        final blueCyanEnd = const Color(0xFF62B8EE); // Lighter blue-cyan

        return Container(
          padding: EdgeInsets.symmetric(
            vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
          child: SizedBox(
            width: gaugeSize,
            height: gaugeSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Gradient-based padding/glow around the circle
                Container(
                  width: gaugeSize,
                  height: gaugeSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFFEAF7FF).withValues(alpha: 0.6),
                        const Color(0xFFEAF7FF).withValues(alpha: 0.2),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.7, 1.0],
                    ),
                  ),
                ),
                // Gauge positioned outside the central circle
                SfRadialGauge(
                  axes: <RadialAxis>[
                    RadialAxis(
                      minimum: minTemp,
                      maximum: maxTemp,
                      startAngle: 120,
                      endAngle: 60,
                      showTicks: false,
                      showLabels: false,
                      radiusFactor: 1.0, // Position gauge at outer edge
                      axisLineStyle: AxisLineStyle(
                        thickness: 0, // Hide the base axis line
                        cornerStyle: CornerStyle.bothCurve,
                      ),
                      ranges: [
                        // Red-orange gradient range (heating) - left side
                        // Create gradient effect using multiple ranges
                        GaugeRange(
                          startValue: minTemp,
                          endValue: targetTempLow * 0.3 + minTemp * 0.7,
                          color: thermostatState < 1
                              ? AppTheme.createProfileHintColor.withValues(alpha: 0.25)
                              : redOrangeStart,
                          startWidth: 16,
                          endWidth: 16,
                        ),
                        GaugeRange(
                          startValue: targetTempLow * 0.3 + minTemp * 0.7,
                          endValue: targetTempLow * 0.7 + minTemp * 0.3,
                          color: thermostatState < 1
                              ? AppTheme.createProfileHintColor.withValues(alpha: 0.25)
                              : Color.lerp(redOrangeStart, redOrangeEnd, 0.5)!,
                          startWidth: 16,
                          endWidth: 16,
                        ),
                        GaugeRange(
                          startValue: targetTempLow * 0.7 + minTemp * 0.3,
                          endValue: targetTempLow,
                          color: thermostatState < 1
                              ? AppTheme.createProfileHintColor.withValues(alpha: 0.25)
                              : redOrangeEnd,
                          startWidth: 16,
                          endWidth: 16,
                        ),
                        // Blue-cyan gradient range (cooling) - right side
                        GaugeRange(
                          startValue: targetTempHigh,
                          endValue: targetTempHigh * 0.7 + maxTemp * 0.3,
                          color: thermostatState < 1
                              ? AppTheme.createProfileHintColor.withValues(alpha: 0.25)
                              : blueCyanStart,
                          startWidth: 16,
                          endWidth: 16,
                        ),
                        GaugeRange(
                          startValue: targetTempHigh * 0.7 + maxTemp * 0.3,
                          endValue: targetTempHigh * 0.3 + maxTemp * 0.7,
                          color: thermostatState < 1
                              ? AppTheme.createProfileHintColor.withValues(alpha: 0.25)
                              : Color.lerp(blueCyanStart, blueCyanEnd, 0.5)!,
                          startWidth: 16,
                          endWidth: 16,
                        ),
                        GaugeRange(
                          startValue: targetTempHigh * 0.3 + maxTemp * 0.7,
                          endValue: maxTemp,
                          color: thermostatState < 1
                              ? AppTheme.createProfileHintColor.withValues(alpha: 0.25)
                              : blueCyanEnd,
                          startWidth: 16,
                          endWidth: 16,
                        ),
                      ],
                      pointers: <GaugePointer>[
                        if (isOn) ...[
                          // Red-orange thumb (heating) - draggable, at the end of red range
                          MarkerPointer(
                            value: targetTempLow,
                            enableDragging: true,
                            markerType: MarkerType.circle,
                            markerWidth: 32,
                            markerHeight: 32,
                            color: thermostatState < 1
                                ? AppTheme.createProfileHintColor.withValues(alpha: 0.5)
                                : redOrangeEnd, // Solid red thumb at the end
                            onValueChanged: (v) {
                              setState(() {
                                _localTargetTempLow = v.clamp(minTemp, targetTempHigh - 1.0).toDouble();
                              });
                            },
                            onValueChangeEnd: (v) {
                              if (climateEntityId != null) {
                                final clampedValue = v.clamp(minTemp, targetTempHigh - 1.0).toDouble();
                                viewModel.callClimateService(
                                  climateEntityId,
                                  'set_temperature',
                                  {
                                    'target_temp_low': clampedValue,
                                    'target_temp_high': targetTempHigh,
                                  },
                                );
                              }
                            },
                          ),
                          // Blue-cyan thumb (cooling) - draggable, at the end of blue range
                          MarkerPointer(
                            value: targetTempHigh,
                            enableDragging: true,
                            markerType: MarkerType.circle,
                            markerWidth: 32,
                            markerHeight: 32,
                            color: thermostatState < 1
                                ? AppTheme.createProfileHintColor.withValues(alpha: 0.5)
                                : blueCyanStart, // Solid blue thumb at the end
                            onValueChanged: (v) {
                              setState(() {
                                _localTargetTempHigh = v.clamp(targetTempLow + 1.0, maxTemp).toDouble();
                              });
                            },
                            onValueChangeEnd: (v) {
                              if (climateEntityId != null) {
                                final clampedValue = v.clamp(targetTempLow + 1.0, maxTemp).toDouble();
                                viewModel.callClimateService(
                                  climateEntityId,
                                  'set_temperature',
                                  {
                                    'target_temp_low': targetTempLow,
                                    'target_temp_high': clampedValue,
                                  },
                                );
                              }
                            },
                          ),
                        ],
                      ],
                      annotations: [],
                    ),
                  ],
                ),
                // Central white circle with content (positioned on top)
                Container(
                  width: centerCircleSize,
                  height: centerCircleSize,
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundWhite,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Temperature readings
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '${targetTempLow.toStringAsFixed(0)}°F',
                            style: TextStyle(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 24),
                              fontWeight: FontWeight.w600,
                              color: AppTheme.createProfileTitleColor,
                              fontFamily: 'Roboto',
                            ),
                          ),
                          SizedBox(
                            width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
                          ),
                          Text(
                            '${targetTempHigh.toStringAsFixed(0)}°F',
                            style: TextStyle(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 24),
                              fontWeight: FontWeight.w600,
                              color: AppTheme.createProfileTitleColor,
                              fontFamily: 'Roboto',
                            ),
                          ),
                        ],
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                      ),
                      // Mode indicator
                      Text(
                        hvacMode == 'heat_cool' ? 'Auto' : hvacMode.toUpperCase(),
                        style: TextStyle(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(context, 14),
                          fontWeight: FontWeight.w400,
                          color: AppTheme.createProfileHintColor,
                          fontFamily: 'Roboto',
                        ),
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
                      ),
                      // Control buttons
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Minus button (no elevated circle)
                          Icon(
                            Icons.remove,
                            size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                            color: AppTheme.createProfileTitleColor,
                          ),
                          SizedBox(
                            width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
                          ),
                          // Power button (with elevated white circle)
                          Container(
                            width: ResponsiveUtils.getResponsiveIconSize(context, 40),
                            height: ResponsiveUtils.getResponsiveIconSize(context, 40),
                            decoration: BoxDecoration(
                              color: AppTheme.backgroundWhite,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.power_settings_new,
                              size: ResponsiveUtils.getResponsiveIconSize(context, 20),
                              color: AppTheme.createProfileTitleColor,
                            ),
                          ),
                          SizedBox(
                            width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
                          ),
                          // Plus button (no elevated circle)
                          Icon(
                            Icons.add,
                            size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                            color: AppTheme.createProfileTitleColor,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

}

class _SliderRow extends StatelessWidget {
  final String titleLeft;
  final String titleRight;

  const _SliderRow({
    required this.titleLeft,
    required this.titleRight,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _MiniSlider(title: titleLeft)),
        SizedBox(width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16)),
        Expanded(child: _MiniSlider(title: titleRight)),
      ],
    );
  }
}

class _MiniSlider extends StatefulWidget {
  final String title;
  const _MiniSlider({required this.title});

  @override
  State<_MiniSlider> createState() => _MiniSliderState();
}

class _MiniSliderState extends State<_MiniSlider> {
  double _v = 0.4;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.title,
          style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
          textAlign: TextAlign.center,
        ),
        Slider(
          value: _v,
          onChanged: (nv) => setState(() => _v = nv),
          activeColor: AppTheme.splashButtonBackgroundColor,
          inactiveColor: AppTheme.createProfileHintColor.withValues(alpha: 0.25),
        ),
      ],
    );
  }
}

class _DevicesGridHeader extends StatelessWidget {
  final VoidCallback onAdd;
  const _DevicesGridHeader({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final size = ResponsiveUtils.getResponsiveIconSize(context, AppSpacing.s36);
    return Row(
      children: [
        Expanded(
          child: Text(
            'Device',
            style: AppTextStyles.h3(color: AppTheme.createProfileTitleColor)
                .copyWith(fontWeight: FontWeight.w800),
          ),
        ),
        GestureDetector(
          onTap: onAdd,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.backgroundWhite,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              Icons.add,
              color: AppTheme.splashButtonBackgroundColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _ToggleDevicesGrid extends StatelessWidget {
  final List<Map<String, dynamic>> devices;
  final VoidCallback onAdd;

  const _ToggleDevicesGrid({
    required this.devices,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      ...devices.map((d) => _ToggleDeviceCard(name: AreaDetailScreen._deviceName(d))),
      _AddCard(onTap: onAdd),
    ];

    return GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      mainAxisSpacing: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: items,
    );
  }
}

class _ToggleDeviceCard extends StatelessWidget {
  final String name;
  const _ToggleDeviceCard({required this.name});

  @override
  Widget build(BuildContext context) {
    final radius = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
        border: Border.all(
          color: AppTheme.createProfileHintColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      padding: EdgeInsets.all(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.lightbulb_outline,
            color: AppTheme.createProfileIconColor,
            size: ResponsiveUtils.getResponsiveIconSize(context, AppSpacing.s32),
          ),
          SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
          Text(
            name,
            style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
          Container(
            height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s28),
            decoration: BoxDecoration(
              color: AppTheme.backgroundWhite,
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
              ),
              border: Border.all(
                color: AppTheme.createProfileHintColor.withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'On',
                  style: AppTextStyles.bodySmall(color: AppTheme.createProfileHintColor),
                ),
                SizedBox(width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
                Container(
                  width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
                  height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
                  decoration: BoxDecoration(
                    color: AppTheme.splashButtonBackgroundColor,
                    shape: BoxShape.circle,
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

class _AddCard extends StatelessWidget {
  final VoidCallback onTap;
  const _AddCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final radius = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.backgroundWhite,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            Icons.add,
            size: ResponsiveUtils.getResponsiveIconSize(context, AppSpacing.s40),
            color: AppTheme.splashButtonBackgroundColor,
          ),
        ),
      ),
    );
  }
}

class _ThermostatModesBar extends StatelessWidget {
  const _ThermostatModesBar();

  @override
  Widget build(BuildContext context) {
    final pad = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20);
    return Padding(
      padding: EdgeInsets.fromLTRB(pad, 0, pad, ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
      child: Container(
        padding: EdgeInsets.all(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12)),
        decoration: BoxDecoration(
          color: AppTheme.backgroundWhite,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Row(
          children: const [
            Expanded(child: _ModePill(label: 'Auto', selected: true)),
            SizedBox(width: 10),
            Expanded(child: _ModePill(label: 'Fan')),
            SizedBox(width: 10),
            Expanded(child: _ModePill(label: 'Eco')),
            SizedBox(width: 10),
            Expanded(child: _ModePill(label: 'Auto')),
          ],
        ),
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  final String label;
  final bool selected;

  const _ModePill({
    required this.label,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s44),
      decoration: BoxDecoration(
        color: selected ? AppTheme.splashButtonBackgroundColor : AppTheme.backgroundWhite,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        border: Border.all(
          color: AppTheme.createProfileHintColor.withValues(alpha: 0.25),
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: AppTextStyles.bodySmall(
          color: selected ? AppTheme.textWhite : AppTheme.createProfileTitleColor,
        ).copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}


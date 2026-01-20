import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/dashboard_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';
import 'devices_screen.dart';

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
                                    builder: (_) => DevicesScreen(
                                      initialAreaName: areaName,
                                    ),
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
                                    builder: (_) => DevicesScreen(
                                      initialAreaName: areaName,
                                    ),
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

class _ThermostatSection extends StatelessWidget {
  const _ThermostatSection();

  @override
  Widget build(BuildContext context) {
    // Render thermostat based on DashboardScreen._buildThermostatSection logic.
    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        // Get first climate device (same logic as DashboardScreen)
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

            // Validate climate state has required attributes
            if (climateState != null) {
              final attributes =
                  climateState?['attributes'] as Map<String, dynamic>? ?? {};
              if (!attributes.containsKey('current_temperature') &&
                  !attributes.containsKey('temperature')) {
                climateState = null;
              }
            }
          }
        }

        final attributes = climateState?['attributes'] as Map<String, dynamic>? ?? {};
        final hvacMode =
            climateState?['state']?.toString().toLowerCase() ?? 'off';
        final isOn = hvacMode != 'off' && hvacMode != 'unavailable';

        final currentTemp = (attributes['current_temperature'] ?? attributes['temperature']);
        final targetTemp = attributes['temperature'];

        final currentText = currentTemp != null ? '${currentTemp.toString()}°' : '--';
        final targetText = targetTemp != null ? '${targetTemp.toString()}°' : '--';

        // Match the design: red + blue arcs, dimmed when off/unavailable.
        final leftArcColor = isOn
            ? const Color(0xFFE05A5A)
            : AppTheme.createProfileHintColor.withValues(alpha: 0.25);
        final rightArcColor = isOn
            ? const Color(0xFF4A90E2)
            : AppTheme.createProfileHintColor.withValues(alpha: 0.25);

        return Container(
          padding: EdgeInsets.symmetric(
            vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
          child: SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s320),
            child: SfRadialGauge(
              axes: [
                RadialAxis(
                  showLabels: false,
                  showTicks: true,
                  interval: 10,
                  ticksPosition: ElementsPosition.outside,
                  majorTickStyle: MajorTickStyle(
                    length: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                    thickness: 2,
                    color: AppTheme.createProfileHintColor.withValues(alpha: 0.35),
                  ),
                  minorTicksPerInterval: 0,
                  axisLineStyle: AxisLineStyle(
                    thickness: 18,
                    cornerStyle: CornerStyle.bothCurve,
                    color: AppTheme.createProfileHintColor.withValues(alpha: 0.15),
                  ),
                  pointers: [
                    RangePointer(
                      value: 60,
                      width: 18,
                      color: leftArcColor,
                      cornerStyle: CornerStyle.bothCurve,
                    ),
                    RangePointer(
                      value: 77,
                      width: 18,
                      color: rightArcColor,
                      cornerStyle: CornerStyle.bothCurve,
                    ),
                  ],
                  annotations: [
                    GaugeAnnotation(
                      angle: 90,
                      positionFactor: 0.0,
                      widget: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                currentText,
                                style: AppTextStyles.h3(
                                  color: AppTheme.createProfileTitleColor,
                                ),
                              ),
                              SizedBox(
                                width: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s32,
                                ),
                              ),
                              Text(
                                targetText,
                                style: AppTextStyles.h3(
                                  color: AppTheme.createProfileTitleColor,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s8,
                            ),
                          ),
                          Text(
                            hvacMode == 'heat_cool' ? 'Auto' : hvacMode.toUpperCase(),
                            style: AppTextStyles.bodySmall(
                              color: AppTheme.createProfileHintColor,
                            ),
                          ),
                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s12,
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _CircleButton(icon: Icons.remove),
                              SizedBox(
                                width: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s20,
                                ),
                              ),
                              _CircleButton(icon: Icons.power_settings_new),
                              SizedBox(
                                width: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s20,
                                ),
                              ),
                              _CircleButton(icon: Icons.add),
                            ],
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
    );
  }
}

class _CircleButton extends StatelessWidget {
  final IconData icon;

  const _CircleButton({required this.icon});

  @override
  Widget build(BuildContext context) {
    final size = ResponsiveUtils.getResponsiveIconSize(context, AppSpacing.s48);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Icon(
        icon,
        color: AppTheme.createProfileTitleColor,
      ),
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


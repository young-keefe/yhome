import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/dashboard_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';
import 'select_device_type_screen.dart';

class AreaDetailScreen extends StatefulWidget {
  final String areaId;
  final String areaName;

  const AreaDetailScreen({
    super.key,
    required this.areaId,
    required this.areaName,
  });

  @override
  State<AreaDetailScreen> createState() => _AreaDetailScreenState();

  static String _deviceName(Map<String, dynamic> device) {
    return device['name_by_user']?.toString() ??
        device['name']?.toString() ??
        'Device';
  }
}

class _AreaDetailScreenState extends State<AreaDetailScreen> {
  void _tLog(String message, {Map<String, Object?>? data}) {
    if (!kDebugMode) return;
    developer.log(
      data == null ? message : '$message | $data',
      name: 'AreaDetail/Thermostat',
    );
  }

  // Thermostat UI state (mirrors DashboardScreen so we can share styling/logic)
  double _lowTemp = 17;
  double _highTemp = 29;
  String _activePointer = 'low'; // 'low' or 'high'
  int _thermostatState = -1; // -1 not available, 0 off, 1 on
  String? _lastHvacMode; // Store last HVAC mode before turning off

  // Local state for smooth dragging (UI only, not sent to backend until drag ends)
  double? _localTargetTemp;

  // Local state for dragging (similar to DashboardScreen)
  double? _localTargetTempLow;
  double? _localTargetTempHigh;

  // Track previous real values to detect external changes
  double? _prevRealTargetTemp;
  double? _prevRealTargetTempLow;
  double? _prevRealTargetTempHigh;

  Color getThermoStateRadialColor() {
    return _thermostatState == -1
        ? AppTheme.thermoStateNARadialColor
        : AppTheme.thermoStateOFFRadialColor;
  }

  Color getThemoStateOffColor() {
    return _thermostatState == -1
        ? AppTheme.thermostatNAElementsColor
        : AppTheme.thermostatOffElementsColor;
  }

  Color getThemoStateOffBGColor() {
    return _thermostatState == -1
        ? AppTheme.thermostatNAColor
        : AppTheme.thermostatOffColor;
  }

  Color getThemoStateDialOFFBGColor() {
    return _thermostatState == -1
        ? AppTheme.thermoStateNADialColor
        : AppTheme.thermoStateOFFDialColor;
  }

  @override
  void initState() {
    super.initState();
    // Keep status bar styling consistent with LoginScreen.
    AppTheme.updateStatusBarStyle();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Consumer<DashboardViewModel>(
          builder: (context, viewModel, child) {
                final devices = viewModel.getDevicesForArea(widget.areaId);
                final activeCount = _countActiveDevices(viewModel, devices);
                final onAdd = () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const SelectDeviceTypeScreen(),
                    ),
                  );
                };

                // Thermostat (climate) entity for this area
                String? climateEntityId;
                Map<String, dynamic>? climateState;
                final climateDevices = devices.where((d) {
                  final deviceId = d['id']?.toString() ?? '';
                  return deviceId.isNotEmpty &&
                      viewModel.isClimateDevice(deviceId);
                }).toList();

                _tLog(
                  'thermostat:get start',
                  data: {
                    'areaId': widget.areaId,
                    'areaName': widget.areaName,
                    'devicesInArea': devices.length,
                    'climateDevicesInArea': climateDevices.length,
                  },
                );

                if (climateDevices.isNotEmpty) {
                  final deviceId = climateDevices.first['id']?.toString() ?? '';
                  climateEntityId = viewModel.getFirstClimateEntityId(deviceId);
                  if (climateEntityId != null) {
                    final s = viewModel.getEntityState(climateEntityId);
                    if (s != null) {
                      final attrs =
                          s['attributes'] as Map<String, dynamic>? ?? {};
                      if (attrs.containsKey('current_temperature') ||
                          attrs.containsKey('temperature')) {
                        climateState = s;
                        _tLog(
                          'thermostat:get ok',
                          data: {
                            'deviceId': deviceId,
                            'entityId': climateEntityId,
                            'state': s['state'],
                            'preset_mode': attrs['preset_mode'],
                            'fan_mode': attrs['fan_mode'],
                            'swing_mode': attrs['swing_mode'],
                            'hvac_action': attrs['hvac_action'],
                            'temperature': attrs['temperature'],
                            'target_temp_low': attrs['target_temp_low'],
                            'target_temp_high': attrs['target_temp_high'],
                            'current_temperature': attrs['current_temperature'],
                            'hvac_modes': attrs['hvac_modes'],
                          },
                        );
                      } else {
                        _tLog(
                          'thermostat:get missing temperature attributes',
                          data: {
                            'entityId': climateEntityId,
                            'state': s['state'],
                            'attributeKeys': attrs.keys.toList(),
                          },
                        );
                      }
                    } else {
                      _tLog(
                        'thermostat:get entity state null',
                        data: {'entityId': climateEntityId},
                      );
                    }
                  } else {
                    _tLog(
                      'thermostat:get climateEntityId null',
                      data: {'deviceId': deviceId},
                    );
                  }
                }

                // Split devices into:
                // - sliderDevices: devices with a continuous value (brightness/position/volume/etc.)
                // - toggleDevices: everything else (excluding climate, since thermostat is shown above)
                final sliderDevices = devices
                    .where((d) => _isSliderDevice(viewModel, d))
                    .toList();

                final sliderDeviceIds = sliderDevices
                    .map((d) => d['id']?.toString())
                    .toSet();

                final toggleDevices = devices.where((d) {
                  final deviceId = d['id']?.toString() ?? '';
                  if (deviceId.isEmpty) return false;
                  if (sliderDeviceIds.contains(deviceId)) return false;
                  if (viewModel.isClimateDevice(deviceId)) return false;
                  return true;
                }).toList();

                return Column(
                  children: [
                    _Header(
                      title: widget.areaName,
                      subtitle:
                          '$activeCount device${activeCount == 1 ? '' : 's'} are active now',
                      onBack: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: ResponsiveUtils.getResponsiveHorizontalPadding(context),
                        child: Column(
                          children: [
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                            _buildThermostatSection(
                              viewModel: viewModel,
                              climateState: climateState,
                              climateEntityId: climateEntityId,
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                            if (sliderDevices.isNotEmpty)
                              _SliderDevicesGrid(devices: sliderDevices),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s16,
                              ),
                            ),
                            _DevicesGridHeader(onAdd: onAdd),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                            if (toggleDevices.length > 1)
                              _ToggleDevicesGrid(
                                devices: toggleDevices,
                                onAdd: onAdd,
                              )
                            else
                              _ToggleDevicesRow(
                                devices: toggleDevices,
                                onAdd: onAdd,
                              ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s8,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (climateEntityId != null)
                      _ThermostatModesBar(
                        viewModel: viewModel,
                        climateState: climateState,
                      ),
                    const BottomNavigationWidget(currentIndex: 0),
                  ],
                );
          },
        ),
      ),
    );
  }

  bool _isSliderDevice(
    DashboardViewModel viewModel,
    Map<String, dynamic> device,
  ) {
    final deviceId = device['id']?.toString() ?? '';
    if (deviceId.isEmpty) return false;

    final entityId = viewModel.getPrimaryEntityId(deviceId);
    if (entityId == null) return false;

    final state = viewModel.getEntityState(entityId);
    final attributes = state?['attributes'] as Map<String, dynamic>? ?? {};

    // Heuristics: these attributes usually indicate a continuous control UI.
    return attributes.containsKey('brightness') ||
        attributes.containsKey('current_position') ||
        attributes.containsKey('volume_level');
  }

  int _countActiveDevices(
    DashboardViewModel viewModel,
    List<Map<String, dynamic>> devices,
  ) {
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

  Widget _buildThermostatSection({
    required DashboardViewModel viewModel,
    required Map<String, dynamic>? climateState,
    required String? climateEntityId,
  }) {
    // Determine thermostat state from climate entity
    final hvacMode = climateState?['state']?.toString().toLowerCase() ?? 'off';

    return Container(
      margin: EdgeInsets.only(
        top: MediaQuery.of(context).size.height * 0.02, // 2% margin on top
        left: MediaQuery.of(context).size.width * 0.04, // 2% margin on left
        right: MediaQuery.of(context).size.width * 0.04, // 2% margin on right
      ),
      width: MediaQuery.of(context).size.width * 0.92, // 92% of screen width
      height: MediaQuery.of(context).size.height * 0.4, // 40% of screen height
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.circular(AppSpacing.s24),
      ),
      child: Stack(
        children: [
          // Center Circular Thermostat Control
          Positioned(
            top:
                MediaQuery.of(context).size.height *
                0.20, // Center vertically (half of 40%)
            left:
                MediaQuery.of(context).size.width *
                0.48, // Center horizontally (half of 100%)
            child: Transform.translate(
              offset: Offset(
                -MediaQuery.of(context).size.height *
                    0.17, // Half of circle diameter
                -MediaQuery.of(context).size.height *
                    0.16, // Half of circle diameter
              ),
              child: _buildCircularThermostatControl(
                climateState,
                climateEntityId,
                viewModel,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAutoModeButton(DashboardViewModel viewModel) {
    final buttonWidth = MediaQuery.of(context).size.width * 0.2;
    final buttonHeight = MediaQuery.of(context).size.height * 0.2;
    // Make hit area larger for better tap detection
    final hitAreaPadding = 0.0;

    return Container(
      width: buttonWidth + (hitAreaPadding * 2),
      height: buttonHeight + (hitAreaPadding * 2),
      padding: EdgeInsets.all(hitAreaPadding),
      color: Colors.transparent,
      child: SizedBox(
        width: buttonWidth,
        height: buttonHeight,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: double.infinity,
              child: Text(
                DashboardViewModel.modeTexts[viewModel.currentModeIndex],
                maxLines: 1,
                overflow: TextOverflow.visible,
                textAlign: TextAlign.center,
                style:
                    AppTextStyles.bodySmall(
                      color: _thermostatState < 1
                          ? getThemoStateOffColor()
                          : AppTheme.isDarkMode
                          ? const Color(
                              0xFFD1E8D7,
                            ) // Light green text for dark mode
                          : AppTheme
                                .primaryGray, // Dark gray text for light mode
                    ).copyWith(
                      fontSize:
                          MediaQuery.of(context).size.width *
                          0.03, // Responsive font size
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            SizedBox(height: MediaQuery.of(context).size.height * 0.005),
            // Mode icon from modeSvgPaths
            SvgPicture.asset(
              DashboardViewModel.modeSvgPaths[viewModel.currentModeIndex],
              width: buttonWidth / 2,
              height: buttonWidth / 2,
              colorFilter: ColorFilter.mode(
                _thermostatState < 1
                    ? getThemoStateOffColor()
                    : AppTheme.textColor,
                BlendMode.srcIn,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFanModeButton(DashboardViewModel viewModel) {
    final buttonWidth = MediaQuery.of(context).size.width * 0.2;
    final buttonHeight = MediaQuery.of(context).size.height * 0.2;
    // Make hit area larger for better tap detection
    final hitAreaPadding = 0.0;

    return Container(
      width: buttonWidth + (hitAreaPadding * 2),
      height: buttonHeight + (hitAreaPadding * 2),
      padding: EdgeInsets.all(hitAreaPadding),
      color: Colors.transparent,
      child: Container(
        width: buttonWidth,
        height: buttonHeight,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Fan icon
            Text(
              maxLines: 1,
              DashboardViewModel.fanModeTexts[viewModel.currentFanModeIndex],
              style:
                  AppTextStyles.bodySmall(
                    color: _thermostatState < 1
                        ? getThemoStateOffColor()
                        : AppTheme.textColor,
                  ).copyWith(
                    fontSize:
                        MediaQuery.of(context).size.width *
                        0.03, // Responsive font size
                    fontWeight: FontWeight.bold,
                  ),
            ),
            SizedBox(height: MediaQuery.of(context).size.height * 0.005),
            SvgPicture.asset(
              DashboardViewModel.fanModeSvgPaths[viewModel.currentFanModeIndex],
              width: buttonWidth / 2,
              height: buttonWidth / 2,
              colorFilter: ColorFilter.mode(
                _thermostatState < 1
                    ? getThemoStateOffColor()
                    : AppTheme.textColor,
                BlendMode.srcIn,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEcoModeButton(DashboardViewModel viewModel) {
    final buttonWidth = MediaQuery.of(context).size.width * 0.2;
    final buttonHeight = MediaQuery.of(context).size.height * 0.2;
    // Make hit area larger for better tap detection
    final hitAreaPadding = 0.0;

    return Container(
      width: buttonWidth + (hitAreaPadding * 2),
      height: buttonHeight + (hitAreaPadding * 2),
      padding: EdgeInsets.all(hitAreaPadding),
      color: Colors.transparent,
      child: Container(
        width: buttonWidth,
        height: buttonHeight,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Eco icon from opModeSvgPaths
            SvgPicture.asset(
              DashboardViewModel.opModeSvgPaths[viewModel.currentOpModeIndex],
              width: buttonWidth / 2,
              height: buttonWidth / 2,
              colorFilter: ColorFilter.mode(
                _thermostatState < 1
                    ? getThemoStateOffColor()
                    : AppTheme.textColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(height: MediaQuery.of(context).size.height * 0.005),
            Text(
              maxLines: 1,
              DashboardViewModel.opModeTexts[viewModel.currentOpModeIndex],
              style:
                  AppTextStyles.bodySmall(
                    color: _thermostatState < 1
                        ? getThemoStateOffColor()
                        : AppTheme.textColor,
                  ).copyWith(
                    fontSize:
                        MediaQuery.of(context).size.width *
                        0.03, // Responsive font size
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAutoScheduleModeButton(DashboardViewModel viewModel) {
    final buttonWidth = MediaQuery.of(context).size.width * 0.2;
    final buttonHeight = MediaQuery.of(context).size.height * 0.2;
    // Make hit area larger for better tap detection
    final hitAreaPadding = 0.0;

    return Container(
      width: buttonWidth + (hitAreaPadding * 2),
      height: buttonHeight + (hitAreaPadding * 2),
      padding: EdgeInsets.all(hitAreaPadding),
      color: Colors.transparent,
      child: Container(
        width: buttonWidth,
        height: buttonHeight,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Swing mode icon from swingModeSvgPaths
            SvgPicture.asset(
              DashboardViewModel.swingModeSvgPaths[viewModel
                  .currentSwingModeIndex],
              width: buttonWidth / 2,
              height: buttonWidth / 2,
              colorFilter: ColorFilter.mode(
                _thermostatState < 1
                    ? getThemoStateOffColor()
                    : AppTheme.textColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(height: MediaQuery.of(context).size.height * 0.005),
            Text(
              maxLines: 1,
              DashboardViewModel.swingModeTexts[viewModel
                  .currentSwingModeIndex],
              style:
                  AppTextStyles.bodySmall(
                    color: _thermostatState < 1
                        ? getThemoStateOffColor()
                        : AppTheme.textColor,
                  ).copyWith(
                    fontSize:
                        MediaQuery.of(context).size.width *
                        0.03, // Responsive font size
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  // Build individual HVAC corner button for 4 corners around the circle
  Widget _buildHVACCornerButton(
    Map<String, dynamic>? climateState,
    String climateEntityId,
    DashboardViewModel viewModel,
    String mode,
    String position,
  ) {
    final attributes =
        climateState?['attributes'] as Map<String, dynamic>? ?? {};
    final hvacModes =
        (attributes['hvac_modes'] as List<dynamic>?)
            ?.map((e) => e.toString().toLowerCase())
            .toList() ??
        ['off', 'heat', 'cool', 'heat_cool'];
    final currentMode =
        climateState?['state']?.toString().toLowerCase() ?? 'off';

    // Check if this mode is available
    if (!hvacModes.contains(mode.toLowerCase())) {
      return SizedBox.shrink(); // Don't show if mode not available
    }

    final isActive = mode.toLowerCase() == currentMode;

    // Map mode to display name and icon
    String getModeDisplayName(String mode) {
      switch (mode.toLowerCase()) {
        case 'off':
          return 'Off';
        case 'heat':
          return 'Heat';
        case 'cool':
          return 'Cool';
        case 'heat_cool':
          return 'Auto';
        default:
          return mode;
      }
    }

    IconData getModeIcon(String mode) {
      switch (mode.toLowerCase()) {
        case 'off':
          return Icons.power_settings_new;
        case 'heat':
          return Icons.local_fire_department;
        case 'cool':
          return Icons.ac_unit;
        case 'heat_cool':
          return Icons.thermostat;
        default:
          return Icons.settings;
      }
    }

    Color getModeColor(String mode, bool isActive) {
      if (!isActive) {
        return AppTheme.thermostatBgColor;
      }
      switch (mode.toLowerCase()) {
        case 'off':
          return AppTheme.textColor.withOpacity(0.3);
        case 'heat':
          return Colors.orange;
        case 'cool':
          return Colors.blue;
        case 'heat_cool':
          return Colors.yellow.shade700;
        default:
          return AppTheme.backgroundWhite;
      }
    }

    Widget buttonChild;
    if (position == 'bar') {
      final pillHeight = ResponsiveUtils.getResponsiveSpacing(
        context,
        AppSpacing.s44,
      );
      final radius = ResponsiveUtils.getResponsiveSpacing(
        context,
        AppSpacing.s16,
      );
      final iconSize = ResponsiveUtils.getResponsiveIconSize(
        context,
        AppSpacing.s20,
      );
      final contentColor = isActive
          ? AppTheme.textWhite
          : AppTheme.createProfileTitleColor;

      buttonChild = Container(
        height: pillHeight,
        decoration: BoxDecoration(
          color: isActive
              ? AppTheme.splashButtonBackgroundColor
              : AppTheme.backgroundWhite,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.25),
          ),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(getModeIcon(mode), size: iconSize, color: contentColor),
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s6,
              ),
            ),
            Text(
              getModeDisplayName(mode),
              style: AppTextStyles.bodySmall(
                color: contentColor,
              ).copyWith(fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
            ),
          ],
        ),
      );
    } else {
      buttonChild = Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            getModeIcon(mode),
            color: isActive
                ? getModeColor(mode, true)
                : AppTheme.textColor.withOpacity(0.7),
            size: MediaQuery.of(context).size.height * 0.04,
          ),
          SizedBox(height: MediaQuery.of(context).size.height * 0.005),
          Text(
            getModeDisplayName(mode),
            style:
                AppTextStyles.bodySmall(
                  color: isActive
                      ? getModeColor(mode, true)
                      : AppTheme.textColor.withOpacity(0.7),
                ).copyWith(
                  fontSize: MediaQuery.of(context).size.width * 0.028,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                ),
          ),
        ],
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (!isActive) {
          _tLog(
            'thermostat:set hvac_mode',
            data: {
              'entityId': climateEntityId,
              'from': currentMode,
              'to': mode,
              'source': 'hvacCornerButton',
            },
          );
          viewModel.callClimateService(climateEntityId, 'set_hvac_mode', {
            'hvac_mode': mode,
          });
        }
      },
      child: buttonChild,
    );
  }

  // Build HVAC mode buttons (Off, Heat, Cool, Heat/Cool)
  Widget _buildHVACModeButtons(
    Map<String, dynamic>? climateState,
    String? climateEntityId,
    DashboardViewModel viewModel,
  ) {
    final attributes =
        climateState?['attributes'] as Map<String, dynamic>? ?? {};
    final hvacModes =
        (attributes['hvac_modes'] as List<dynamic>?)
            ?.map((e) => e.toString().toLowerCase())
            .toList() ??
        ['off', 'heat', 'cool', 'heat_cool'];
    final currentMode =
        climateState?['state']?.toString().toLowerCase() ?? 'off';

    // Map mode to display name and icon
    String getModeDisplayName(String mode) {
      switch (mode.toLowerCase()) {
        case 'off':
          return 'Off';
        case 'heat':
          return 'Heat';
        case 'cool':
          return 'Cool';
        case 'heat_cool':
          return 'Auto';
        default:
          return mode;
      }
    }

    IconData getModeIcon(String mode) {
      switch (mode.toLowerCase()) {
        case 'off':
          return Icons.power_settings_new;
        case 'heat':
          return Icons.local_fire_department;
        case 'cool':
          return Icons.ac_unit;
        case 'heat_cool':
          return Icons.thermostat;
        default:
          return Icons.settings;
      }
    }

    Color getModeColor(String mode, bool isActive) {
      if (!isActive) {
        return AppTheme.thermostatBgColor;
      }
      switch (mode.toLowerCase()) {
        case 'off':
          return AppTheme.textColor.withOpacity(0.3);
        case 'heat':
          return Colors.orange;
        case 'cool':
          return Colors.blue;
        case 'heat_cool':
          return Colors.yellow.shade700;
        default:
          return AppTheme.backgroundWhite;
      }
    }

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: MediaQuery.of(context).size.width * 0.04,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: hvacModes.map((mode) {
          final isActive = mode == currentMode;
          return Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.of(context).size.width * 0.01,
              ),
              child: GestureDetector(
                onTap: () {
                  if (climateEntityId != null && !isActive) {
                    viewModel.callClimateService(
                      climateEntityId!,
                      'set_hvac_mode',
                      {'hvac_mode': mode},
                    );
                  }
                },
                child: Container(
                  padding: EdgeInsets.symmetric(
                    vertical: MediaQuery.of(context).size.height * 0.015,
                    horizontal: MediaQuery.of(context).size.width * 0.02,
                  ),
                  decoration: BoxDecoration(
                    color: getModeColor(mode, isActive),
                    borderRadius: BorderRadius.circular(AppSpacing.s12),
                    border: Border.all(
                      color: isActive
                          ? AppTheme.textColor
                          : AppTheme.textColor.withOpacity(0.3),
                      width: isActive ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        getModeIcon(mode),
                        color: isActive ? Colors.white : AppTheme.textColor,
                        size: MediaQuery.of(context).size.height * 0.03,
                      ),
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.005,
                      ),
                      Text(
                        getModeDisplayName(mode),
                        style:
                            AppTextStyles.bodySmall(
                              color: isActive
                                  ? Colors.white
                                  : AppTheme.textColor,
                            ).copyWith(
                              fontSize:
                                  MediaQuery.of(context).size.width * 0.03,
                              fontWeight: isActive
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _increment({
    String? climateEntityId,
    DashboardViewModel? viewModel,
    String? hvacMode,
    double? currentTargetTemp,
    double? targetTempLow,
    double? targetTempHigh,
    double? minTemp,
    double? maxTemp,
  }) {
    if (climateEntityId != null &&
        viewModel != null &&
        hvacMode != null &&
        currentTargetTemp != null) {
      if (hvacMode == 'heat' || hvacMode == 'cool') {
        // For heat or cool mode, update single temperature
        final newTemp = (currentTargetTemp + 1.0).clamp(
          minTemp ?? 45.0,
          maxTemp ?? 95.0,
        );
        _tLog(
          'thermostat:set_temperature (increment single)',
          data: {
            'entityId': climateEntityId,
            'hvacMode': hvacMode,
            'from': currentTargetTemp,
            'to': newTemp,
            'min': minTemp,
            'max': maxTemp,
            'source': 'increment',
          },
        );
        viewModel.callClimateService(climateEntityId, 'set_temperature', {
          'temperature': newTemp,
        });
      } else if (hvacMode == 'heat_cool' &&
          targetTempLow != null &&
          targetTempHigh != null) {
        // For heat_cool mode, increment both low and high by 1 degree
        final newLow = (targetTempLow + 1.0).clamp(
          minTemp ?? 45.0,
          targetTempHigh - 1.0,
        );
        final newHigh = (targetTempHigh + 1.0).clamp(
          newLow + 1.0,
          maxTemp ?? 95.0,
        );
        _tLog(
          'thermostat:set_temperature (increment range)',
          data: {
            'entityId': climateEntityId,
            'hvacMode': hvacMode,
            'from_low': targetTempLow,
            'from_high': targetTempHigh,
            'to_low': newLow,
            'to_high': newHigh,
            'min': minTemp,
            'max': maxTemp,
            'source': 'increment',
          },
        );
        viewModel.callClimateService(climateEntityId, 'set_temperature', {
          'target_temp_low': newLow,
          'target_temp_high': newHigh,
        });
      }
    } else {
      // Fallback to old behavior for other cases
      setState(() {
        if (_activePointer == 'low') {
          _lowTemp = (_lowTemp + 0.5).clamp(10, _highTemp - 0.5);
        } else {
          _highTemp = (_highTemp + 0.5).clamp(_lowTemp + 0.5, 35);
        }
      });
    }
  }

  void _decrement({
    String? climateEntityId,
    DashboardViewModel? viewModel,
    String? hvacMode,
    double? currentTargetTemp,
    double? targetTempLow,
    double? targetTempHigh,
    double? minTemp,
    double? maxTemp,
  }) {
    if (climateEntityId != null &&
        viewModel != null &&
        hvacMode != null &&
        currentTargetTemp != null) {
      if (hvacMode == 'heat' || hvacMode == 'cool') {
        // For heat or cool mode, update single temperature
        final newTemp = (currentTargetTemp - 1.0).clamp(
          minTemp ?? 45.0,
          maxTemp ?? 95.0,
        );
        _tLog(
          'thermostat:set_temperature (decrement single)',
          data: {
            'entityId': climateEntityId,
            'hvacMode': hvacMode,
            'from': currentTargetTemp,
            'to': newTemp,
            'min': minTemp,
            'max': maxTemp,
            'source': 'decrement',
          },
        );
        viewModel.callClimateService(climateEntityId, 'set_temperature', {
          'temperature': newTemp,
        });
      } else if (hvacMode == 'heat_cool' &&
          targetTempLow != null &&
          targetTempHigh != null) {
        // For heat_cool mode, decrement both low and high by 1 degree
        final newHigh = (targetTempHigh - 1.0).clamp(
          targetTempLow + 1.0,
          maxTemp ?? 95.0,
        );
        final newLow = (targetTempLow - 1.0).clamp(
          minTemp ?? 45.0,
          newHigh - 1.0,
        );
        _tLog(
          'thermostat:set_temperature (decrement range)',
          data: {
            'entityId': climateEntityId,
            'hvacMode': hvacMode,
            'from_low': targetTempLow,
            'from_high': targetTempHigh,
            'to_low': newLow,
            'to_high': newHigh,
            'min': minTemp,
            'max': maxTemp,
            'source': 'decrement',
          },
        );
        viewModel.callClimateService(climateEntityId, 'set_temperature', {
          'target_temp_low': newLow,
          'target_temp_high': newHigh,
        });
      }
    } else {
      // Fallback to old behavior for other cases
      setState(() {
        if (_activePointer == 'low') {
          _lowTemp = (_lowTemp - 0.5).clamp(10, _highTemp - 0.5);
        } else {
          _highTemp = (_highTemp - 0.5).clamp(_lowTemp + 0.5, 35);
        }
      });
    }
  }

  Widget _buildCircularThermostatControl([
    Map<String, dynamic>? climateState,
    String? climateEntityId,
    DashboardViewModel? viewModel,
  ]) {
    // Get temperature from climate state or use default
    // Note: Home Assistant climate entities use 'temperature' for target temp
    // and 'current_temperature' for current ambient temp
    // For heat_cool mode, use target_temp_high and target_temp_low instead of temperature
    final attributes =
        climateState?['attributes'] as Map<String, dynamic>? ?? {};
    final currentTemp = attributes['current_temperature']?.toDouble() ?? 22.0;
    final hvacMode = climateState?['state']?.toString().toLowerCase() ?? 'off';
    // hvac_action shows what the system is currently doing (idle, heating, cooling)
    // This is different from hvac_mode which is the user's setting
    final hvacAction =
        attributes['hvac_action']?.toString().toLowerCase() ?? 'idle';
    final isOn = hvacMode != 'off' && hvacMode != 'unavailable';
    final thermostatState = isOn ? 1 : 0;

    // Handle temperature based on HVAC mode
    // For heat_cool mode, use target_temp_high and target_temp_low
    // For other modes, use temperature
    // Use local values if available (during dragging), otherwise use real values
    double targetTemp;
    double? targetTempLow;
    double? targetTempHigh;

    if (hvacMode == 'heat_cool') {
      final realTargetTempHigh = attributes['target_temp_high']?.toDouble();
      final realTargetTempLow = attributes['target_temp_low']?.toDouble();

      // Detect external changes (value changed from web/other source)
      if (_prevRealTargetTempHigh != null &&
          realTargetTempHigh != null &&
          (_prevRealTargetTempHigh! - realTargetTempHigh).abs() > 0.5 &&
          _localTargetTempHigh != null) {
        // Real value changed externally, clear local state (defer to avoid setState during build)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _localTargetTempHigh = null;
            });
          }
        });
      }
      if (_prevRealTargetTempLow != null &&
          realTargetTempLow != null &&
          (_prevRealTargetTempLow! - realTargetTempLow).abs() > 0.5 &&
          _localTargetTempLow != null) {
        // Real value changed externally, clear local state (defer to avoid setState during build)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _localTargetTempLow = null;
            });
          }
        });
      }

      // Update previous values
      _prevRealTargetTempHigh = realTargetTempHigh;
      _prevRealTargetTempLow = realTargetTempLow;

      // Use local values if dragging, otherwise use real values
      // Only use local value if it's significantly different (to avoid showing stale local values)
      if (_localTargetTempHigh != null && realTargetTempHigh != null) {
        final diff = (_localTargetTempHigh! - realTargetTempHigh).abs();
        targetTempHigh = diff > 0.5 ? _localTargetTempHigh : realTargetTempHigh;
      } else {
        targetTempHigh = _localTargetTempHigh ?? realTargetTempHigh;
      }
      if (_localTargetTempLow != null && realTargetTempLow != null) {
        final diff = (_localTargetTempLow! - realTargetTempLow).abs();
        targetTempLow = diff > 0.5 ? _localTargetTempLow : realTargetTempLow;
      } else {
        targetTempLow = _localTargetTempLow ?? realTargetTempLow;
      }
      // Use high temp as primary target for display, or average if both available
      targetTemp = targetTempHigh ?? targetTempLow ?? 24.0;
      if (targetTempHigh != null && targetTempLow != null) {
        targetTemp =
            (targetTempHigh + targetTempLow) / 2; // Average for display
      }
    } else {
      final realTargetTemp = attributes['temperature']?.toDouble() ?? 24.0;

      // Detect external changes (value changed from web/other source)
      if (_prevRealTargetTemp != null &&
          realTargetTemp != null &&
          (_prevRealTargetTemp! - realTargetTemp).abs() > 0.5 &&
          _localTargetTemp != null) {
        // Real value changed externally, clear local state (defer to avoid setState during build)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            setState(() {
              _localTargetTemp = null;
            });
          }
        });
      }

      // Update previous value
      _prevRealTargetTemp = realTargetTemp;

      // Use local value if dragging, otherwise use real value
      // Only use local value if it's significantly different (to avoid showing stale local values)
      if (_localTargetTemp != null && realTargetTemp != null) {
        final diff = (_localTargetTemp! - realTargetTemp).abs();
        targetTemp = diff > 0.5 ? _localTargetTemp! : realTargetTemp;
      } else {
        targetTemp = _localTargetTemp ?? realTargetTemp;
      }
      targetTempLow = null;
      targetTempHigh = null;
    }

    // Get available HVAC modes
    final hvacModes =
        (attributes['hvac_modes'] as List<dynamic>?)
            ?.map((e) => e.toString().toLowerCase())
            .toList() ??
        ['off', 'heat', 'cool', 'heat_cool'];

    // Get min and max temperature from attributes (default to reasonable values if not available)
    final minTemp = attributes['min_temp']?.toDouble() ?? 45.0;
    final maxTemp = attributes['max_temp']?.toDouble() ?? 95.0;

    // Get temperature unit (default to Fahrenheit, but check if available)
    // Home Assistant typically stores unit in entity attributes or uses system default
    final tempUnit = '°F'; // Default to Fahrenheit, can be made configurable

    // Helper function to build temperature text with superscript unit (like registered trademark without circle)
    Widget buildTemperatureText(
      double temperature, {
      required double fontSize,
      required FontWeight fontWeight,
      required Color color,
    }) {
      // Extract the unit letter (F or C) from tempUnit (e.g., "°F" -> "F")
      final unitLetter = tempUnit.length > 1 ? tempUnit.substring(1) : tempUnit;
      final degreeSymbol = tempUnit.length > 1 ? tempUnit.substring(0, 1) : '';

      return RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: TextStyle(
            color: color,
            fontSize: fontSize,
            fontWeight: fontWeight,
          ),
          children: [
            TextSpan(text: '${temperature.toStringAsFixed(0)}'),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Transform.translate(
                offset: Offset(
                  0,
                  -fontSize * 0.1,
                ), // Move up for superscript effect
                child: Text(
                  degreeSymbol,
                  style: TextStyle(
                    fontSize: fontSize * 0.7, // Smaller degree symbol
                    fontWeight: fontWeight,
                    color: color,
                  ),
                ),
              ),
            ),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Transform.translate(
                offset: Offset(
                  0,
                  -fontSize * 0.2,
                ), // Move up for superscript effect (like registered trademark)
                child: Text(
                  unitLetter,
                  style: TextStyle(
                    fontSize: fontSize * 0.35, // Smaller than degree symbol
                    fontWeight: fontWeight,
                    color: color,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: MediaQuery.of(context).size.height * 0.32,
          height: MediaQuery.of(context).size.height * 0.32,
          decoration: BoxDecoration(
            color: thermostatState < 1
                ? getThemoStateDialOFFBGColor()
                : AppTheme.thermostatRadialBGColor,
            shape: BoxShape.circle,
            border: Border.all(
              color: thermostatState < 1
                  ? getThermoStateRadialColor()
                  : AppTheme.thermostatRadialBorderColor,
              width: MediaQuery.of(context).size.width * 0.005,
            ),
          ),
          child: SfRadialGauge(
            axes: <RadialAxis>[
              RadialAxis(
                minimum: minTemp,
                maximum: maxTemp,
                startAngle: 120,
                endAngle: 60,
                showTicks: false,
                showLabels: false,
                radiusFactor: 0.88,
                axisLineStyle: AxisLineStyle(
                  thickness: 5,
                  cornerStyle: CornerStyle.bothFlat,
                  color: thermostatState < 1
                      ? getThemoStateOffColor()
                      : AppTheme.thermostatDialColor,
                ),
                ranges: [
                  // For heat_cool mode, show range from target_temp_low to target_temp_high
                  if (hvacMode == 'heat_cool' &&
                      targetTempLow != null &&
                      targetTempHigh != null) ...[
                    GaugeRange(
                      startValue: minTemp,
                      endValue: targetTempLow!,
                      color: thermostatState < 1
                          ? getThemoStateOffColor()
                          : AppTheme.thermostatLeftSliderColor,
                      startWidth: 12,
                      endWidth: 12,
                    ),
                    GaugeRange(
                      startValue: targetTempHigh!,
                      endValue: maxTemp,
                      color: thermostatState < 1
                          ? getThemoStateOffColor()
                          : AppTheme.thermostatRightSliderColor,
                      startWidth: 12,
                      endWidth: 12,
                    ),
                  ] else if (hvacMode == 'heat') ...[
                    // For heat mode, only show left side gauge (active), right side is hidden
                    GaugeRange(
                      startValue: minTemp,
                      endValue: targetTemp,
                      color: thermostatState < 1
                          ? getThemoStateOffColor()
                          : AppTheme.thermostatLeftSliderColor,
                      startWidth: 12,
                      endWidth: 12,
                    ),
                    // Right side range is hidden (not added to ranges)
                  ] else if (hvacMode == 'cool') ...[
                    // For cool mode, only show right side gauge (active), left side is hidden
                    GaugeRange(
                      startValue: targetTemp,
                      endValue: maxTemp,
                      color: thermostatState < 1
                          ? getThemoStateOffColor()
                          : AppTheme.thermostatRightSliderColor,
                      startWidth: 12,
                      endWidth: 12,
                    ),
                    // Left side range is hidden (not added to ranges)
                  ] else ...[
                    // For off mode or other modes, show both sides grayed out
                    GaugeRange(
                      startValue: minTemp,
                      endValue: currentTemp,
                      color: getThemoStateOffColor(),
                      startWidth: 12,
                      endWidth: 12,
                    ),
                    GaugeRange(
                      startValue: targetTemp,
                      endValue: maxTemp,
                      color: getThemoStateOffColor(),
                      startWidth: 12,
                      endWidth: 12,
                    ),
                  ],
                ],
                pointers: <GaugePointer>[
                  // In "off" state, hide all pointers (no handles) to match web version
                  if (hvacMode != 'off') ...[
                    // Current temperature pointer (non-draggable) - only show when not off
                    MarkerPointer(
                      value: currentTemp,
                      enableDragging: false,
                      markerType: MarkerType.circle,
                      markerWidth: 11,
                      markerHeight: 11,
                      color: thermostatState < 1
                          ? getThemoStateOffColor()
                          : AppTheme.thermostatLeftSliderColor,
                    ),
                    // For heat_cool mode, show both low and high target pointers
                    if (hvacMode == 'heat_cool' &&
                        targetTempLow != null &&
                        targetTempHigh != null) ...[
                      MarkerPointer(
                        value: targetTempLow!,
                        enableDragging: true,
                        markerType: MarkerType.circle,
                        markerWidth: 26,
                        markerHeight: 26,
                        color: thermostatState < 1
                            ? getThemoStateOffColor()
                            : AppTheme.thermostatLeftSliderColor,
                        onValueChanged: (v) {
                          // Update local state only (UI update, no API call)
                          setState(() {
                            _localTargetTempLow = v;
                          });
                        },
                        onValueChangeEnd: (v) {
                          // Send API call only when dragging ends
                          if (climateEntityId != null && viewModel != null) {
                            // Get the current high value (may be local if also being dragged)
                            final currentHigh =
                                _localTargetTempHigh ??
                                attributes['target_temp_high']?.toDouble() ??
                                v + 10;
                            viewModel.callClimateService(
                              climateEntityId!,
                              'set_temperature',
                              {
                                'target_temp_low': v,
                                'target_temp_high': currentHigh,
                              },
                            );
                            // Don't clear local state immediately - let it persist until Home Assistant confirms
                            // The local state will be cleared when the real value matches (within tolerance)
                          }
                        },
                      ),
                      MarkerPointer(
                        value: targetTempHigh!,
                        enableDragging: true,
                        markerType: MarkerType.circle,
                        markerWidth: 26,
                        markerHeight: 26,
                        color: thermostatState < 1
                            ? getThemoStateOffColor()
                            : AppTheme.thermostatRightSliderColor,
                        onValueChanged: (v) {
                          // Update local state only (UI update, no API call)
                          setState(() {
                            _localTargetTempHigh = v;
                          });
                        },
                        onValueChangeEnd: (v) {
                          // Send API call only when dragging ends
                          if (climateEntityId != null && viewModel != null) {
                            // Get the current low value (may be local if also being dragged)
                            final currentLow =
                                _localTargetTempLow ??
                                attributes['target_temp_low']?.toDouble() ??
                                v - 10;
                            viewModel.callClimateService(
                              climateEntityId!,
                              'set_temperature',
                              {
                                'target_temp_low': currentLow,
                                'target_temp_high': v,
                              },
                            );
                            // Don't clear local state immediately - let it persist until Home Assistant confirms
                            // The local state will be cleared when the real value matches (within tolerance)
                          }
                        },
                      ),
                    ] else ...[
                      // For other modes, show single target temp pointer
                      MarkerPointer(
                        value: targetTemp,
                        enableDragging: true,
                        markerType: MarkerType.circle,
                        markerWidth: 26,
                        markerHeight: 26,
                        color: thermostatState < 1
                            ? getThemoStateOffColor()
                            : AppTheme.thermostatRightSliderColor,
                        onValueChanged: (v) {
                          // Update local state only (UI update, no API call)
                          setState(() {
                            _localTargetTemp = v;
                          });
                        },
                        onValueChangeEnd: (v) {
                          // Send API call only when dragging ends
                          if (climateEntityId != null && viewModel != null) {
                            viewModel.callClimateService(
                              climateEntityId!,
                              'set_temperature',
                              {'temperature': v},
                            );
                            // Don't clear local state immediately - let it persist until Home Assistant confirms
                            // The local state will be cleared when the real value matches (within tolerance)
                          }
                        },
                      ),
                    ],
                  ],
                ],
                annotations: [
                  // State 1: OFF mode - Show "Idle" at top, temperature in middle, "OFF" below (matching web)
                  if (hvacMode == 'off') ...[
                    // HVAC action (Idle) at the top
                    GaugeAnnotation(
                      angle: 270,
                      positionFactor: 0.6,
                      widget: Text(
                        hvacAction.toUpperCase(),
                        style: TextStyle(
                          color: thermostatState < 1
                              ? getThemoStateOffColor()
                              : AppTheme.thermostatDialColor,
                          fontSize: MediaQuery.of(context).size.height * 0.024,
                          fontWeight: FontWeight.normal,
                        ),
                      ),
                    ),
                    // Current temperature with thermometer icon in the middle (between IDLE and OFF)
                    GaugeAnnotation(
                      angle: 270,
                      positionFactor: 0.25,
                      widget: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.thermostat,
                            color: thermostatState < 1
                                ? getThemoStateOffColor()
                                : AppTheme.thermostatDialColor,
                            size: MediaQuery.of(context).size.height * 0.022,
                          ),
                          SizedBox(width: 6),
                          buildTemperatureText(
                            currentTemp,
                            fontSize:
                                MediaQuery.of(context).size.height * 0.025,
                            fontWeight: FontWeight.bold,
                            color: thermostatState < 1
                                ? getThemoStateOffColor()
                                : AppTheme.thermostatDialColor,
                          ),
                        ],
                      ),
                    ),
                    // HVAC mode (OFF) below the temperature (moved up to prevent overlap)
                    GaugeAnnotation(
                      angle: 70, // Further left for centering
                      positionFactor: 0.18,
                      widget: Text(
                        'OFF',
                        style: TextStyle(
                          color: thermostatState < 1
                              ? getThemoStateOffColor()
                              : AppTheme.thermostatDialColor,
                          fontSize: MediaQuery.of(context).size.height * 0.052,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ]
                  // State 2 & 3: HEAT or COOL mode - Show action at top, current temp in middle (same position), target temp at bottom
                  else if (hvacMode == 'heat' || hvacMode == 'cool') ...[
                    // HVAC action (Idle, Heating, Cooling) at the top (same position for all modes)
                    GaugeAnnotation(
                      angle: 270,
                      positionFactor: 0.6,
                      widget: Text(
                        hvacAction.toUpperCase(),
                        style: TextStyle(
                          color: thermostatState < 1
                              ? getThemoStateOffColor()
                              : AppTheme.thermostatDialColor,
                          fontSize: MediaQuery.of(context).size.height * 0.024,
                          fontWeight: FontWeight.normal,
                        ),
                      ),
                    ),
                    // Current temperature with thermometer icon in the middle (same position for all modes)
                    GaugeAnnotation(
                      angle: 270,
                      positionFactor: 0.25,
                      widget: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.thermostat,
                            color: thermostatState < 1
                                ? getThemoStateOffColor()
                                : AppTheme.thermostatDialColor,
                            size: MediaQuery.of(context).size.height * 0.022,
                          ),
                          SizedBox(width: 6),
                          buildTemperatureText(
                            currentTemp,
                            fontSize:
                                MediaQuery.of(context).size.height * 0.022,
                            fontWeight: FontWeight.normal,
                            color: thermostatState < 1
                                ? getThemoStateOffColor()
                                : AppTheme.thermostatDialColor,
                          ),
                        ],
                      ),
                    ),
                    // Target temperature (large, prominent) at the bottom (mode-specific detail)
                    GaugeAnnotation(
                      angle: 70, // Further left for centering
                      positionFactor: 0.18,
                      widget: buildTemperatureText(
                        targetTemp,
                        fontSize: MediaQuery.of(context).size.height * 0.055,
                        fontWeight: FontWeight.bold,
                        color: thermostatState < 1
                            ? getThemoStateOffColor()
                            : AppTheme.thermostatDialColor,
                      ),
                    ),
                  ]
                  // State 4: AUTO/HEAT_COOL mode - Show action at top, current temp in middle, target range at bottom (matching off mode)
                  else if (hvacMode == 'heat_cool') ...[
                    // HVAC action (Idle) at the top
                    GaugeAnnotation(
                      angle: 270,
                      positionFactor: 0.6,
                      widget: Text(
                        hvacAction.toUpperCase(),
                        style: TextStyle(
                          color: thermostatState < 1
                              ? getThemoStateOffColor()
                              : AppTheme.thermostatDialColor,
                          fontSize: MediaQuery.of(context).size.height * 0.024,
                          fontWeight: FontWeight.normal,
                        ),
                      ),
                    ),
                    // Current temperature in the middle
                    GaugeAnnotation(
                      angle: 270,
                      positionFactor: 0.25,
                      widget: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.thermostat,
                            color: thermostatState < 1
                                ? getThemoStateOffColor()
                                : AppTheme.thermostatDialColor,
                            size: MediaQuery.of(context).size.height * 0.022,
                          ),
                          SizedBox(width: 6),
                          buildTemperatureText(
                            currentTemp,
                            fontSize:
                                MediaQuery.of(context).size.height * 0.022,
                            fontWeight: FontWeight.normal,
                            color: thermostatState < 1
                                ? getThemoStateOffColor()
                                : AppTheme.thermostatDialColor,
                          ),
                        ],
                      ),
                    ),
                    // Two target temperatures side-by-side at the bottom (for heat_cool range)
                    GaugeAnnotation(
                      angle: 70, // Further left for centering
                      positionFactor: 0.18,
                      widget: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Low target temp
                          buildTemperatureText(
                            targetTempLow ?? currentTemp,
                            fontSize:
                                MediaQuery.of(context).size.height * 0.038,
                            fontWeight: FontWeight.bold,
                            color: thermostatState < 1
                                ? getThemoStateOffColor()
                                : AppTheme.thermostatDialColor,
                          ),
                          SizedBox(width: 12),
                          // High target temp
                          buildTemperatureText(
                            targetTempHigh ?? currentTemp,
                            fontSize:
                                MediaQuery.of(context).size.height * 0.038,
                            fontWeight: FontWeight.bold,
                            color: thermostatState < 1
                                ? getThemoStateOffColor()
                                : AppTheme.thermostatDialColor.withOpacity(0.7),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        // Positioned buttons between gauge and vertical divider (hide in off state)
        if (hvacMode != 'off') ...[
          Positioned(
            bottom:
                MediaQuery.of(context).size.height * 0.013, // Center vertically
            left:
                ((MediaQuery.of(context).size.height /
                        MediaQuery.of(context).size.width) *
                    MediaQuery.of(context).size.width *
                    0.15) -
                MediaQuery.of(context).size.width *
                    0.07, // Left of vertical divider within container
            child: GestureDetector(
              onTap: () {
                _tLog(
                  'thermostat:tap decrement',
                  data: {
                    'entityId': climateEntityId,
                    'hvacMode': hvacMode,
                    'target': targetTemp,
                    'target_low': targetTempLow,
                    'target_high': targetTempHigh,
                  },
                );
                _decrement(
                  climateEntityId: climateEntityId,
                  viewModel: viewModel,
                  hvacMode: hvacMode,
                  currentTargetTemp: targetTemp,
                  targetTempLow: targetTempLow,
                  targetTempHigh: targetTempHigh,
                  minTemp: minTemp,
                  maxTemp: maxTemp,
                );
              },
              child: Center(
                child: Text(
                  '-',
                  style: TextStyle(
                    color: thermostatState < 1
                        ? getThemoStateOffColor()
                        : AppTheme.thermostatDialColor,
                    fontSize: MediaQuery.of(context).size.height * 0.035,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom:
                MediaQuery.of(context).size.height * 0.011, // Center vertically
            left:
                ((MediaQuery.of(context).size.height /
                        MediaQuery.of(context).size.width) *
                    MediaQuery.of(context).size.width *
                    0.15) +
                MediaQuery.of(context).size.width *
                    0.06, // Right of vertical divider within container
            child: GestureDetector(
              onTap: () {
                _tLog(
                  'thermostat:tap increment',
                  data: {
                    'entityId': climateEntityId,
                    'hvacMode': hvacMode,
                    'target': targetTemp,
                    'target_low': targetTempLow,
                    'target_high': targetTempHigh,
                  },
                );
                _increment(
                  climateEntityId: climateEntityId,
                  viewModel: viewModel,
                  hvacMode: hvacMode,
                  currentTargetTemp: targetTemp,
                  targetTempLow: targetTempLow,
                  targetTempHigh: targetTempHigh,
                  minTemp: minTemp,
                  maxTemp: maxTemp,
                );
              },
              child: Center(
                child: Text(
                  '+',
                  style: TextStyle(
                    color: thermostatState < 1
                        ? getThemoStateOffColor()
                        : AppTheme.thermostatDialColor,
                    fontSize: MediaQuery.of(context).size.height * 0.035,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
        // Power button at bottom center (show all the time, styled like web version)
        Positioned(
          bottom: MediaQuery.of(context).size.height * 0.05,
          child: GestureDetector(
            onTap: () {
              if (climateEntityId != null && viewModel != null) {
                if (hvacMode == 'off') {
                  // Turning on - restore last mode or default to heat_cool
                  final modeToRestore = _lastHvacMode ?? 'heat_cool';
                  _tLog(
                    'thermostat:set hvac_mode (power on)',
                    data: {
                      'entityId': climateEntityId,
                      'from': hvacMode,
                      'to': modeToRestore,
                      'source': 'powerButton',
                    },
                  );
                  viewModel.callClimateService(
                    climateEntityId,
                    'set_hvac_mode',
                    {'hvac_mode': modeToRestore},
                  );
                } else {
                  // Turning off - save current mode and set to off
                  _lastHvacMode = hvacMode;
                  _tLog(
                    'thermostat:set hvac_mode (power off)',
                    data: {
                      'entityId': climateEntityId,
                      'from': hvacMode,
                      'to': 'off',
                      'source': 'powerButton',
                    },
                  );
                  viewModel.callClimateService(
                    climateEntityId,
                    'set_hvac_mode',
                    {'hvac_mode': 'off'},
                  );
                }
              }
            },
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: _thermostatState == -1
                    ? AppTheme.thermostatNAElementsColor
                    : AppTheme.textColor.withOpacity(
                        0.2,
                      ), // Darker grey like web version
                shape: BoxShape.circle,
              ),
              child: Center(
                child: SvgPicture.asset(
                  'assets/images/pwoer_light.svg',
                  width: 40,
                  height: 40,
                  colorFilter: ColorFilter.mode(
                    _thermostatState == -1
                        ? AppTheme.thermostatOffColor
                        : AppTheme.textColor.withOpacity(
                            0.8,
                          ), // Dark grey icon like web version
                    BlendMode.srcIn,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // Widget _buildThermostatSection() {
  //   return Consumer<DashboardViewModel>(
  //     builder: (context, viewModel, child) {
  //       // Get first climate device
  //       final climateDevices = viewModel.devices.where((device) {
  //         final deviceId = device['id']?.toString() ?? '';
  //         return viewModel.isClimateDevice(deviceId);
  //       }).toList();

  //       Map<String, dynamic>? climateState;
  //       String? climateEntityId;
  //       if (climateDevices.isNotEmpty) {
  //         final firstClimateDevice = climateDevices.first;
  //         final deviceId = firstClimateDevice['id']?.toString() ?? '';
  //         climateEntityId = viewModel.getFirstClimateEntityId(deviceId);
  //         if (climateEntityId != null) {
  //           climateState = viewModel.getEntityState(climateEntityId);
  //           if (climateState != null) {
  //             final attributes = climateState['attributes'] as Map<String, dynamic>? ?? {};
  //             if (!attributes.containsKey('current_temperature') &&
  //                 !attributes.containsKey('temperature')) {
  //               climateState = null;
  //             }
  //           }
  //         }
  //       }

  //       final attributes = climateState?['attributes'] as Map<String, dynamic>? ?? {};
  //       final hvacMode = climateState?['state']?.toString().toLowerCase() ?? 'off';

  //       // Get temperature values
  //       final realTargetTempLow = attributes['target_temp_low']?.toDouble();
  //       final realTargetTempHigh = attributes['target_temp_high']?.toDouble();

  //       // Use local values if dragging, otherwise use real values
  //       final targetTempLow = _localTargetTempLow ?? realTargetTempLow ?? 70.0;
  //       final targetTempHigh = _localTargetTempHigh ?? realTargetTempHigh ?? 77.0;

  //       // Detect external changes
  //       if (_prevRealTargetTempLow != null &&
  //           realTargetTempLow != null &&
  //           (_prevRealTargetTempLow! - realTargetTempLow).abs() > 0.5 &&
  //           _localTargetTempLow != null) {
  //         WidgetsBinding.instance.addPostFrameCallback((_) {
  //           if (!mounted) return;
  //           setState(() {
  //             _localTargetTempLow = null;
  //           });
  //         });
  //       }
  //       if (_prevRealTargetTempHigh != null &&
  //           realTargetTempHigh != null &&
  //           (_prevRealTargetTempHigh! - realTargetTempHigh).abs() > 0.5 &&
  //           _localTargetTempHigh != null) {
  //         WidgetsBinding.instance.addPostFrameCallback((_) {
  //           if (!mounted) return;
  //           setState(() {
  //             _localTargetTempHigh = null;
  //           });
  //         });
  //       }

  //       _prevRealTargetTempLow = realTargetTempLow;
  //       _prevRealTargetTempHigh = realTargetTempHigh;

  //       final centerCircleSize = ResponsiveUtils.getResponsiveSpacing(context, 200.0);
  //       final gaugeSize = centerCircleSize * 1.6; // Larger container for gauge outside circle

  //       // Gradient colors: LEFT side (heating/low) = BLUE, RIGHT side (cooling/high) = RED
  //       final blueStart = const Color(0xFF4A90E2); // Blue
  //       final blueEnd = const Color(0xFF62B8EE); // Lighter blue-cyan
  //       final redStart = const Color(0xFFE05A5A); // Red
  //       final redEnd = const Color(0xFFFF6B35); // Red-orange

  //       return Container(
  //         padding: EdgeInsets.symmetric(
  //           vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
  //         ),
  //         child: SizedBox(
  //           width: gaugeSize,
  //           height: gaugeSize,
  //           child: Stack(
  //             alignment: Alignment.center,
  //             children: [
  //               // Gradient-based padding/glow around the circle
  //               Container(
  //                 width: gaugeSize,
  //                 height: gaugeSize,
  //                 decoration: BoxDecoration(
  //                   shape: BoxShape.circle,
  //                   gradient: RadialGradient(
  //                     colors: [
  //                       const Color(0xFFEAF7FF).withValues(alpha: 0.6),
  //                       const Color(0xFFEAF7FF).withValues(alpha: 0.2),
  //                       Colors.transparent,
  //                     ],
  //                     stops: const [0.0, 0.7, 1.0],
  //                   ),
  //                 ),
  //               ),
  //               // Gauge positioned outside the central circle
  //               // Using fixed test values: 0-100 range, thumbs at 50
  //               SfRadialGauge(
  //                 axes: <RadialAxis>[
  //                   RadialAxis(
  //                     minimum: 0.0,
  //                     maximum: 100.0,
  //                     startAngle: 120,
  //                     endAngle: 60,
  //                     showTicks: false,
  //                     showLabels: false,
  //                     radiusFactor: 1.0, // Position gauge at outer edge
  //                     axisLineStyle: const AxisLineStyle(
  //                       thickness: 0, // Hide the base axis line
  //                       cornerStyle: CornerStyle.bothCurve,
  //                     ),
  //                     ranges: [
  //                       // BLUE gradient range (heating/low) - LEFT side
  //                       GaugeRange(
  //                         startValue: 0.0,
  //                         endValue: 50.0 * 0.3 + 0.0 * 0.7,
  //                         color: blueStart,
  //                         startWidth: 16,
  //                         endWidth: 16,
  //                       ),
  //                       GaugeRange(
  //                         startValue: 50.0 * 0.3 + 0.0 * 0.7,
  //                         endValue: 50.0 * 0.7 + 0.0 * 0.3,
  //                         color: Color.lerp(blueStart, blueEnd, 0.5)!,
  //                         startWidth: 16,
  //                         endWidth: 16,
  //                       ),
  //                       GaugeRange(
  //                         startValue: 50.0 * 0.7 + 0.0 * 0.3,
  //                         endValue: 50.0,
  //                         color: blueEnd,
  //                         startWidth: 16,
  //                         endWidth: 16,
  //                       ),
  //                       // RED gradient range (cooling/high) - RIGHT side
  //                       GaugeRange(
  //                         startValue: 50.0,
  //                         endValue: 50.0 * 0.7 + 100.0 * 0.3,
  //                         color: redStart,
  //                         startWidth: 16,
  //                         endWidth: 16,
  //                       ),
  //                       GaugeRange(
  //                         startValue: 50.0 * 0.7 + 100.0 * 0.3,
  //                         endValue: 50.0 * 0.3 + 100.0 * 0.7,
  //                         color: Color.lerp(redStart, redEnd, 0.5)!,
  //                         startWidth: 16,
  //                         endWidth: 16,
  //                       ),
  //                       GaugeRange(
  //                         startValue: 50.0 * 0.3 + 100.0 * 0.7,
  //                         endValue: 100.0,
  //                         color: redEnd,
  //                         startWidth: 16,
  //                         endWidth: 16,
  //                       ),
  //                     ],
  //                     pointers: <GaugePointer>[
  //                       // BLUE thumb (heating/low) - LEFT side, draggable, always visible
  //                       MarkerPointer(
  //                         value: 50.0,
  //                         enableDragging: true,
  //                         markerType: MarkerType.circle,
  //                         markerWidth: 40,
  //                         markerHeight: 40,
  //                         color: blueEnd, // Solid BLUE thumb
  //                         onValueChanged: (v) {
  //                           // Update local state only (UI update, no API call) - allow free movement
  //                           setState(() {
  //                             _localTargetTempLow = v;
  //                           });
  //                         },
  //                         onValueChangeEnd: (v) {
  //                           // Send API call only when dragging ends
  //                           if (climateEntityId != null) {
  //                             // Get the current high value (may be local if also being dragged)
  //                             final currentHigh = _localTargetTempHigh ??
  //                                 attributes['target_temp_high']?.toDouble() ??
  //                                 v + 10;
  //                             // Clamp the value before sending
  //                             final clampedValue = v.clamp(0.0, currentHigh - 1.0).toDouble();
  //                             viewModel.callClimateService(
  //                               climateEntityId,
  //                               'set_temperature',
  //                               {
  //                                 'target_temp_low': clampedValue,
  //                                 'target_temp_high': currentHigh,
  //                               },
  //                             );
  //                           }
  //                         },
  //                       ),
  //                       // RED thumb (cooling/high) - RIGHT side, draggable, always visible
  //                       MarkerPointer(
  //                         value: 50.0,
  //                         enableDragging: true,
  //                         markerType: MarkerType.circle,
  //                         markerWidth: 40,
  //                         markerHeight: 40,
  //                         color: redStart, // Solid RED thumb
  //                         onValueChanged: (v) {
  //                           // Update local state only (UI update, no API call) - allow free movement
  //                           setState(() {
  //                             _localTargetTempHigh = v;
  //                           });
  //                         },
  //                         onValueChangeEnd: (v) {
  //                           // Send API call only when dragging ends
  //                           if (climateEntityId != null) {
  //                             // Get the current low value (may be local if also being dragged)
  //                             final currentLow = _localTargetTempLow ??
  //                                 attributes['target_temp_low']?.toDouble() ??
  //                                 v - 10;
  //                             // Clamp the value before sending
  //                             final clampedValue = v.clamp(currentLow + 1.0, 100.0).toDouble();
  //                             viewModel.callClimateService(
  //                               climateEntityId,
  //                               'set_temperature',
  //                               {
  //                                 'target_temp_low': currentLow,
  //                                 'target_temp_high': clampedValue,
  //                               },
  //                             );
  //                           }
  //                         },
  //                       ),
  //                     ],
  //                     annotations: const [],
  //                   ),
  //                 ],
  //               ),
  //               // Central white circle with content (positioned on top)
  //               Container(
  //                 width: centerCircleSize,
  //                 height: centerCircleSize,
  //                 decoration: BoxDecoration(
  //                   color: AppTheme.backgroundWhite,
  //                   shape: BoxShape.circle,
  //                   boxShadow: [
  //                     BoxShadow(
  //                       color: Colors.black.withValues(alpha: 0.05),
  //                       blurRadius: 20,
  //                       offset: const Offset(0, 4),
  //                     ),
  //                   ],
  //                 ),
  //                 child: Column(
  //                   mainAxisAlignment: MainAxisAlignment.center,
  //                   children: [
  //                     // Temperature readings
  //                     Row(
  //                       mainAxisAlignment: MainAxisAlignment.center,
  //                       children: [
  //                         Text(
  //                           '${targetTempLow.toStringAsFixed(0)}°F',
  //                           style: TextStyle(
  //                             fontSize: ResponsiveUtils.getResponsiveFontSize(context, 24),
  //                             fontWeight: FontWeight.w600,
  //                             color: AppTheme.createProfileTitleColor,
  //                             fontFamily: 'Roboto',
  //                           ),
  //                         ),
  //                         SizedBox(
  //                           width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
  //                         ),
  //                         Text(
  //                           '${targetTempHigh.toStringAsFixed(0)}°F',
  //                           style: TextStyle(
  //                             fontSize: ResponsiveUtils.getResponsiveFontSize(context, 24),
  //                             fontWeight: FontWeight.w600,
  //                             color: AppTheme.createProfileTitleColor,
  //                             fontFamily: 'Roboto',
  //                           ),
  //                         ),
  //                       ],
  //                     ),
  //                     SizedBox(
  //                       height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
  //                     ),
  //                     // Mode indicator
  //                     Text(
  //                       hvacMode == 'heat_cool' ? 'Auto' : hvacMode.toUpperCase(),
  //                       style: TextStyle(
  //                         fontSize: ResponsiveUtils.getResponsiveFontSize(context, 14),
  //                         fontWeight: FontWeight.w400,
  //                         color: AppTheme.createProfileHintColor,
  //                         fontFamily: 'Roboto',
  //                       ),
  //                     ),
  //                     SizedBox(
  //                       height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
  //                     ),
  //                     // Control buttons
  //                     Row(
  //                       mainAxisAlignment: MainAxisAlignment.center,
  //                       children: [
  //                         // Minus button (no elevated circle)
  //                         Icon(
  //                           Icons.remove,
  //                           size: ResponsiveUtils.getResponsiveIconSize(context, 24),
  //                           color: AppTheme.createProfileTitleColor,
  //                         ),
  //                         SizedBox(
  //                           width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
  //                         ),
  //                         // Power button (with elevated white circle)
  //                         Container(
  //                           width: ResponsiveUtils.getResponsiveIconSize(context, 40),
  //                           height: ResponsiveUtils.getResponsiveIconSize(context, 40),
  //                           decoration: BoxDecoration(
  //                             color: AppTheme.backgroundWhite,
  //                             shape: BoxShape.circle,
  //                             boxShadow: [
  //                               BoxShadow(
  //                                 color: Colors.black.withValues(alpha: 0.1),
  //                                 blurRadius: 12,
  //                                 offset: const Offset(0, 4),
  //                               ),
  //                             ],
  //                           ),
  //                           child: Icon(
  //                             Icons.power_settings_new,
  //                             size: ResponsiveUtils.getResponsiveIconSize(context, 20),
  //                             color: AppTheme.createProfileTitleColor,
  //                           ),
  //                         ),
  //                         SizedBox(
  //                           width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
  //                         ),
  //                         // Plus button (no elevated circle)
  //                         Icon(
  //                           Icons.add,
  //                           size: ResponsiveUtils.getResponsiveIconSize(context, 24),
  //                           color: AppTheme.createProfileTitleColor,
  //                         ),
  //                       ],
  //                     ),
  //                   ],
  //                 ),
  //               ),
  //             ],
  //           ),
  //         ),
  //       );
  //     },
  //   );
  // }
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
    final radius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s32,
    );
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s20,
        ),
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(radius)),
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
              size: ResponsiveUtils.getResponsiveIconSize(
                context,
                AppSpacing.s24,
              ),
            ),
          ),
          SizedBox(
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s12,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: AppTextStyles.h2(
                    color: AppTheme.createProfileTitleColor,
                  ).copyWith(fontWeight: FontWeight.w800),
                  textAlign: TextAlign.center,
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s4,
                  ),
                ),
                Text(
                  subtitle,
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.createProfileHintColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          SizedBox(
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s36,
            ),
          ),
        ],
      ),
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
          inactiveColor: AppTheme.createProfileHintColor.withValues(
            alpha: 0.25,
          ),
        ),
      ],
    );
  }
}

class _SliderDevicesGrid extends StatelessWidget {
  final List<Map<String, dynamic>> devices;

  const _SliderDevicesGrid({required this.devices});

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: ResponsiveUtils.getResponsiveSpacing(
        context,
        AppSpacing.s16,
      ),
      mainAxisSpacing: ResponsiveUtils.getResponsiveSpacing(
        context,
        AppSpacing.s16,
      ),
      childAspectRatio: 1.55,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: devices
          .map(
            (d) => Container(
              padding: EdgeInsets.all(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
              ),
              decoration: BoxDecoration(
                color: AppTheme.backgroundWhite,
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
                ),
                border: Border.all(
                  color: AppTheme.createProfileHintColor.withValues(alpha: 0.2),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: _MiniSlider(title: AreaDetailScreen._deviceName(d)),
            ),
          )
          .toList(),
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
            style: AppTextStyles.h3(
              color: AppTheme.createProfileTitleColor,
            ).copyWith(fontWeight: FontWeight.w800),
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
            child: Icon(Icons.add, color: AppTheme.splashButtonBackgroundColor),
          ),
        ),
      ],
    );
  }
}

class _ToggleDevicesGrid extends StatelessWidget {
  final List<Map<String, dynamic>> devices;
  final VoidCallback onAdd;

  const _ToggleDevicesGrid({required this.devices, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      ...devices.map(
        (d) => _ToggleDeviceCard(name: AreaDetailScreen._deviceName(d)),
      ),
      _AddCard(onTap: onAdd),
    ];

    return GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: ResponsiveUtils.getResponsiveSpacing(
        context,
        AppSpacing.s8,
      ),
      mainAxisSpacing: ResponsiveUtils.getResponsiveSpacing(
        context,
        AppSpacing.s8,
      ),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: items,
    );
  }
}

class _ToggleDevicesRow extends StatelessWidget {
  final List<Map<String, dynamic>> devices;
  final VoidCallback onAdd;

  const _ToggleDevicesRow({required this.devices, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final gap = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16);

    // For 0–1 items, avoid a tiny 3-column grid; show a simple row instead.
    if (devices.isEmpty) {
      return _AddCard(onTap: onAdd);
    }

    return Row(
      children: [
        Expanded(
          child: _ToggleDeviceCard(
            name: AreaDetailScreen._deviceName(devices.first),
          ),
        ),
        SizedBox(width: gap),
        Expanded(child: _AddCard(onTap: onAdd)),
      ],
    );
  }
}

class _ToggleDeviceCard extends StatelessWidget {
  final String name;
  const _ToggleDeviceCard({required this.name});

  @override
  Widget build(BuildContext context) {
    final radius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s24,
    );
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
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.lightbulb_outline,
            color: AppTheme.createProfileIconColor,
            size: ResponsiveUtils.getResponsiveIconSize(
              context,
              AppSpacing.s28,
            ),
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s4,
            ),
          ),
          Flexible(
            child: Align(
              alignment: Alignment.center,
              child: Text(
                name,
                style: AppTextStyles.bodyWithFontSize(
                  color: AppTheme.createProfileTitleColor,
                  fontSize: 12,
                ),
                // Keep it visually consistent even with system text scaling.
                textScaler: const TextScaler.linear(1.0),
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s4,
            ),
          ),
          Container(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s24,
            ),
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
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.createProfileHintColor,
                  ),
                ),
                SizedBox(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s8,
                  ),
                ),
                Container(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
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
    final radius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s24,
    );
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
            size: ResponsiveUtils.getResponsiveIconSize(
              context,
              AppSpacing.s40,
            ),
            color: AppTheme.splashButtonBackgroundColor,
          ),
        ),
      ),
    );
  }
}

class _ThermostatModesBar extends StatelessWidget {
  final DashboardViewModel viewModel;
  final Map<String, dynamic>? climateState;

  const _ThermostatModesBar({
    required this.viewModel,
    required this.climateState,
  });

  void _tLog(String message, {Map<String, Object?>? data}) {
    if (!kDebugMode) return;
    developer.log(
      data == null ? message : '$message | $data',
      name: 'AreaDetail/Thermostat',
    );
  }

  @override
  Widget build(BuildContext context) {
    // Match BottomNavigationWidget horizontal inset exactly.
    final pad = AppSpacing.s12;

    // Exact layout: 4 equal pills in a rounded container.
    final pillHeight = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s36,
    );
    final pillRadius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );
    final iconSize = ResponsiveUtils.getResponsiveIconSize(
      context,
      AppSpacing.s20,
    );
    final gap = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8);

    // Colors to match the provided design screenshot.
    const selectedBg = Color(0xFF4AAFE4);
    final unselectedBorder = AppTheme.createProfileHintColor.withValues(
      alpha: 0.25,
    );
    final unselectedText = AppTheme.createProfileTitleColor.withValues(
      alpha: 0.7,
    );

    final attributes = climateState?['attributes'] as Map<String, dynamic>? ?? {};
    final hvacMode = climateState?['state']?.toString().toLowerCase() ?? 'off';
    final presetMode = attributes['preset_mode']?.toString().toLowerCase();
    final fanMode = attributes['fan_mode']?.toString().toLowerCase();
    final swingMode = attributes['swing_mode']?.toString().toLowerCase();

    // Highlight pills based on backend state (REST/WebSocket entity updates).
    final isHvacAutoSelected = hvacMode == 'heat_cool' || hvacMode == 'auto';
    final isFanSelected =
        hvacMode == 'fan_only' || (fanMode != null && fanMode != 'off');
    final isEcoSelected = presetMode == 'eco';
    final isSwingSelected =
        swingMode != null && swingMode != 'off' && swingMode != 'unknown';

    _tLog(
      'thermostat:modes selection',
      data: {
        'entity_state': hvacMode,
        'preset_mode': presetMode,
        'fan_mode': fanMode,
        'swing_mode': swingMode,
        'selected': {
          'auto': isHvacAutoSelected,
          'fan': isFanSelected,
          'eco': isEcoSelected,
          'swing_auto': isSwingSelected,
        },
      },
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        pad,
        0,
        pad,
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s4),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
            ),
            topRight: Radius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
            ),
          ),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFBFCFE), Color(0xFFE0EEF8), Color(0xFFFBFCFE)],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
            vertical: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s12,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _ThermostatModePill(
                  height: pillHeight,
                  radius: pillRadius,
                  iconSize: iconSize,
                  svgPath: 'assets/images/mode_auto.svg',
                  label: 'Auto',
                  selected: isHvacAutoSelected,
                  selectedBg: selectedBg,
                  unselectedBorder: unselectedBorder,
                  unselectedText: unselectedText,
                  onTap: () {
                    _tLog('thermostat:tap pill', data: {'pill': 'auto'});
                    viewModel.rotateMode();
                  },
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: _ThermostatModePill(
                  height: pillHeight,
                  radius: pillRadius,
                  iconSize: iconSize,
                  svgPath: 'assets/images/mode_fan.svg',
                  label: 'Fan',
                  selected: isFanSelected,
                  selectedBg: selectedBg,
                  unselectedBorder: unselectedBorder,
                  unselectedText: unselectedText,
                  onTap: () {
                    _tLog('thermostat:tap pill', data: {'pill': 'fan'});
                    viewModel.rotateFanMode();
                  },
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: _ThermostatModePill(
                  height: pillHeight,
                  radius: pillRadius,
                  iconSize: iconSize,
                  svgPath: 'assets/images/opmode_eco.svg',
                  label: 'Eco',
                  selected: isEcoSelected,
                  selectedBg: selectedBg,
                  unselectedBorder: unselectedBorder,
                  unselectedText: unselectedText,
                  onTap: () {
                    _tLog('thermostat:tap pill', data: {'pill': 'eco'});
                    viewModel.rotateOpMode();
                  },
                ),
              ),
              SizedBox(width: gap),
              Expanded(
                child: _ThermostatModePill(
                  height: pillHeight,
                  radius: pillRadius,
                  iconSize: iconSize,
                  svgPath: 'assets/images/swingmode_on.svg',
                  label: 'Auto',
                  selected: isSwingSelected,
                  selectedBg: selectedBg,
                  unselectedBorder: unselectedBorder,
                  unselectedText: unselectedText,
                  onTap: () {
                    _tLog('thermostat:tap pill', data: {'pill': 'swing_auto'});
                    viewModel.rotateSwingMode();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThermostatModePill extends StatelessWidget {
  final double height;
  final double radius;
  final double iconSize;
  final String svgPath;
  final String label;
  final bool selected;
  final Color selectedBg;
  final Color unselectedBorder;
  final Color unselectedText;
  final VoidCallback onTap;

  const _ThermostatModePill({
    required this.height,
    required this.radius,
    required this.iconSize,
    required this.svgPath,
    required this.label,
    required this.selected,
    required this.selectedBg,
    required this.unselectedBorder,
    required this.unselectedText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected ? selectedBg : AppTheme.backgroundWhite;
    final fg = selected ? AppTheme.textWhite : unselectedText;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: selected ? Colors.transparent : unselectedBorder,
          ),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s6,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(
              svgPath,
              width: iconSize,
              height: iconSize,
              colorFilter: ColorFilter.mode(fg, BlendMode.srcIn),
            ),
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s2,
              ),
            ),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: AppTextStyles.bodySmall(
                  color: fg,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

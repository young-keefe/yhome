import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

import '../services/areas_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/dashboard_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';
import 'dashboard_screen.dart';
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
    // Match DashboardScreen naming:
    // - virtual light devices show "Light 1/2/3" from `_light_entity_name`
    // - otherwise prefer user name, then device name
    final isVirtual = device['_is_virtual'] == true;
    final virtualLightName = device['_light_entity_name']?.toString();
    if (isVirtual && virtualLightName != null && virtualLightName.isNotEmpty) {
      return virtualLightName;
    }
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

  bool _isBootstrapping = false;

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

    // Ensure devices + states are loaded/refreshed when entering this screen.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final vm = context.read<DashboardViewModel>();

      // Devices can be empty briefly during initial websocket bootstrap.
      // Refresh once so this screen doesn't render stale/empty states.
      // Always refresh when current area has no devices so we still get thermostat from other areas.
      final currentAreaDevices = vm.getDevicesForArea(widget.areaId);
      setState(() => _isBootstrapping = true);
      try {
        if (vm.devices.isEmpty || currentAreaDevices.isEmpty) {
          await vm.refreshDevices();
        }
        await vm.refreshStates();
      } finally {
        if (mounted) {
          setState(() => _isBootstrapping = false);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5FBFB),
      body: SafeArea(
        child: Consumer<DashboardViewModel>(
          builder: (context, viewModel, child) {
            // Filter out pseudo device like "Sun" (not a real device card).
            final allRawDevices = viewModel.getDevicesForArea(widget.areaId);
            final areaNameLower = widget.areaName.trim().toLowerCase();
            final bypassFilteringForArea =
                areaNameLower == 'kitchen' || areaNameLower == 'office';

            final rawDevices = bypassFilteringForArea
                ? allRawDevices
                : allRawDevices.where((d) {
                    final nameLower = (d['name']?.toString() ?? '').toLowerCase();
                    return nameLower != 'sun';
                  }).toList();

            _tLog(
              'devices:filter (area_detail)',
              data: {
                'areaId': widget.areaId,
                'areaName': widget.areaName,
                'bypassFiltering': bypassFilteringForArea,
                'allRawCount': allRawDevices.length,
                'filteredCount': rawDevices.length,
                'allRawNames': allRawDevices
                    .take(20)
                    .map((d) => d['name']?.toString() ?? 'unknown')
                    .toList(),
                'filteredNames': rawDevices
                    .take(20)
                    .map((d) => d['name']?.toString() ?? 'unknown')
                    .toList(),
              },
            );
            final devices = _expandVirtualLightDevices(viewModel, rawDevices);

            _tLog(
              'devices:list (area_detail)',
              data: {
                'areaId': widget.areaId,
                'areaName': widget.areaName,
                'rawCount': rawDevices.length,
                'expandedCount': devices.length,
                'expanded': devices.take(30).map((d) {
                  final deviceId = d['id']?.toString() ?? '';
                  final key = _deviceKey(d);
                  final entityId = _effectiveEntityId(viewModel, d);
                  final entityState =
                      entityId != null ? viewModel.getEntityState(entityId) : null;
                  final state = entityState != null
                      ? entityState['state']?.toString()
                      : null;
                  return {
                    'key': key,
                    'id': deviceId,
                    'name': AreaDetailScreen._deviceName(d),
                    'area_id': d['area_id'],
                    'is_virtual': d['_is_virtual'] == true,
                    'light_entity_id': d['_light_entity_id'],
                    'entityId': entityId,
                    'state': state,
                  };
                }).toList(),
              },
            );
            final activeCount = _countActiveDevices(viewModel, devices);
            final onAdd = () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const SelectDeviceTypeScreen(),
                ),
              );
            };

            // Thermostat: show only if any area has a climate device (search all areas, not just current).
            String? climateEntityId;
            Map<String, dynamic>? climateState;
            List<Map<String, dynamic>> devicesToSearch = viewModel.devices;
            if (devicesToSearch.isEmpty) {
              final areasService = AreasService();
              final allAreaIds =
                  areasService.areas.map((a) => a.areaId).toList();
              if (allAreaIds.isNotEmpty) {
                final merged = <Map<String, dynamic>>[];
                final seenIds = <String>{};
                for (final areaId in allAreaIds) {
                  for (final d in viewModel.getDevicesForArea(areaId)) {
                    final id = d['id']?.toString() ?? '';
                    if (id.isNotEmpty && seenIds.add(id)) merged.add(d);
                  }
                }
                devicesToSearch = merged;
              }
            }
            final climateDevices = devicesToSearch.where((d) {
              final deviceId = d['id']?.toString() ?? '';
              return deviceId.isNotEmpty && viewModel.isClimateDevice(deviceId);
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
                  final attrs = s['attributes'] as Map<String, dynamic>? ?? {};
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
            final sliderDevices =
                devices.where((d) => _isSliderDevice(viewModel, d)).toList();

            final sliderDeviceKeys = sliderDevices.map(_deviceKey).toSet();

            final toggleDevices = devices.where((d) {
              final deviceId = d['id']?.toString() ?? '';
              if (deviceId.isEmpty) return false;
              if (sliderDeviceKeys.contains(_deviceKey(d))) return false;
              if (viewModel.isClimateDevice(deviceId)) return false;
              return true;
            }).toList();

            // Show thermostat only when we found a climate device in any area.
            final showThermostat =
                climateEntityId != null && climateState != null;

            // When this area has no devices, always show empty-area UI (thermostat + "No devices").
            // When this area has devices, show the main ListView (thermostat + sliders + toggles).
            final showEmptyAreaState = devices.isEmpty;
            final isBusy = _isBootstrapping ||
                viewModel.isLoadingDevices ||
                viewModel.isLoadingStates;

            _tLog(
              'devices:split (area_detail)',
              data: {
                'areaId': widget.areaId,
                'sliderCount': sliderDevices.length,
                'toggleCount': toggleDevices.length,
                'sliderKeys': sliderDevices.take(30).map(_deviceKey).toList(),
                'toggleKeys': toggleDevices.take(30).map(_deviceKey).toList(),
              },
            );

            return Stack(
              children: [
                AbsorbPointer(
                  absorbing: isBusy,
                  child: Column(
                    children: [
                      _Header(
                        title: widget.areaName,
                        subtitle: _activeCountSubtitle(activeCount),
                        onBack: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: !showEmptyAreaState
                            ? ListView(
                                padding:
                                    ResponsiveUtils.getResponsiveHorizontalPadding(
                                  context,
                                ),
                                children: [
                                  SizedBox(
                                    height: ResponsiveUtils.getResponsiveSpacing(
                                      context,
                                      AppSpacing.s8,
                                    ),
                                  ),
                                  if (showThermostat) ...[
                                    _buildThermostatSection(
                                      viewModel: viewModel,
                                      climateState: climateState,
                                      climateEntityId: climateEntityId,
                                    ),
                                    SizedBox(
                                      height: ResponsiveUtils.getResponsiveSpacing(
                                        context,
                                        AppSpacing.s8,
                                      ),
                                    ),
                                  ],
                                  if (sliderDevices.isNotEmpty)
                                    _SliderDevicesGrid(devices: sliderDevices),
                                  SizedBox(
                                    height: ResponsiveUtils.getResponsiveSpacing(
                                      context,
                                      AppSpacing.s8,
                                    ),
                                  ),
                                  _DevicesGridHeader(onAdd: onAdd),
                                  SizedBox(
                                    height: ResponsiveUtils.getResponsiveSpacing(
                                      context,
                                      AppSpacing.s8,
                                    ),
                                  ),
                                  _ToggleDevicesGrid(
                                    devices: toggleDevices,
                                    onAdd: onAdd,
                                    viewModel: viewModel,
                                  ),
                                  SizedBox(
                                    height: ResponsiveUtils.getResponsiveSpacing(
                                      context,
                                      AppSpacing.s8,
                                    ),
                                  ),
                                ],
                              )
                            : _EmptyAreaState(
                                onAdd: onAdd,
                                viewModel: viewModel,
                                buildThermostatSection: (vm, state, eid) =>
                                    _buildThermostatSection(
                                      viewModel: vm,
                                      climateState: state,
                                      climateEntityId: eid,
                                    ),
                              ),
                      ),
                      if (showThermostat)
                        _ThermostatModesBar(
                          viewModel: viewModel,
                          climateState: climateState,
                          climateEntityId: climateEntityId,
                        ),
                      const BottomNavigationWidget(currentIndex: 0),
                    ],
                  ),
                ),
                if (isBusy)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withValues(alpha: 0.08),
                      alignment: Alignment.center,
                      child: Container(
                        padding: EdgeInsets.all(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s16,
                          ),
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundWhite,
                          borderRadius: BorderRadius.circular(
                            ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s16,
                            ),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.10),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const CircularProgressIndicator(),
                      ),
                    ),
                  ),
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
    final entityId = _effectiveEntityId(viewModel, device);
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
      final entityId = _effectiveEntityId(viewModel, d);
      if (entityId == null) continue;
      final state = viewModel.getEntityState(entityId);
      final s = state?['state']?.toString();
      if (s != null && s != 'off' && s != 'unavailable' && s != 'unknown') {
        count++;
      }
    }
    return count;
  }

  String _deviceKey(Map<String, dynamic> device) {
    final lightEntityId = device['_light_entity_id']?.toString();
    if (lightEntityId != null && lightEntityId.isNotEmpty) return lightEntityId;
    return device['id']?.toString() ?? '';
  }

  String? _effectiveEntityId(
    DashboardViewModel viewModel,
    Map<String, dynamic> device,
  ) {
    return _controlEntityIdForDevice(viewModel, device);
  }

  List<Map<String, dynamic>> _expandVirtualLightDevices(
    DashboardViewModel viewModel,
    List<Map<String, dynamic>> devices,
  ) {
    final result = <Map<String, dynamic>>[];

    for (final device in devices) {
      final deviceId = device['id']?.toString() ?? '';
      if (deviceId.isEmpty) continue;

      // Keep climate devices as-is (thermostat section uses them).
      if (viewModel.isClimateDevice(deviceId)) {
        result.add(device);
        continue;
      }

      final exposedEntities = viewModel.getExposedEntitiesForDevice(deviceId);
      final lightEntities = exposedEntities.where((e) {
        final eId = e['entity_id']?.toString() ?? '';
        return eId.startsWith('light.');
      }).toList();

      // If device has multiple light entities, create virtual devices (Light 1/2/3)
      // and do NOT include the parent device card (same as old/new dashboard logic).
      if (lightEntities.length > 1) {
        for (final lightEntity in lightEntities) {
          final lightEntityId = lightEntity['entity_id']?.toString() ?? '';
          if (lightEntityId.isEmpty) continue;
          final lightEntityName =
              lightEntity['name']?.toString() ?? device['name']?.toString() ?? 'Light';

          final virtualDevice = Map<String, dynamic>.from(device);
          virtualDevice['_is_virtual'] = true;
          virtualDevice['_light_entity_id'] = lightEntityId;
          virtualDevice['_light_entity_name'] = lightEntityName;
          virtualDevice['name'] = lightEntityName;
          result.add(virtualDevice);
        }
      } else {
        result.add(device);
      }
    }

    return result;
  }

  String _activeCountSubtitle(int activeCount) {
    if (activeCount == 0) return 'No devices are active now';
    final word = _numberToWords(activeCount);
    final plural = activeCount == 1 ? '' : 's';
    final verb = activeCount == 1 ? 'is' : 'are';
    return '$word device$plural $verb active now';
  }

  String _numberToWords(int n) {
    const ones = <String>[
      'Zero',
      'One',
      'Two',
      'Three',
      'Four',
      'Five',
      'Six',
      'Seven',
      'Eight',
      'Nine',
      'Ten',
      'Eleven',
      'Twelve',
      'Thirteen',
      'Fourteen',
      'Fifteen',
      'Sixteen',
      'Seventeen',
      'Eighteen',
      'Nineteen',
    ];
    const tens = <String>[
      '',
      '',
      'Twenty',
      'Thirty',
      'Forty',
      'Fifty',
      'Sixty',
      'Seventy',
      'Eighty',
      'Ninety',
    ];

    if (n >= 0 && n < ones.length) return ones[n];
    if (n < 100) {
      final t = n ~/ 10;
      final r = n % 10;
      return r == 0 ? tens[t] : '${tens[t]}-${ones[r]}';
    }

    // Fallback for large counts.
    return n.toString();
  }

  Widget _buildThermostatSection({
    required DashboardViewModel viewModel,
    required Map<String, dynamic>? climateState,
    required String? climateEntityId,
  }) {
    if (climateEntityId == null || climateState == null) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: EdgeInsets.only(
        top: MediaQuery.of(context).size.height * 0.00, // 2% margin on top
        left: MediaQuery.of(context).size.width * 0.04, // 2% margin on left
        right: MediaQuery.of(context).size.width * 0.04, // 2% margin on right
      ),
      width: MediaQuery.of(context).size.width * 0.98, // 98% of screen width
      decoration: BoxDecoration(color: Colors.transparent),
      child: Center(
        child: _buildCircularThermostatControl(
          climateState,
          climateEntityId,
          viewModel,
        ),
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
        // For heat_cool mode, increment only the active slider. Red max = blue value; blue min = red value (no cross-over).
        final minT = minTemp ?? 45.0;
        final maxT = maxTemp ?? 95.0;
        if (_activePointer == 'low') {
          final newLow = (targetTempLow + 1.0).clamp(minT, targetTempHigh);
          _tLog(
            'thermostat:set_temperature (increment low)',
            data: {
              'entityId': climateEntityId,
              'from_low': targetTempLow,
              'to_low': newLow,
              'source': 'increment',
            },
          );
          viewModel.callClimateService(climateEntityId, 'set_temperature', {
            'target_temp_low': newLow,
            'target_temp_high': targetTempHigh,
          });
        } else {
          final newHigh = (targetTempHigh + 1.0).clamp(targetTempLow, maxT);
          _tLog(
            'thermostat:set_temperature (increment high)',
            data: {
              'entityId': climateEntityId,
              'from_high': targetTempHigh,
              'to_high': newHigh,
              'source': 'increment',
            },
          );
          viewModel.callClimateService(climateEntityId, 'set_temperature', {
            'target_temp_low': targetTempLow,
            'target_temp_high': newHigh,
          });
        }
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
        // For heat_cool mode, decrement only the active slider. Red max = blue value; blue min = red value (no cross-over).
        final minT = minTemp ?? 45.0;
        final maxT = maxTemp ?? 95.0;
        if (_activePointer == 'low') {
          final newLow = (targetTempLow - 1.0).clamp(minT, targetTempHigh);
          _tLog(
            'thermostat:set_temperature (decrement low)',
            data: {
              'entityId': climateEntityId,
              'from_low': targetTempLow,
              'to_low': newLow,
              'source': 'decrement',
            },
          );
          viewModel.callClimateService(climateEntityId, 'set_temperature', {
            'target_temp_low': newLow,
            'target_temp_high': targetTempHigh,
          });
        } else {
          final newHigh = (targetTempHigh - 1.0).clamp(targetTempLow, maxT);
          _tLog(
            'thermostat:set_temperature (decrement high)',
            data: {
              'entityId': climateEntityId,
              'from_high': targetTempHigh,
              'to_high': newHigh,
              'source': 'decrement',
            },
          );
          viewModel.callClimateService(climateEntityId, 'set_temperature', {
            'target_temp_low': targetTempLow,
            'target_temp_high': newHigh,
          });
        }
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

      // Log backend response when it changes — see if backend returns different values (e.g. other arc moving).
      final backendLowChanged = realTargetTempLow != null &&
          (_prevRealTargetTempLow == null || (realTargetTempLow - _prevRealTargetTempLow!).abs() > 0.01);
      final backendHighChanged = realTargetTempHigh != null &&
          (_prevRealTargetTempHigh == null || (realTargetTempHigh - _prevRealTargetTempHigh!).abs() > 0.01);
      if (backendLowChanged || backendHighChanged) {
        _tLog(
          'thermostat:heat_cool state from backend (changed)',
          data: {
            'target_temp_low': realTargetTempLow,
            'target_temp_high': realTargetTempHigh,
            'prev_low': _prevRealTargetTempLow,
            'prev_high': _prevRealTargetTempHigh,
            'local_low': _localTargetTempLow,
            'local_high': _localTargetTempHigh,
          },
        );
      }

      // Detect external changes (value changed from web/other source)
      if (_prevRealTargetTempHigh != null &&
          realTargetTempHigh != null &&
          (_prevRealTargetTempHigh! - realTargetTempHigh).abs() > 0.5 &&
          _localTargetTempHigh != null) {
        _tLog(
          'thermostat:clearing local HIGH (backend high changed)',
          data: {
            'prev_high': _prevRealTargetTempHigh,
            'backend_high': realTargetTempHigh,
          },
        );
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
        _tLog(
          'thermostat:clearing local LOW (backend low changed)',
          data: {
            'prev_low': _prevRealTargetTempLow,
            'backend_low': realTargetTempLow,
          },
        );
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

    // Get min and max temperature from attributes (default to reasonable values if not available)
    final minTemp = attributes['min_temp']?.toDouble() ?? 45.0;
    final maxTemp = attributes['max_temp']?.toDouble() ?? 95.0;

    // Arc 1 (red/heat): [min1, max1] with max1 = target_temp_low. When changing max1 it must be in [min1, max2].
    // Arc 2 (blue/cool): [min2, max2] with min2 = target_temp_low, max2 = target_temp_high. When changing max2 it must be in [min2, max1] (max1 = device max).
    // When arcs overlap (user drags both together), allow equal setpoints so both display the same value (e.g. 71).
    const minGap = 0.0;
    final serverHigh = attributes['target_temp_high']?.toDouble();
    final serverLow = attributes['target_temp_low']?.toDouble();
    // Red axis: fixed [minTemp, maxTemp] in heat_cool so red arc (64) stays on left and never crosses blue (77).
    final leftAxisMax = maxTemp;
    // Blue axis: [min2, max1] so arc 2 max (blue thumb) is constrained between min2 and device max.
    final rightAxisMin = hvacMode == 'heat_cool'
        ? (_localTargetTempLow != null
            ? (serverLow ?? minTemp).clamp(minTemp, maxTemp).toDouble()
            : (targetTempLow ?? serverLow ?? minTemp).clamp(minTemp, maxTemp).toDouble())
        : minTemp;
    final leftAxisMaxValid = leftAxisMax > minTemp ? leftAxisMax : minTemp + 1.0;
    final rightAxisMinValid = rightAxisMin < maxTemp ? rightAxisMin : maxTemp - 1.0;

    // Desired UI:
    // - Outer gauge arcs (ranges + draggable thumbs) sit OUTSIDE the inner circle shadow.
    // - Inner circle has NO border, with a soft glow (~16px gap) and in-circle controls.

    final circleSize = MediaQuery.of(context).size.height * 0.28;
    // Ensure a visible gap between the inner-circle glow and the outer arcs.
    // gaugeSize is computed from circleSize + (shadow gap + arc thickness + thumb radius) * 2.
    final gapAfterShadow = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );
    const arcThickness = 6.0;
    const thumbDiameter = 18.0;
    final gaugeSize =
        circleSize +
        ((gapAfterShadow + arcThickness + (thumbDiameter / 2)) * 2);

    // Arc base colors (requested)
    const leftArcBase = Color(0xFFCA4C4E);
    const rightArcBase = Color(0xFF308CC5);

    // Arc gradients (start -> end)
    final leftArcGradient = SweepGradient(
      colors: [leftArcBase.withValues(alpha: 0.11), leftArcBase],
      stops: const [0.0, 1.0],
    );
    final rightArcGradient = SweepGradient(
      colors: [rightArcBase.withValues(alpha: 0.1), rightArcBase],
      stops: const [0.0, 1.0],
    );

    // What to show as the center label in the thermostat circle (HVAC only).
    String centerModeLabel() {
      switch (hvacMode) {
        case 'heat_cool':
        case 'auto':
          return 'Auto';
        case 'heat':
          return 'Heat';
        case 'cool':
          return 'Cool';
        case 'off':
          return 'Off';
        default:
          return hvacMode.toUpperCase();
      }
    }

    final entityId = climateEntityId;
    final vm = viewModel;

    void togglePower() {
      if (entityId == null || vm == null) return;
      if (hvacMode == 'off') {
        final modeToRestore = _lastHvacMode ?? 'heat_cool';
        _tLog(
          'thermostat:set hvac_mode (power on)',
          data: {
            'entityId': entityId,
            'from': hvacMode,
            'to': modeToRestore,
            'source': 'powerButton',
          },
        );
        vm.callClimateService(entityId, 'set_hvac_mode', {
          'hvac_mode': modeToRestore,
        });
      } else {
        _lastHvacMode = hvacMode;
        _tLog(
          'thermostat:set hvac_mode (power off)',
          data: {
            'entityId': entityId,
            'from': hvacMode,
            'to': 'off',
            'source': 'powerButton',
          },
        );
        vm.callClimateService(entityId, 'set_hvac_mode', {'hvac_mode': 'off'});
      }
    }

    return SizedBox(
      width: gaugeSize,
      height: gaugeSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer arcs + thumbs
          SfRadialGauge(
            backgroundColor: Colors.transparent,
            axes: <RadialAxis>[
              // Arc 1 (red/heat): left semicircle (West: 90→270 isInversed) so red stays on left, fixed scale so thumb doesn't move when blue changes.
              RadialAxis(
                minimum: minTemp,
                maximum: leftAxisMaxValid,
                startAngle: hvacMode == 'heat_cool' ? 90 : 100,
                endAngle: hvacMode == 'heat_cool' ? 270 : 80,
                isInversed: hvacMode == 'heat_cool',
                showTicks: false,
                showLabels: false,
                radiusFactor: 1.0,
                axisLineStyle: const AxisLineStyle(thickness: 0),
                pointers: <GaugePointer>[
                  if (hvacMode == 'heat_cool' && targetTempLow != null) ...[
                    RangePointer(
                      value: (targetTempLow!.clamp(minTemp, leftAxisMaxValid) as num).toDouble(),
                      width: arcThickness,
                      sizeUnit: GaugeSizeUnit.logicalPixel,
                      color: leftArcBase,
                      gradient: leftArcGradient,
                      cornerStyle: CornerStyle.bothCurve,
                    ),
                    MarkerPointer(
                      value: (targetTempLow!.clamp(minTemp, leftAxisMaxValid) as num).toDouble(),
                      enableDragging: true,
                      markerType: MarkerType.circle,
                      markerWidth: thumbDiameter,
                      markerHeight: thumbDiameter,
                      color: leftArcBase,
                      borderColor: Colors.white,
                      borderWidth: 2,
                      markerOffset: (arcThickness / 2),
                      offsetUnit: GaugeSizeUnit.logicalPixel,
                      onValueChanged: (v) {
                        // Arc 1: max1 must be between min1 and max2 (no overlap).
                        final max2 = _localTargetTempHigh ?? targetTempHigh ?? maxTemp;
                        setState(() => _localTargetTempLow = (v.clamp(minTemp, max2 - minGap) as num).toDouble());
                      },
                      onValueChangeEnd: (v) {
                        if (entityId == null || vm == null) return;
                        final clamped = (v as num).clamp(minTemp, targetTempHigh ?? maxTemp).toDouble();
                        double lowRounded = clamped.roundToDouble();
                        double highRounded =
                            (_localTargetTempHigh ??
                                attributes['target_temp_high']?.toDouble() ??
                                (clamped + 10))
                                .roundToDouble();
                        // When overlapping allow equal; otherwise keep low <= high.
                        if (lowRounded > highRounded) {
                          lowRounded = highRounded;
                        }
                        _tLog(
                          'thermostat:set_temperature (red arc drag end)',
                          data: {
                            'target_temp_low': lowRounded,
                            'target_temp_high': highRounded,
                            'sent_low_only': false,
                          },
                        );
                        vm.callClimateService(entityId, 'set_temperature', {
                          'target_temp_low': lowRounded,
                          'target_temp_high': highRounded,
                        });
                      },
                    ),
                  ] else if (hvacMode == 'heat') ...[
                    RangePointer(
                      value: targetTemp,
                      width: arcThickness,
                      sizeUnit: GaugeSizeUnit.logicalPixel,
                      color: leftArcBase,
                      gradient: leftArcGradient,
                      cornerStyle: CornerStyle.bothCurve,
                    ),
                    MarkerPointer(
                      value: targetTemp,
                      enableDragging: true,
                      markerType: MarkerType.circle,
                      markerWidth: thumbDiameter,
                      markerHeight: thumbDiameter,
                      color: leftArcBase,
                      borderColor: Colors.white,
                      borderWidth: 2,
                      markerOffset: (arcThickness / 2),
                      offsetUnit: GaugeSizeUnit.logicalPixel,
                      onValueChanged: (v) =>
                          setState(() => _localTargetTemp = v),
                      onValueChangeEnd: (v) {
                        if (entityId == null || vm == null) return;
                        vm.callClimateService(entityId, 'set_temperature', {
                          'temperature': v,
                        });
                      },
                    ),
                  ],
                ],
              ),

              // Arc 2 (blue/cool): right semicircle (East: 270→90) so blue stays on right, opposite sweep to red.
              RadialAxis(
                minimum: rightAxisMinValid,
                maximum: maxTemp,
                startAngle: hvacMode == 'heat_cool' ? 270 : 110,
                endAngle: hvacMode == 'heat_cool' ? 90 : 80,
                isInversed: hvacMode == 'heat_cool' ? false : true,
                showTicks: false,
                showLabels: false,
                radiusFactor: 1.0,
                axisLineStyle: const AxisLineStyle(thickness: 0),
                pointers: <GaugePointer>[
                  if (hvacMode == 'heat_cool' && targetTempHigh != null) ...[
                    RangePointer(
                      value: (targetTempHigh!.clamp(rightAxisMinValid, maxTemp) as num).toDouble(),
                      width: arcThickness,
                      sizeUnit: GaugeSizeUnit.logicalPixel,
                      color: rightArcBase,
                      gradient: rightArcGradient,
                      cornerStyle: CornerStyle.bothCurve,
                    ),
                    MarkerPointer(
                      value: (targetTempHigh!.clamp(rightAxisMinValid, maxTemp) as num).toDouble(),
                      enableDragging: true,
                      markerType: MarkerType.circle,
                      markerWidth: thumbDiameter,
                      markerHeight: thumbDiameter,
                      color: rightArcBase,
                      borderColor: Colors.white,
                      borderWidth: 2,
                      markerOffset: (arcThickness / 2),
                      offsetUnit: GaugeSizeUnit.logicalPixel,
                      onValueChanged: (v) {
                        // Arc 2: max2 must be between min2 and max1 (device max); no overlap.
                        final min2 = _localTargetTempLow ?? targetTempLow ?? minTemp;
                        setState(() => _localTargetTempHigh = (v.clamp(min2 + minGap, maxTemp) as num).toDouble());
                      },
                      onValueChangeEnd: (v) {
                        if (entityId == null || vm == null) return;
                        final clamped = (v as num).clamp(targetTempLow ?? minTemp, maxTemp).toDouble();
                        double highRounded = clamped.roundToDouble();
                        double lowRounded =
                            (_localTargetTempLow ??
                                attributes['target_temp_low']?.toDouble() ??
                                (clamped - 10))
                                .roundToDouble();
                        // When overlapping allow equal; otherwise keep high >= low.
                        if (highRounded < lowRounded) {
                          highRounded = lowRounded;
                        }
                        _tLog(
                          'thermostat:set_temperature (blue arc drag end)',
                          data: {
                            'target_temp_low': lowRounded,
                            'target_temp_high': highRounded,
                            'sent_high_only': false,
                          },
                        );
                        vm.callClimateService(entityId, 'set_temperature', {
                          'target_temp_low': lowRounded,
                          'target_temp_high': highRounded,
                        });
                      },
                    ),
                  ] else if (hvacMode == 'cool') ...[
                    RangePointer(
                      value: targetTemp,
                      width: arcThickness,
                      sizeUnit: GaugeSizeUnit.logicalPixel,
                      color: rightArcBase,
                      gradient: rightArcGradient,
                      cornerStyle: CornerStyle.bothCurve,
                    ),
                    MarkerPointer(
                      value: targetTemp,
                      enableDragging: true,
                      markerType: MarkerType.circle,
                      markerWidth: thumbDiameter,
                      markerHeight: thumbDiameter,
                      color: rightArcBase,
                      borderColor: Colors.white,
                      borderWidth: 2,
                      markerOffset: (arcThickness / 2),
                      offsetUnit: GaugeSizeUnit.logicalPixel,
                      onValueChanged: (v) =>
                          setState(() => _localTargetTemp = v),
                      onValueChangeEnd: (v) {
                        if (entityId == null || vm == null) return;
                        vm.callClimateService(entityId, 'set_temperature', {
                          'temperature': v,
                        });
                      },
                    ),
                  ],
                ],
              ),
              // Current temperature as static dot on the arc (heat_cool only).
              if (hvacMode == 'heat_cool') ...[
                RadialAxis(
                  minimum: minTemp,
                  maximum: maxTemp,
                  startAngle: 90,
                  endAngle: 450,
                  showTicks: false,
                  showLabels: false,
                  radiusFactor: 1.0,
                  axisLineStyle: const AxisLineStyle(thickness: 0),
                  pointers: <GaugePointer>[
                    MarkerPointer(
                      value: currentTemp.clamp(minTemp, maxTemp).toDouble(),
                      enableDragging: false,
                      markerType: MarkerType.circle,
                      markerWidth: 10.0,
                      markerHeight: 10.0,
                      color: Colors.black38,
                      borderColor: Colors.white,
                      borderWidth: 1.5,
                      markerOffset: (arcThickness / 2),
                      offsetUnit: GaugeSizeUnit.logicalPixel,
                    ),
                  ],
                ),
              ],
            ],
          ),

          // Inner glow container (gap ~16) + white circle content
          Container(
            width: circleSize,
            height: circleSize,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                // Gradient-like glow: inner (CCE7F1) -> outer (DCF2F6)
                BoxShadow(
                  color: const Color(0xFFCCE7F1).withValues(alpha: 0.95),
                  blurRadius: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                  spreadRadius: 2,
                  offset: const Offset(0, 0),
                ),
                BoxShadow(
                  color: const Color(0xFFDCF2F6).withValues(alpha: 0.85),
                  blurRadius: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s24,
                  ),
                  spreadRadius: 6,
                  offset: const Offset(0, 0),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final s = constraints.maxWidth;
                final pad = s * 0.12;
                final topTempFont = s * 0.08;
                final singleTempFont = s * 0.08;
                final modeFont = s * 0.08;
                final pmFont = s * 0.12;
                final gapH = s * 0.08;
                final gapV1 = s * 0.04;
                final gapV2 = s * 0.07;

                Widget temps() {
                  if (hvacMode == 'heat_cool') {
                    // Left = red (heat setpoint), right = blue (cool setpoint). When arcs overlap, both show same value.
                    final low = targetTempLow ?? currentTemp;
                    final high = targetTempHigh ?? currentTemp;
                    final leftVal = low;
                    final rightVal = (low == high) ? low : high;
                    return SizedBox(
                      width: s - (pad * 2),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            GestureDetector(
                              onTap: () => setState(() => _activePointer = 'low'),
                              child: Text(
                                '${leftVal.toStringAsFixed(0)}°F',
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.visible,
                                style: TextStyle(
                                  fontSize: topTempFont,
                                  fontWeight: _activePointer == 'low'
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: _activePointer == 'low'
                                      ? Colors.black87
                                      : Colors.black54,
                                  decoration: _activePointer == 'low'
                                      ? TextDecoration.underline
                                      : null,
                                ),
                              ),
                            ),
                            SizedBox(width: gapH),
                            GestureDetector(
                              onTap: () => setState(() => _activePointer = 'high'),
                              child: Text(
                                '${rightVal.toStringAsFixed(0)}°F',
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.visible,
                                style: TextStyle(
                                  fontSize: topTempFont,
                                  fontWeight: _activePointer == 'high'
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: _activePointer == 'high'
                                      ? Colors.black87
                                      : Colors.black54,
                                  decoration: _activePointer == 'high'
                                      ? TextDecoration.underline
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${targetTemp.toStringAsFixed(0)}°F',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: singleTempFont,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  );
                }

                return Padding(
                  padding: EdgeInsets.all(pad),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: s - (pad * 2),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            temps(),
                            SizedBox(height: gapV1),
                            Text(
                              centerModeLabel(),
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(
                                fontSize: modeFont,
                                fontWeight: FontWeight.w400,
                                color: Colors.black54,
                              ),
                            ),
                            SizedBox(height: gapV2),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                GestureDetector(
                                  onTap: hvacMode == 'off'
                                      ? null
                                      : () => _decrement(
                                          climateEntityId: climateEntityId,
                                          viewModel: viewModel,
                                          hvacMode: hvacMode,
                                          currentTargetTemp: targetTemp,
                                          targetTempLow: targetTempLow,
                                          targetTempHigh: targetTempHigh,
                                          minTemp: minTemp,
                                          maxTemp: maxTemp,
                                        ),
                                  child: Text(
                                    '−',
                                    style: TextStyle(
                                      fontSize: pmFont,
                                      fontWeight: FontWeight.w600,
                                      color: hvacMode == 'off'
                                          ? Colors.black26
                                          : Colors.black87,
                                    ),
                                  ),
                                ),
                                SizedBox(width: gapH),
                                // Current temperature (Off is available in the mode buttons below)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${currentTemp.toStringAsFixed(0)}°',
                                    maxLines: 1,
                                    softWrap: false,
                                    style: TextStyle(
                                      fontSize: pmFont,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black54,
                                    ),
                                  ),
                                ),
                                SizedBox(width: gapH),
                                GestureDetector(
                                  onTap: hvacMode == 'off'
                                      ? null
                                      : () => _increment(
                                          climateEntityId: climateEntityId,
                                          viewModel: viewModel,
                                          hvacMode: hvacMode,
                                          currentTargetTemp: targetTemp,
                                          targetTempLow: targetTempLow,
                                          targetTempHigh: targetTempHigh,
                                          minTemp: minTemp,
                                          maxTemp: maxTemp,
                                        ),
                                  child: Text(
                                    '+',
                                    style: TextStyle(
                                      fontSize: pmFont,
                                      fontWeight: FontWeight.w600,
                                      color: hvacMode == 'off'
                                          ? Colors.black26
                                          : Colors.black87,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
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
            color: const Color(0xFFE2F0F9).withValues(alpha: 0.9),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: const Color(0xFFE2F0F9).withValues(alpha: 0.55),
            blurRadius: 56,
            spreadRadius: 6,
            offset: const Offset(0, 18),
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
                GestureDetector(
                  onDoubleTap: () {
                    // Testing shortcut: double-tap title -> old DashboardScreen.
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const DashboardScreen(),
                      ),
                    );
                  },
                  child: Text(
                    title,
                    style: AppTextStyles.h5(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(fontWeight: FontWeight.w800),
                    textAlign: TextAlign.center,
                  ),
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
                    color: const Color(0xFFE2F0F9).withValues(alpha: 0.9),
                    blurRadius: 24,
                    spreadRadius: 0,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: const Color(0xFFE2F0F9).withValues(alpha: 0.5),
                    blurRadius: 50,
                    spreadRadius: 6,
                    offset: const Offset(0, 18),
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
            style: AppTextStyles.h5(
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
  final DashboardViewModel viewModel;

  const _ToggleDevicesGrid({
    required this.devices,
    required this.onAdd,
    required this.viewModel,
  });

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      ...devices.map(
        (d) => _ToggleDeviceCard(
          key: ValueKey(d['_light_entity_id']?.toString() ?? d['id']?.toString()),
          device: d,
          viewModel: viewModel,
        ),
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

class _ToggleDeviceCard extends StatefulWidget {
  final Map<String, dynamic> device;
  final DashboardViewModel viewModel;
  const _ToggleDeviceCard({
    super.key,
    required this.device,
    required this.viewModel,
  });

  @override
  State<_ToggleDeviceCard> createState() => _ToggleDeviceCardState();
}

class _ToggleDeviceCardState extends State<_ToggleDeviceCard> {
  bool _isBusy = false;

  @override
  Widget build(BuildContext context) {
    final radius = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s24,
    );
    final device = widget.device;
    final viewModel = widget.viewModel;
    final name = AreaDetailScreen._deviceName(device);
    final controlEntityId = _controlEntityIdForDevice(viewModel, device);
    final displayEntityId = _displayEntityIdForDevice(viewModel, device);

    final entityState = displayEntityId != null
        ? viewModel.getEntityState(displayEntityId)
        : null;
    final state = entityState?['state']?.toString();

    final domain = displayEntityId?.split('.').first;

    // Toggle UI:
    // - light/switch: on/off
    // - lock: locked/unlocked
    final isOnOffDomain = domain == 'light' || domain == 'switch';
    final isLockDomain = domain == 'lock';
    final showTogglePill = isOnOffDomain || isLockDomain;

    final isOn = state == 'on';
    final isLocked = state == 'locked';

    final hasToggleState = (state == 'on' || state == 'off') ||
        (state == 'locked' || state == 'unlocked');
    final hideNonToggleStatus =
        state == null || state.isEmpty || state == 'unavailable' || state == 'unknown';

    final statusText = () {
      if (isOnOffDomain) return isOn ? 'On' : 'Off';
      if (isLockDomain) return isLocked ? 'locked' : 'unlocked';
      // Hide "unavailable/unknown/--" for non-toggle devices.
      if (hideNonToggleStatus) return '';
      return state;
    }();

    final icon = () {
      if (domain == 'camera') return Icons.videocam_outlined;
      if (domain == 'binary_sensor' || domain == 'sensor') return Icons.sensors;
      if (domain == 'lock') return Icons.lock_outline;
      return Icons.lightbulb_outline;
    }();

    Future<void> handleTap() async {
      if (!showTogglePill) return;
      if (controlEntityId == null) return;
      if (_isBusy) return;
      setState(() => _isBusy = true);
      if (domain == 'light') {
        await viewModel.callLightService(
          controlEntityId,
          isOn ? 'turn_off' : 'turn_on',
        );
      } else if (domain == 'switch') {
        await viewModel.callSwitchService(
          controlEntityId,
          isOn ? 'turn_off' : 'turn_on',
        );
      } else if (domain == 'lock') {
        await viewModel.callLockService(
          controlEntityId,
          isLocked ? 'unlock' : 'lock',
        );
      }

      // Ensure we show the latest state immediately after service completes.
      await viewModel.refreshStates();

      if (!mounted) return;
      setState(() => _isBusy = false);
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: (showTogglePill && !_isBusy) ? handleTap : null,
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFE2F0F9).withValues(alpha: 0.9),
                blurRadius: 24,
                spreadRadius: 0,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: const Color(0xFFE2F0F9).withValues(alpha: 0.5),
                blurRadius: 50,
                spreadRadius: 6,
                offset: const Offset(0, 18),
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
                icon,
                color: AppTheme.createProfileIconColor,
                size: ResponsiveUtils.getResponsiveIconSize(
                  context,
                  AppSpacing.s28,
                ),
              ),
              // Reduced spacing between icon and text.
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s2,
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
                  AppSpacing.s8,
                ),
              ),
              // Full-width switch/status (no positioned layout).
              if (showTogglePill)
                (hasToggleState
                    ? Padding(
                        padding: const EdgeInsets.only(right: 5),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FractionallySizedBox(
                            // For locks: full width; for lights/switches: keep compact.
                            widthFactor: isLockDomain ? 1.0 : 0.7,
                            alignment: Alignment.centerRight,
                            child: isLockDomain
                                ? _LockUnlockPill(
                                    isLocked: isLocked,
                                    isLoading: _isBusy,
                                    height: ResponsiveUtils.getResponsiveSpacing(
                                      context,
                                      AppSpacing.s28,
                                    ),
                                  )
                                : _OnOffSwitchPill(
                                    isOn: isOn,
                                    isLoading: _isBusy,
                                    height: ResponsiveUtils.getResponsiveSpacing(
                                      context,
                                      AppSpacing.s28,
                                    ),
                                  ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink())
              else
                (statusText.isEmpty
                    ? const SizedBox.shrink()
                    : Align(
                        alignment: Alignment.center,
                        child: Text(
                          statusText,
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.createProfileHintColor
                                .withValues(alpha: 0.8),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          textAlign: TextAlign.center,
                        ),
                      )),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnOffSwitchPill extends StatelessWidget {
  final bool isOn;
  final bool isLoading;
  final double height;
  const _OnOffSwitchPill({
    required this.isOn,
    required this.height,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final padding = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s4);
    final radius = height / 2;

    final bg = const Color(0xFFEFF4F4);
    final onColor = AppTheme.splashButtonBackgroundColor;
    final offColor = const Color(0xFFFF3B30);
    final knobColor = isOn ? onColor : offColor;
    final textColor = AppTheme.createProfileTitleColor.withValues(alpha: 0.7);
    final baseGap = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s6);

    return Container(
      width: double.infinity,
      height: height,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableW = constraints.maxWidth;
          // Ensure the knob never steals the full width when the pill is narrow.
          final knobSize = (height - (padding * 2))
              .clamp(0.0, (availableW * 0.42).clamp(0.0, height));
          final gap = (availableW * 0.06).clamp(2.0, baseGap);

          final knob = Container(
            width: knobSize,
            height: knobSize,
            decoration: BoxDecoration(color: knobColor, shape: BoxShape.circle),
            child: isLoading
                ? Padding(
                    padding: EdgeInsets.all((knobSize * 0.22).clamp(2.0, 6.0)),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppTheme.backgroundWhite),
                    ),
                  )
                : null,
          );

          Widget label(String text, {TextAlign align = TextAlign.left}) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: gap),
              child: Align(
                alignment:
                    align == TextAlign.right ? Alignment.centerRight : Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: AppTextStyles.bodySmall(color: textColor),
                    maxLines: 1,
                    softWrap: false,
                    textAlign: align,
                  ),
                ),
              ),
            );
          }

          return Row(
            children: isOn
                ? [
                    Expanded(child: label('On')),
                    knob,
                  ]
                : [
                    knob,
                    Expanded(child: label('Off', align: TextAlign.right)),
                  ],
          );
        },
      ),
    );
  }
}

class _LockUnlockPill extends StatelessWidget {
  final bool isLocked;
  final bool isLoading;
  final double height;
  const _LockUnlockPill({
    required this.isLocked,
    required this.height,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final padding = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s4);
    final radius = height / 2;

    final bg = const Color(0xFFEFF4F4);
    final lockedColor = AppTheme.splashButtonBackgroundColor;
    final unlockedColor = AppTheme.createProfileHintColor.withValues(alpha: 0.7);
    final knobColor = isLocked ? lockedColor : unlockedColor;
    final textColor = AppTheme.createProfileTitleColor.withValues(alpha: 0.7);
    final baseGap = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s6);

    return Container(
      width: double.infinity,
      height: height,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableW = constraints.maxWidth;
          final knobSize = (height - (padding * 2))
              .clamp(0.0, (availableW * 0.38).clamp(0.0, height));
          final gap = (availableW * 0.05).clamp(2.0, baseGap);

          final knob = Container(
            width: knobSize,
            height: knobSize,
            decoration: BoxDecoration(color: knobColor, shape: BoxShape.circle),
            child: isLoading
                ? Padding(
                    padding: EdgeInsets.all((knobSize * 0.22).clamp(2.0, 6.0)),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(AppTheme.backgroundWhite),
                    ),
                  )
                : null,
          );

          Widget label(String text, {TextAlign align = TextAlign.left}) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: gap),
              child: Align(
                alignment: align == TextAlign.right
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    text,
                    style: AppTextStyles.bodySmall(color: textColor),
                    maxLines: 1,
                    softWrap: false,
                    textAlign: align,
                  ),
                ),
              ),
            );
          }

          // Locked: label left, knob right. Unlocked: knob left, label right.
          return Row(
            children: isLocked
                ? [
                    Expanded(child: label('Locked')),
                    knob,
                  ]
                : [
                    knob,
                    Expanded(child: label('Unlocked', align: TextAlign.right)),
                  ],
          );
        },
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
              color: const Color(0xFFE2F0F9).withValues(alpha: 0.9),
              blurRadius: 24,
              spreadRadius: 0,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: const Color(0xFFE2F0F9).withValues(alpha: 0.5),
              blurRadius: 50,
              spreadRadius: 6,
              offset: const Offset(0, 18),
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

class _EmptyAreaState extends StatelessWidget {
  final VoidCallback onAdd;
  final DashboardViewModel viewModel;
  final Widget Function(
    DashboardViewModel viewModel,
    Map<String, dynamic>? climateState,
    String? climateEntityId,
  ) buildThermostatSection;

  const _EmptyAreaState({
    required this.onAdd,
    required this.viewModel,
    required this.buildThermostatSection,
  });

  @override
  Widget build(BuildContext context) {
    // Show thermostat only if any area has a climate device (search all areas).
    String? climateEntityId;
    Map<String, dynamic>? climateState;
    List<Map<String, dynamic>> devicesToSearch = viewModel.devices;
    if (devicesToSearch.isEmpty) {
      final areasService = AreasService();
      final allAreaIds = areasService.areas.map((a) => a.areaId).toList();
      if (allAreaIds.isNotEmpty) {
        // Build list by merging getDevicesForArea(areaId) so we don't rely on
        // getDevicesForAreas cache (which only has previously queried areas).
        final merged = <Map<String, dynamic>>[];
        final seenIds = <String>{};
        for (final areaId in allAreaIds) {
          for (final d in viewModel.getDevicesForArea(areaId)) {
            final id = d['id']?.toString() ?? '';
            if (id.isNotEmpty && seenIds.add(id)) merged.add(d);
          }
        }
        devicesToSearch = merged;
      }
    }
    final climateDevices = devicesToSearch.where((d) {
      final deviceId = d['id']?.toString() ?? '';
      return deviceId.isNotEmpty && viewModel.isClimateDevice(deviceId);
    }).toList();
    if (climateDevices.isNotEmpty) {
      final deviceId = climateDevices.first['id']?.toString() ?? '';
      climateEntityId = viewModel.getFirstClimateEntityId(deviceId);
      if (climateEntityId != null) {
        final s = viewModel.getEntityState(climateEntityId);
        if (s != null) {
          final attrs = s['attributes'] as Map<String, dynamic>? ?? {};
          if (attrs.containsKey('current_temperature') ||
              attrs.containsKey('temperature')) {
            climateState = s;
          }
        }
      }
    }

    final pad = ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24);
    final iconSize = ResponsiveUtils.getResponsiveIconSize(
      context,
      AppSpacing.s56,
    );

    final emptyContent = Center(
      child: Padding(
        padding: EdgeInsets.all(pad),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: iconSize + AppSpacing.s32,
              height: iconSize + AppSpacing.s32,
              decoration: BoxDecoration(
                color: AppTheme.backgroundWhite,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFE2F0F9).withValues(alpha: 0.9),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Icon(
                Icons.devices_other,
                size: iconSize,
                color: AppTheme.splashButtonBackgroundColor,
              ),
            ),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16)),
            Text(
              'No devices yet',
              textAlign: TextAlign.center,
              style: AppTextStyles.h5(
                color: AppTheme.createProfileTitleColor,
              ).copyWith(fontWeight: FontWeight.w800),
            ),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
            Text(
              'Add a device to start controlling your home from this room.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySmall(
                color: AppTheme.createProfileHintColor,
              ),
            ),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20)),
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(context, 220),
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s48),
              child: ElevatedButton(
                onPressed: onAdd,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.splashButtonBackgroundColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
                    ),
                  ),
                  elevation: 0,
                ),
                child: const Text('Add device'),
              ),
            ),
          ],
        ),
      ),
    );

    if (climateEntityId != null && climateState != null) {
      return SingleChildScrollView(
        padding: ResponsiveUtils.getResponsiveHorizontalPadding(context),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
            buildThermostatSection(viewModel, climateState, climateEntityId),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8)),
            _ThermostatModesBar(
              viewModel: viewModel,
              climateState: climateState,
              climateEntityId: climateEntityId,
            ),
            SizedBox(height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16)),
            emptyContent,
          ],
        ),
      );
    }

    return emptyContent;
  }
}

String? _controlEntityIdForDevice(
  DashboardViewModel viewModel,
  Map<String, dynamic> device,
) {
  // Virtual light devices: use the attached light entity id directly.
  final lightEntityId = device['_light_entity_id']?.toString();
  if (lightEntityId != null && lightEntityId.isNotEmpty) {
    return lightEntityId;
  }

  final deviceId = device['id']?.toString() ?? '';
  if (deviceId.isEmpty) return null;

  // Climate devices: show the first climate entity (thermostat section uses this too).
  if (viewModel.isClimateDevice(deviceId)) {
    final climateId = viewModel.getFirstClimateEntityId(deviceId);
    if (climateId != null && climateId.isNotEmpty) return climateId;
  }

  // Prefer exposed controllable entities.
  final exposedEntities = viewModel.getExposedEntitiesForDevice(deviceId);
  for (final entity in exposedEntities) {
    final entityId = entity['entity_id']?.toString();
    if (entityId == null) continue;
    if (entityId.startsWith('switch.') ||
        entityId.startsWith('light.') ||
        entityId.startsWith('lock.') ||
        entityId.startsWith('climate.')) {
      return entityId;
    }
  }

  // Fallback: use primaryEntityId only if it's a known domain.
  final primaryEntityId = viewModel.getPrimaryEntityId(deviceId);
  if (primaryEntityId != null &&
      (primaryEntityId.startsWith('switch.') ||
          primaryEntityId.startsWith('light.') ||
          primaryEntityId.startsWith('lock.') ||
          primaryEntityId.startsWith('climate.'))) {
    return primaryEntityId;
  }

  return null;
}

String? _displayEntityIdForDevice(
  DashboardViewModel viewModel,
  Map<String, dynamic> device,
) {
  final control = _controlEntityIdForDevice(viewModel, device);
  if (control != null) return control;

  final deviceId = device['id']?.toString() ?? '';
  if (deviceId.isEmpty) return null;

  final exposed = viewModel.getExposedEntitiesForDevice(deviceId);
  if (exposed.isEmpty) return null;

  const preferredPrefixes = <String>[
    'binary_sensor.',
    'sensor.',
    'camera.',
    'siren.',
    'select.',
    'media_player.',
    'button.',
  ];

  for (final prefix in preferredPrefixes) {
    for (final e in exposed) {
      final eId = e['entity_id']?.toString();
      if (eId != null && eId.startsWith(prefix)) return eId;
    }
  }

  return exposed.first['entity_id']?.toString();
}

class _ThermostatModesBar extends StatefulWidget {
  final DashboardViewModel viewModel;
  final Map<String, dynamic>? climateState;
  final String? climateEntityId;

  const _ThermostatModesBar({
    required this.viewModel,
    required this.climateState,
    required this.climateEntityId,
  });

  @override
  State<_ThermostatModesBar> createState() => _ThermostatModesBarState();
}

class _PendingModeChange {
  final String pill;
  final String? expectedHvacMode;
  final DateTime startedAt;

  const _PendingModeChange({
    required this.pill,
    required this.startedAt,
    this.expectedHvacMode,
  });
}

class _ThermostatModesBarState extends State<_ThermostatModesBar> {
  _PendingModeChange? _pending;

  void _tLog(String message, {Map<String, Object?>? data}) {
    if (!kDebugMode) return;
    developer.log(
      data == null ? message : '$message | $data',
      name: 'AreaDetail/Thermostat',
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final climateState = widget.climateState;
    final climateEntityId = widget.climateEntityId;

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
    final hvacModeRaw = climateState?['state']?.toString().toLowerCase() ?? 'off';

    final hvacModesRaw = (attributes['hvac_modes'] as List<dynamic>?)
            ?.map((e) => e.toString().toLowerCase())
            .toList() ??
        const <String>['off', 'heat', 'cool', 'heat_cool'];

    bool isAutoLike(String mode) => mode == 'heat_cool' || mode == 'auto';

    // Prefer heat_cool for "Auto" if available; fall back to "auto".
    final autoModeValue =
        hvacModesRaw.contains('heat_cool') ? 'heat_cool' : 'auto';

    // Display exactly like old dashboard: Off / Heat / Cool / Auto (but only if supported).
    final preferredOrder = <String>['off', 'heat', 'cool', autoModeValue];
    final supported = <String>[
      for (final m in preferredOrder)
        if (hvacModesRaw.contains(m)) m,
    ];

    // Backend-selected mode (normalized to our displayed options).
    String backendSelectedMode() {
      if (hvacModeRaw == 'off') return 'off';
      if (hvacModeRaw == 'heat') return 'heat';
      if (hvacModeRaw == 'cool') return 'cool';
      if (isAutoLike(hvacModeRaw)) return autoModeValue;
      // Fallback to off if unsupported.
      return supported.contains('off') ? 'off' : (supported.isNotEmpty ? supported.first : 'off');
    }

    final backendSelected = backendSelectedMode();
    final selectedMode = _pending?.expectedHvacMode ?? backendSelected;
    final isBusy = _pending != null;

    bool pendingSatisfiedLocal() {
      final p = _pending;
      if (p == null) return true;
      bool ok = true;
      if (p.expectedHvacMode != null) {
        final expected = p.expectedHvacMode!;
        ok = ok && (hvacModeRaw == expected ||
            (isAutoLike(hvacModeRaw) && isAutoLike(expected)));
      }
      return ok;
    }

    if (_pending != null) {
      final elapsed = DateTime.now().difference(_pending!.startedAt);
      final done = pendingSatisfiedLocal();
      final timedOut = elapsed > const Duration(seconds: 8);
      if (done || timedOut) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          if (_pending == null) return;
          _tLog(
            done
                ? 'thermostat:pending resolved'
                : 'thermostat:pending timeout (clearing)',
            data: {
              'pendingPill': _pending!.pill,
              'expected': {
                'hvacMode': _pending!.expectedHvacMode,
              },
              'actual': {
                'hvacMode': hvacModeRaw,
              },
              'elapsedMs': elapsed.inMilliseconds,
            },
          );
          setState(() => _pending = null);
        });
      }
    }

    _tLog(
      'thermostat:modes selection',
      data: {
        'entityId': climateEntityId,
        'entity_state': hvacModeRaw,
        'hvac_modes': hvacModesRaw,
        'supported_displayed': supported,
        'selected': selectedMode,
        if (_pending != null)
          'pending': {
            'pill': _pending!.pill,
            'expected': {
              'hvacMode': _pending!.expectedHvacMode,
            },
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
          color: const Color(0xFFF5FBFB),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFE2F0F9).withValues(alpha: 0.9),
              blurRadius: 28,
              spreadRadius: 0,
              offset: const Offset(0, 10),
            ),
            BoxShadow(
              color: const Color(0xFFE2F0F9).withValues(alpha: 0.55),
              blurRadius: 60,
              spreadRadius: 6,
              offset: const Offset(0, 18),
            ),
          ],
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
              for (int i = 0; i < supported.length; i++) ...[
                Expanded(
                  child: _ThermostatModePill(
                    height: pillHeight,
                    radius: pillRadius,
                    iconSize: iconSize,
                    svgPath: () {
                      switch (supported[i]) {
                        case 'off':
                          return 'assets/images/pwoer_light.svg';
                        case 'heat':
                          return 'assets/images/mode_heat.svg';
                        case 'cool':
                          return 'assets/images/mode_ac.svg';
                        case 'heat_cool':
                        case 'auto':
                        default:
                          return 'assets/images/mode_heat_cool.svg';
                      }
                    }(),
                    label: () {
                      switch (supported[i]) {
                        case 'off':
                          return 'Off';
                        case 'heat':
                          return 'Heat';
                        case 'cool':
                          return 'Cool';
                        case 'heat_cool':
                        case 'auto':
                        default:
                          return 'Auto';
                      }
                    }(),
                    selected: selectedMode == supported[i] ||
                        (isAutoLike(selectedMode) && isAutoLike(supported[i])),
                    isLoading: _pending?.pill == supported[i],
                    enabled: !isBusy,
                    selectedBg: selectedBg,
                    unselectedBorder: unselectedBorder,
                    unselectedText: unselectedText,
                    onTap: () {
                      final entityId = climateEntityId;
                      if (_pending != null) {
                        _tLog(
                          'thermostat:tap pill blocked (pending)',
                          data: {'pill': supported[i], 'pending': _pending!.pill},
                        );
                        return;
                      }
                      if (entityId == null) return;

                      final modeToSet = supported[i];
                      _tLog(
                        'thermostat:tap hvac pill',
                        data: {
                          'entityId': entityId,
                          'from': hvacModeRaw,
                          'to': modeToSet,
                          'hvac_modes': hvacModesRaw,
                        },
                      );

                      setState(() {
                        _pending = _PendingModeChange(
                          pill: modeToSet,
                          startedAt: DateTime.now(),
                          expectedHvacMode: modeToSet,
                        );
                      });

                      () async {
                        final ok = await viewModel.callClimateService(
                          entityId,
                          'set_hvac_mode',
                          {'hvac_mode': modeToSet},
                        );
                        _tLog(
                          'thermostat:service result',
                          data: {
                            'pill': modeToSet,
                            'service': 'set_hvac_mode',
                            'ok': ok,
                            'hvac_mode': modeToSet,
                          },
                        );
                        if (!ok && mounted) {
                          setState(() => _pending = null);
                        }
                      }();
                    },
                  ),
                ),
                if (i != supported.length - 1) SizedBox(width: gap),
              ],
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
  final bool isLoading;
  final bool enabled;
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
    this.isLoading = false,
    this.enabled = true,
    required this.selectedBg,
    required this.unselectedBorder,
    required this.unselectedText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected ? selectedBg : AppTheme.backgroundWhite;
    final fg = selected ? AppTheme.textWhite : unselectedText;

    return Opacity(
      opacity: enabled ? 1.0 : 0.6,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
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
            if (isLoading)
              SizedBox(
                width: iconSize,
                height: iconSize,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(fg),
                ),
              )
            else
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
      ),
    );
  }
}

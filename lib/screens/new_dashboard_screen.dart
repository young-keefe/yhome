import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';

import '../services/areas_service.dart';
import '../services/home_assistant_websocket.dart';
import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/dashboard_viewmodel.dart';
import '../viewmodels/login_viewmodel.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/bottom_navigation_widget.dart';
import '../widgets/device_capabilities_dialog.dart';
import '../widgets/light_control_widget.dart';
import '../widgets/slider_widgets.dart';
import 'area_detail_screen.dart';
import 'login_screen.dart';

class NewDashboardScreen extends StatelessWidget {
  const NewDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => DashboardViewModel(),
      child: const _DashboardScreenContent(),
    );
  }
}

class _DashboardScreenContent extends StatefulWidget {
  const _DashboardScreenContent();

  @override
  State<_DashboardScreenContent> createState() =>
      _DashboardScreenContentState();
}

class _DashboardScreenContentState extends State<_DashboardScreenContent>
    with WidgetsBindingObserver {
  double _lowTemp = 17;
  double _highTemp = 29;
  String _activePointer = 'low'; // 'low' or 'high'
  double _currentTemp = 23;
  final Map<String, double> _deviceFills =
      {}; // Device ID -> fill value (0.01..1.0)
  late List<bool> _filterToggles; // per filter button (excluding global theme)
  DashboardViewModel? _viewModel;
  bool _showTestWidget = false; // Show test FullSliderWidget
  double _testBrightnessValue = 50.0; // Test brightness value (0.0 to 100.0)
  double _testBlindValue = 27.0; // Test blind value (0.0 to 100.0)
  double _testGarageValue = 0.0; // Test garage value (0.0 to 100.0)
  bool _light1IsOn = true; // Light 1 switch state
  bool _garageDoorIsOpen = true; // Garage door switch state
  int _thermostatState = -1; //-1 not available, 0 off, 1 on
  String thermoStatMode = 'Auto';
  String? _lastHvacMode; // Store last HVAC mode before turning off
  // Local state for smooth dragging (UI only, not sent to backend until drag ends)
  double? _localTargetTemp;
  double? _localTargetTempLow;
  double? _localTargetTempHigh;
  // Track previous real values to detect external changes
  double? _prevRealTargetTemp;
  double? _prevRealTargetTempLow;
  double? _prevRealTargetTempHigh;
  bool _showIntegrations = false; // Show/hide integrations section
  final Map<String, bool> _loadingEntities =
      {}; // Track loading state per entity ID
  final Map<String, IconData?> _mdiIconCache = {}; // Cache for MDI icons
  bool _mdiIconsLoaded = false; // Track if MDI icons have been loaded
  final ValueNotifier<bool> _mdiIconsLoadedNotifier = ValueNotifier<bool>(
    false,
  ); // Notifier for MDI icon loading

  // Temporary UI-only toggle state for testing area On/Off.
  // Key: areaId, Value: isOn
  final Map<String, bool> _areaToggleOverrides = {};
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Initialize filter toggles - will be updated when areas are loaded
    _filterToggles = List<bool>.filled(5, false);
    // Set first area (index 1) to be expanded by default
    _filterToggles[1] = true;

    // Load cached MDI icons from SharedPreferences
    _loadMdiIconCache();

    // Initialize WebSocket connection when dashboard loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _viewModel = Provider.of<DashboardViewModel>(context, listen: false);
        _viewModel?.initializeWebSocketConnection();
      }
    });
    setState(() {
      _thermostatState = 1;
    });
  }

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
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Save reference to ViewModel when dependencies change
    if (_viewModel == null) {
      _viewModel = Provider.of<DashboardViewModel>(context, listen: false);
      // Check if we need to reconnect when coming back to this screen
      if (mounted && _viewModel != null && !_viewModel!.isWebSocketConnected) {
        _viewModel?.initializeWebSocketConnection();
      }
    }

    // Listen for session expired
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _viewModel != null && _viewModel!.sessionExpired) {
        _showSessionExpiredDialog(context);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // App came back to foreground, reconnect if needed
      if (mounted && _viewModel != null && !_viewModel!.isWebSocketConnected) {
        _viewModel?.initializeWebSocketConnection();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mdiIconsLoadedNotifier.dispose();
    // Don't disconnect WebSocket when leaving dashboard - keep it connected
    // The ViewModel will handle cleanup when it's disposed
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final areasService = AreasService();

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: Stack(
        children: [
          // Main content
          SafeArea(
            child: Column(
              children: [
                // New UI: Header, Weather, and Home Overview
                Expanded(
                  child: Consumer<DashboardViewModel>(
                    builder: (context, viewModel, child) {
                      return ListenableBuilder(
                        listenable: areasService,
                        builder: (context, child) {
                          return RefreshIndicator(
                            onRefresh: () async {
                              await viewModel.fetchDevicesForAllAreas();
                              await viewModel.refreshStates();
                            },
                            child: SingleChildScrollView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Header Section
                                  _buildHeaderSection(),

                                  SizedBox(
                                    height:
                                        ResponsiveUtils.getResponsiveSpacing(
                                          context,
                                          AppSpacing.s12,
                                        ),
                                  ),

                                  // Weather Section
                                  _buildWeatherSection(viewModel),

                                  SizedBox(
                                    height:
                                        ResponsiveUtils.getResponsiveSpacing(
                                          context,
                                          AppSpacing.s24,
                                        ),
                                  ),

                                  // Home Overview Section
                                  _buildHomeOverviewSection(
                                    viewModel,
                                    areasService,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),

                // Bottom Navigation
                const BottomNavigationWidget(currentIndex: 0),
              ],
            ),
          ),

          // Transparent overlay loader
          Consumer<DashboardViewModel>(
            builder: (context, viewModel, child) {
              return ListenableBuilder(
                listenable: areasService,
                builder: (context, child) {
                  final isLoadingAreas = areasService.isLoading;
                  final isLoadingDevices = viewModel.isLoadingDevices;
                  final isLoading = isLoadingAreas || isLoadingDevices;
                  final areas = areasService.areas;

                  // Load MDI icons after areas and devices are loaded
                  if (!isLoading && !_mdiIconsLoaded && areas.isNotEmpty) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        _loadMdiIconsAsync();
                      }
                    });
                  }

                  if (!isLoading) {
                    return const SizedBox.shrink();
                  }

                  return Container(
                    color: Colors.black.withOpacity(0.3),
                    child: Center(
                      child: Container(
                        padding: EdgeInsets.all(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s24,
                          ),
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundWhite.withOpacity(0.95),
                          borderRadius: BorderRadius.circular(
                            ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s16,
                            ),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppTheme.popupButtonColor,
                              ),
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s16,
                              ),
                            ),
                            Text(
                              isLoadingAreas && isLoadingDevices
                                  ? 'Loading areas and devices...'
                                  : isLoadingAreas
                                  ? 'Loading areas...'
                                  : 'Loading devices...',
                              style: AppTextStyles.body(
                                color: AppTheme.textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  // New UI Methods
  Widget _buildHeaderSection() {
    return FutureBuilder<String?>(
      future: _getUserName(),
      builder: (context, snapshot) {
        final userName = snapshot.data ?? 'User';
        final viewModel = Provider.of<DashboardViewModel>(
          context,
          listen: false,
        );

        String? headerWeatherCondition;
        for (final device in viewModel.devices) {
          final deviceId = device['id']?.toString() ?? '';
          if (viewModel.isWeatherDevice(deviceId)) {
            headerWeatherCondition = viewModel.getWeatherCondition(deviceId);
            break;
          }
        }

        return Padding(
          padding: EdgeInsets.symmetric(
            horizontal: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s20,
            ),
            vertical: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          child: Row(
            children: [
              // Profile Picture
              Stack(
                children: [
                  Container(
                    width: ResponsiveUtils.getResponsiveIconSize(context, 48),
                    height: ResponsiveUtils.getResponsiveIconSize(context, 48),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.createProfileInputBgColor,
                    ),
                    child: Icon(
                      Icons.person,
                      size: ResponsiveUtils.getResponsiveIconSize(context, 32),
                      color: AppTheme.createProfileIconColor,
                    ),
                  ),
                  // Online status indicator
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      width: ResponsiveUtils.getResponsiveIconSize(context, 14),
                      height: ResponsiveUtils.getResponsiveIconSize(
                        context,
                        14,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppTheme.backgroundWhite,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(
                width: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
              ),
              // Greeting
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hello, $userName',
                      style:
                          AppTextStyles.h3(
                            color: AppTheme.createProfileTitleColor,
                          ).copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              24,
                            ),
                          ),
                    ),
                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s4,
                      ),
                    ),
                    Text(
                      'Good to see you again!',
                      style:
                          AppTextStyles.body(
                            color: AppTheme.createProfileTitleColor.withOpacity(
                              0.7,
                            ),
                          ).copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              14,
                            ),
                          ),
                    ),
                  ],
                ),
              ),
              // Cloud Icon
              if (headerWeatherCondition != null) ...[
                Icon(
                  _getWeatherConditionIcon(headerWeatherCondition),
                  size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                  color: AppTheme.createProfileTitleColor.withOpacity(0.5),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<String?> _getUserName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final serverManager = ServerManager();
      final selectedServer = serverManager.selectedServer;
      if (selectedServer != null) {
        final serverKey =
            '${selectedServer.ipAddress}_${selectedServer.port ?? 8123}';
        return prefs.getString('${serverKey}_username') ?? 'User';
      }
      return 'User';
    } catch (e) {
      return 'User';
    }
  }

  /// Returns gradient colors based on temperature value
  List<Color> _getTemperatureColors(String? temperature, String? unit) {
    // Default colors (moderate temperature)
    Color defaultColor = AppTheme.weatherCardBgColor;
    
    if (temperature == null) {
      return [defaultColor, defaultColor.withOpacity(0.7)];
    }

    // Parse temperature value
    double? tempValue = double.tryParse(temperature);
    if (tempValue == null) {
      return [defaultColor, defaultColor.withOpacity(0.7)];
    }

    // Convert to Celsius if needed
    final unitStr = unit?.toUpperCase() ?? 'C';
    if (unitStr.contains('F')) {
      // Convert Fahrenheit to Celsius
      tempValue = (tempValue - 32) * 5 / 9;
    }

    // Determine color based on temperature ranges (in Celsius)
    Color primaryColor;
    if (tempValue < 0) {
      // Very cold: Deep blue
      primaryColor = const Color(0xFF1E3A8A);
    } else if (tempValue < 10) {
      // Cold: Blue
      primaryColor = const Color(0xFF3B82F6);
    } else if (tempValue < 20) {
      // Cool: Light blue/cyan
      primaryColor = const Color(0xFF62B8EE);
    } else if (tempValue < 25) {
      // Moderate: Teal/green
      primaryColor = const Color(0xFF10B981);
    } else if (tempValue < 30) {
      // Warm: Yellow/orange
      primaryColor = const Color(0xFFF59E0B);
    } else if (tempValue < 35) {
      // Hot: Orange
      primaryColor = const Color(0xFFF97316);
    } else {
      // Very hot: Red/orange
      primaryColor = const Color(0xFFEF4444);
    }

    return [primaryColor, primaryColor.withOpacity(0.7)];
  }

  Widget _buildWeatherSection(DashboardViewModel viewModel) {
    // Find weather device
    final weatherDevices = viewModel.devices.where((device) {
      final deviceId = device['id']?.toString() ?? '';
      return viewModel.isWeatherDevice(deviceId);
    }).toList();

    String? weatherCondition;
    String? temperature;
    String? temperatureUnit;
    String? location;

    if (weatherDevices.isNotEmpty) {
      final weatherDevice = weatherDevices.first;
      final deviceId = weatherDevice['id']?.toString() ?? '';
      weatherCondition = viewModel.getWeatherCondition(deviceId);
      final sensorValues = viewModel.getSensorValuesForDevice(deviceId);
      for (final sensor in sensorValues) {
        final name = sensor['name']?.toString().toLowerCase() ?? '';
        if (name == 'temperature') {
          temperature = sensor['value']?.toString();
          temperatureUnit = sensor['unit']?.toString();
        }
      }
      location = weatherDevice['name']?.toString() ?? '';
    }

    if (weatherDevices.isEmpty || weatherCondition == null) {
      return const SizedBox.shrink();
    }

    // Get temperature-based colors
    final gradientColors = _getTemperatureColors(temperature, temperatureUnit);

    return Padding(
      padding: EdgeInsets.only(
        left: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, 40),
            ),
            bottomLeft: Radius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, 40),
            ),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    weatherCondition ?? 'Mostly Cloudy',
                    style: AppTextStyles.h2(color: AppTheme.textWhite).copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        20,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s4,
                    ),
                  ),
                  Text(
                    location ?? '',
                    style:
                        AppTextStyles.body(
                          color: AppTheme.textWhite.withOpacity(0.9),
                        ).copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            14,
                          ),
                        ),
                  ),
                ],
              ),
            ),
            Text(
              '${temperature ?? '22'}${temperatureUnit ?? '°C'}',
              style: AppTextStyles.h1(color: AppTheme.textWhite).copyWith(
                fontWeight: FontWeight.bold,
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 32),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeOverviewSection(
    DashboardViewModel viewModel,
    AreasService areasService,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title and Add Button
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s20,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Home overview',
                style: AppTextStyles.h3(color: AppTheme.createProfileTitleColor)
                    .copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        20,
                      ),
                    ),
              ),
              GestureDetector(
                onTap: () {
                  _showAddAreaBottomSheet(viewModel);
                },
                child: Container(
                  width: ResponsiveUtils.getResponsiveIconSize(context, 32),
                  height: ResponsiveUtils.getResponsiveIconSize(context, 32),
                  decoration: BoxDecoration(
                    color: AppTheme.createProfileInputBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.add,
                    size: ResponsiveUtils.getResponsiveIconSize(context, 20),
                    color: AppTheme.createProfileIconColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        // Horizontal Area Cards List
        ListenableBuilder(
          listenable: areasService,
          builder: (context, child) {
            final areas = areasService.areas;
            final areaNames = areasService.getAreaNames();

            print(
              '🔄 [Dashboard] ListenableBuilder rebuild - Areas count: ${areas.length}, Names: $areaNames',
            );

            if (areas.isEmpty) {
              return SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s192,
                ),
                child: Center(
                  child: Text(
                    'No areas found',
                    style: AppTextStyles.body(
                      color: AppTheme.createProfileTitleColor.withOpacity(0.5),
                    ),
                  ),
                ),
              );
            }

            return SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s384,
              ),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.symmetric(
                  horizontal: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s20,
                  ),
                ),
                itemCount: areaNames.length + 1, // +1 for Add button
                itemBuilder: (context, index) {
                  if (index == areaNames.length) {
                    // Add New Area Card
                    return _buildAddAreaCard(viewModel);
                  }

                  final areaName = areaNames[index];
                  final area = areasService.getAreaByName(areaName);
                  final areaId = area?.areaId ?? '';
                  final deviceCount = _getDeviceCountForArea(viewModel, areaId);

                  return _buildAreaCard(
                    areaName: areaName,
                    areaId: areaId,
                    deviceCount: deviceCount,
                    viewModel: viewModel,
                    areasService: areasService,
                    index: index,
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }

  int _getDeviceCountForArea(DashboardViewModel viewModel, String areaId) {
    if (areaId.isEmpty) return 0;
    // Match AreaDetailScreen count:
    // - exclude climate devices (thermostat shown separately)
    // - split multi-light devices into Light 1/2/3 virtual cards
    // - exclude pseudo devices like Sun
    final devices = viewModel.getDevicesForArea(areaId);
    int count = 0;

    for (final device in devices) {
      final deviceId = device['id']?.toString() ?? '';
      if (deviceId.isEmpty) continue;

      // Exclude thermostat devices from grid count.
      if (viewModel.isClimateDevice(deviceId)) continue;

      final deviceName = device['name']?.toString() ?? '';
      final nameLower = deviceName.toLowerCase();
      if (nameLower == 'sun') continue;

      final exposedEntities = viewModel.getExposedEntitiesForDevice(deviceId);
      if (exposedEntities.isEmpty) continue;

      // Exclude entities that are just the Sun pseudo-device.
      final hasSunEntity = exposedEntities.any((e) {
        final eId = e['entity_id']?.toString() ?? '';
        return eId.startsWith('sun.');
      });
      if (hasSunEntity) continue;

      final lightEntities = exposedEntities.where((e) {
        final eId = e['entity_id']?.toString() ?? '';
        return eId.startsWith('light.');
      }).toList();

      // Multi-light devices count as multiple cards (Light 1/2/3).
      if (lightEntities.length > 1) {
        count += lightEntities.length;
      } else {
        count += 1;
      }
    }

    return count;
  }

  Widget _buildAreaCard({
    required String areaName,
    required String areaId,
    required int deviceCount,
    required DashboardViewModel viewModel,
    required AreasService areasService,
    required int index,
  }) {
    final gradient = _getAreaGradient(areaName, index);
    final bgImagePath = _getAreaBackgroundImagePath(areaName);
    final newAreaIconAssetPath = _getNewAreaIconAssetPath(areaName);
    final cardWidth = MediaQuery.sizeOf(context).width * 0.35;
    final gradientStartColor = gradient.colors.isNotEmpty
        ? gradient.colors.first
        : AppTheme.splashButtonBackgroundColor;
    final isOn =
        _areaToggleOverrides[areaId] ?? _getAreaToggleState(viewModel, areaId);
    IconData? iconData;
    String? iconPath;

    // Get icon for area
    final isDefaultArea = _isDefaultArea(areaName);
    if (isDefaultArea) {
      iconPath = _getIconPathForArea(areaName);
    } else {
      final area = areasService.getAreaByName(areaName);
      final backendIcon = area?.icon;
      if (backendIcon != null && backendIcon.isNotEmpty) {
        if (backendIcon.startsWith('mdi:')) {
          iconData = _mdiIconCache.containsKey(backendIcon)
              ? _mdiIconCache[backendIcon]
              : _getIconDataForArea(areaName);
        } else {
          iconData = _getIconDataForArea(areaName);
        }
      } else {
        iconData = _getIconDataForArea(areaName);
      }
    }

    return GestureDetector(
      onTap: () {
        if (areaId.isEmpty) return;
        final existingViewModel = Provider.of<DashboardViewModel>(
          context,
          listen: false,
        );
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChangeNotifierProvider.value(
              value: existingViewModel,
              child: AreaDetailScreen(areaId: areaId, areaName: areaName),
            ),
          ),
        );
      },
      onLongPress: () {
        _showAreaOptionsBottomSheet(viewModel, areaName, areaId, deviceCount);
      },
      child: Container(
        width: cardWidth,
        margin: EdgeInsets.only(
          right: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s48),
          ),
          gradient: bgImagePath == null ? gradient : null,
        ),
        child: Stack(
          children: [
            // Background image: assets/images/{area}_bg.png (when available)
            if (bgImagePath != null)
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(
                    ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s48,
                    ),
                  ),
                  child: Image.asset(bgImagePath, fit: BoxFit.cover),
                ),
              ),

            // Overlay gradient (top 100% -> bottom transparent)
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s48),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        gradient.colors.isNotEmpty
                            ? gradient.colors.first
                            : AppTheme.splashButtonBackgroundColor,
                        (gradient.colors.isNotEmpty
                                ? gradient.colors.first
                                : AppTheme.splashButtonBackgroundColor)
                            .withOpacity(0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Content
            Padding(
              padding: EdgeInsets.all(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Icon
                  Center(
                    child: newAreaIconAssetPath != null
                        ? Image.asset(
                            newAreaIconAssetPath,
                            width: ResponsiveUtils.getResponsiveIconSize(
                              context,
                              72,
                            ),
                            height: ResponsiveUtils.getResponsiveIconSize(
                              context,
                              72,
                            ),
                            fit: BoxFit.contain,
                          )
                        : iconData != null
                        ? Icon(
                            iconData,
                            size: ResponsiveUtils.getResponsiveIconSize(
                              context,
                              72,
                            ),
                            color: AppTheme.textWhite,
                          )
                        : iconPath != null
                        ? SvgPicture.asset(
                            iconPath,
                            width: ResponsiveUtils.getResponsiveIconSize(
                              context,
                              72,
                            ),
                            height: ResponsiveUtils.getResponsiveIconSize(
                              context,
                              72,
                            ),
                            colorFilter: ColorFilter.mode(
                              AppTheme.textWhite,
                              BlendMode.srcIn,
                            ),
                          )
                        : Icon(
                            Icons.home,
                            size: ResponsiveUtils.getResponsiveIconSize(
                              context,
                              72,
                            ),
                            color: AppTheme.textWhite,
                          ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s8,
                    ),
                  ),
                  // Area Name
                  Text(
                    areaName,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body(color: AppTheme.textWhite)
                        .copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            16,
                          ),
                        ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s4,
                    ),
                  ),
                  // Device Count
                  Text(
                    '$deviceCount Devices',
                    textAlign: TextAlign.center,
                    style:
                        AppTextStyles.bodySmall(
                          color: AppTheme.textWhite.withOpacity(0.9),
                        ).copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            12,
                          ),
                        ),
                  ),
                  const Spacer(),
                  // Toggle Switch
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      // For testing: call backend toggle and only flip UI if all calls succeed.
                      final nextState = !isOn;
                      final ok = await _toggleAreaDevices(
                        viewModel,
                        areaId,
                        nextState,
                      );

                      if (!ok || !mounted) return;

                      setState(() {
                        _areaToggleOverrides[areaId] = nextState;
                      });
                    },
                    child: Center(
                      child: SizedBox(
                        width: cardWidth * 0.5,
                        child: _buildAreaTogglePill(
                          isOn: isOn,
                          accentColor: gradientStartColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAreaTogglePill({
    required bool isOn,
    required Color accentColor,
  }) {
    final height = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s32,
    );
    final knobSize = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s24,
    );
    final padding = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s6,
    );
    final radius = height / 2;
    final safeEdge = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );
    final labelClearance = knobSize + (padding * 2);

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Stack(
        children: [
          // Label (only show current state)
          AnimatedAlign(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            // Keep label away from the thumb: opposite side of knob.
            alignment: isOn ? Alignment.centerLeft : Alignment.centerRight,
            child: Padding(
              padding: EdgeInsets.only(
                left: isOn ? safeEdge : labelClearance,
                right: isOn ? labelClearance : safeEdge,
              ),
              child: Text(
                isOn ? 'On' : 'Off',
                style: AppTextStyles.bodySmall(
                  color: Colors.black,
                ).copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ),

          // Knob
          AnimatedAlign(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            alignment: isOn ? Alignment.centerRight : Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.all(padding),
              child: Container(
                width: knobSize,
                height: knobSize,
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddAreaCard(DashboardViewModel viewModel) {
    return Container(
      width: MediaQuery.sizeOf(context).width * 0.35,
      margin: EdgeInsets.only(
        right: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
      ),
      decoration: BoxDecoration(
        color: AppTheme.backgroundWhite,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s48),
        ),
        border: Border.all(color: AppTheme.createProfileInputBgColor, width: 2),
      ),
      child: GestureDetector(
        onTap: () {
          _showAddAreaBottomSheet(viewModel);
        },
        child: Center(
          child: Icon(
            Icons.add,
            size: ResponsiveUtils.getResponsiveIconSize(context, 48),
            color: AppTheme.splashButtonBackgroundColor,
          ),
        ),
      ),
    );
  }

  Future<void> _showAddAreaBottomSheet(DashboardViewModel viewModel) async {
    final areasService = AreasService();
    final controller = TextEditingController();

    await showAppBottomSheet<void>(
      context,
      builder: (sheetContext) {
        bool isSubmitting = false;
        String? errorText;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> submit() async {
              final raw = controller.text.trim();
              if (raw.isEmpty) {
                setSheetState(() => errorText = 'Please enter an area name');
                return;
              }

              final exists = areasService.areas.any(
                (a) => a.name.trim().toLowerCase() == raw.toLowerCase(),
              );
              if (exists) {
                setSheetState(() => errorText = 'Area name already exists');
                return;
              }

              setSheetState(() {
                isSubmitting = true;
                errorText = null;
              });

              Map<String, dynamic>? resp = await viewModel.sendWebSocketCommand(
                'config/area_registry/create',
                {'name': raw},
              );

              if (!mounted) return;

              // Fallback: if the viewModel WS call returns no response, try using
              // the singleton websocket directly (it can reconnect using stored token).
              if (resp == null) {
                final ws = HomeAssistantWebSocket();
                resp = await ws.sendCommand('config/area_registry/create', {
                  'name': raw,
                });
              }

              if (!mounted) return;

              if (resp == null || resp['success'] != true) {
                final err = resp?['error'];
                String msg;
                if (err is Map) {
                  msg =
                      (err['message'] ?? err['code'] ?? 'Failed to create area')
                          .toString();
                } else if (err != null) {
                  msg = err.toString();
                } else {
                  msg =
                      'Failed to create area. Please check connection and admin permissions.';
                }

                setSheetState(() {
                  isSubmitting = false;
                  errorText = msg;
                });
                return;
              }

              // Give Home Assistant a moment to update the registry before listing.
              await Future.delayed(const Duration(milliseconds: 400));

              // Refresh areas list so UI updates immediately.
              print(
                '➕ [Add Area] Before refresh - Current areas count: ${areasService.areas.length}',
              );

              // Try viewModel WebSocket first
              Map<String, dynamic>? listResp = await viewModel
                  .sendWebSocketCommand('config/area_registry/list', {
                    'id': 2,
                    'type': 'config/area_registry/list',
                  });

              print(
                '➕ [Add Area] ViewModel WebSocket response - Success: ${listResp?['success']}, Has result: ${listResp?['result'] != null}',
              );

              // Fallback: if viewModel WebSocket fails, use singleton directly
              if (listResp == null || listResp['success'] != true) {
                print(
                  '➕ [Add Area] ViewModel WebSocket failed, trying singleton WebSocket',
                );
                try {
                  final loginViewModel = Provider.of<LoginViewModel>(
                    sheetContext,
                    listen: false,
                  );
                  final tokenData = await loginViewModel.getStoredTokenData();
                  if (tokenData != null) {
                    final accessToken = tokenData['access_token'] as String;
                    final ws = HomeAssistantWebSocket();
                    final connected = await ws.connect(accessToken);
                    if (connected) {
                      listResp = await ws.sendCommand(
                        'config/area_registry/list',
                        {'id': 2, 'type': 'config/area_registry/list'},
                      );
                      print(
                        '➕ [Add Area] Singleton WebSocket response - Success: ${listResp?['success']}, Has result: ${listResp?['result'] != null}',
                      );
                    } else {
                      print(
                        '➕ [Add Area] ERROR: Failed to connect singleton WebSocket',
                      );
                    }
                  } else {
                    print('➕ [Add Area] ERROR: No access token available');
                  }
                } catch (e) {
                  print(
                    '➕ [Add Area] ERROR: Exception in singleton WebSocket fallback: $e',
                  );
                }
              }

              if (listResp != null && listResp['success'] == true) {
                final areasList = listResp['result'] as List<dynamic>?;
                print(
                  '➕ [Add Area] Areas list from response: ${areasList?.length ?? 0} areas',
                );
                if (areasList != null) {
                  print(
                    '➕ [Add Area] Calling setAreasFromData with ${areasList.length} areas',
                  );
                  areasService.setAreasFromData(areasList);
                  print(
                    '➕ [Add Area] After setAreasFromData - Areas count: ${areasService.areas.length}',
                  );
                  // Force a rebuild by notifying listeners
                  print('➕ [Add Area] Calling notifyListeners()');
                  areasService.notifyListeners();
                  print(
                    '➕ [Add Area] After notifyListeners() - Areas count: ${areasService.areas.length}',
                  );
                } else {
                  print('➕ [Add Area] ERROR: areasList is null');
                }
              } else {
                print(
                  '➕ [Add Area] ERROR: Response is null or not successful after all attempts',
                );
              }

              // Refresh devices (safe even if new area has none)
              await viewModel.fetchDevicesForAllAreas();

              if (!mounted) return;

              // Close bottom sheet first
              Navigator.of(sheetContext).pop();

              // Trigger a rebuild of the dashboard screen using post-frame callback
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  setState(() {});
                  // Force areas service to notify again to ensure UI updates
                  areasService.notifyListeners();
                }
              });
            }

            final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;

            return AnimatedPadding(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Add Area',
                            style: AppTextStyles.h3(
                              color: AppTheme.createProfileTitleColor,
                            ).copyWith(fontWeight: FontWeight.w700),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              sheetContext,
                              AppSpacing.s16,
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: AppTheme.createProfileInputBgColor,
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  sheetContext,
                                  AppSpacing.s12,
                                ),
                              ),
                              border: Border.all(
                                color: AppTheme.createProfileHintColor
                                    .withValues(alpha: 0.3),
                                width: 1,
                              ),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: ResponsiveUtils.getResponsiveSpacing(
                                sheetContext,
                                AppSpacing.s12,
                              ),
                            ),
                            child: TextField(
                              controller: controller,
                              enabled: !isSubmitting,
                              decoration: InputDecoration(
                                hintText: 'Area name',
                                hintStyle: AppTextStyles.body(
                                  color: AppTheme.createProfileHintColor,
                                ),
                                border: InputBorder.none,
                              ),
                              style: AppTextStyles.body(
                                color: AppTheme.createProfileTitleColor,
                              ),
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => submit(),
                            ),
                          ),
                          if (errorText != null) ...[
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                sheetContext,
                                AppSpacing.s12,
                              ),
                            ),
                            Text(
                              errorText!,
                              style: AppTextStyles.bodySmall(
                                color: AppTheme.createProfileErrorTextColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      sheetContext,
                      AppSpacing.s12,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.of(sheetContext).pop(),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: AppTheme.createProfileHintColor.withValues(
                                alpha: 0.5,
                              ),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  sheetContext,
                                  AppSpacing.s12,
                                ),
                              ),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: AppTextStyles.button(
                              color: AppTheme.createProfileTitleColor,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: ResponsiveUtils.getResponsiveSpacing(
                          sheetContext,
                          AppSpacing.s12,
                        ),
                      ),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isSubmitting ? null : submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                AppTheme.splashButtonBackgroundColor,
                            disabledBackgroundColor: AppTheme
                                .splashButtonBackgroundColor
                                .withValues(alpha: 0.5),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  sheetContext,
                                  AppSpacing.s12,
                                ),
                              ),
                            ),
                          ),
                          child: isSubmitting
                              ? SizedBox(
                                  width: ResponsiveUtils.getResponsiveIconSize(
                                    sheetContext,
                                    AppSpacing.s20,
                                  ),
                                  height: ResponsiveUtils.getResponsiveIconSize(
                                    sheetContext,
                                    AppSpacing.s20,
                                  ),
                                  child: const CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : Text(
                                  'Create',
                                  style: AppTextStyles.button(
                                    color: AppTheme.textWhite,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showAreaOptionsBottomSheet(
    DashboardViewModel viewModel,
    String areaName,
    String areaId,
    int deviceCount,
  ) async {
    await showAppBottomSheet<void>(
      context,
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              areaName,
              style: AppTextStyles.h3(
                color: AppTheme.createProfileTitleColor,
              ).copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                sheetContext,
                AppSpacing.s24,
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                _showEditAreaBottomSheet(viewModel, areaName, areaId);
              },
              icon: const Icon(Icons.edit, color: AppTheme.textWhite),
              label: Text(
                'Edit',
                style: AppTextStyles.button(color: AppTheme.textWhite),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.splashButtonBackgroundColor,
                elevation: 0,
                padding: EdgeInsets.symmetric(
                  vertical: ResponsiveUtils.getResponsiveSpacing(
                    sheetContext,
                    AppSpacing.s16,
                  ),
                ),
                shape: RoundedRectangleBorder(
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
                AppSpacing.s12,
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.of(sheetContext).pop();
                _showDeleteAreaConfirmationBottomSheet(
                  viewModel,
                  areaName,
                  areaId,
                  deviceCount,
                );
              },
              icon: const Icon(Icons.delete, color: AppTheme.textWhite),
              label: Text(
                'Delete',
                style: AppTextStyles.button(color: AppTheme.textWhite),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.createProfileErrorTextColor,
                elevation: 0,
                padding: EdgeInsets.symmetric(
                  vertical: ResponsiveUtils.getResponsiveSpacing(
                    sheetContext,
                    AppSpacing.s16,
                  ),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    ResponsiveUtils.getResponsiveSpacing(
                      sheetContext,
                      AppSpacing.s12,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showEditAreaBottomSheet(
    DashboardViewModel viewModel,
    String currentName,
    String areaId,
  ) async {
    final areasService = AreasService();
    final controller = TextEditingController(text: currentName);

    await showAppBottomSheet<void>(
      context,
      builder: (sheetContext) {
        bool isSubmitting = false;
        String? errorText;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> submit() async {
              final raw = controller.text.trim();
              if (raw.isEmpty) {
                setSheetState(() => errorText = 'Please enter an area name');
                return;
              }

              if (raw == currentName) {
                Navigator.of(sheetContext).pop();
                return;
              }

              final exists = areasService.areas.any(
                (a) =>
                    a.areaId != areaId &&
                    a.name.trim().toLowerCase() == raw.toLowerCase(),
              );
              if (exists) {
                setSheetState(() => errorText = 'Area name already exists');
                return;
              }

              setSheetState(() {
                isSubmitting = true;
                errorText = null;
              });

              Map<String, dynamic>? resp = await viewModel.sendWebSocketCommand(
                'config/area_registry/update',
                {'area_id': areaId, 'name': raw},
              );

              if (!mounted) return;

              if (resp == null) {
                final ws = HomeAssistantWebSocket();
                resp = await ws.sendCommand('config/area_registry/update', {
                  'id': DateTime.now().millisecondsSinceEpoch,
                  'type': 'config/area_registry/update',
                  'area_id': areaId,
                  'name': raw,
                });
              }

              if (!mounted) return;

              if (resp == null || resp['success'] != true) {
                final err = resp?['error'];
                String msg;
                if (err is Map) {
                  msg =
                      (err['message'] ?? err['code'] ?? 'Failed to update area')
                          .toString();
                } else if (err != null) {
                  msg = err.toString();
                } else {
                  msg =
                      'Failed to update area. Please check connection and admin permissions.';
                }

                setSheetState(() {
                  isSubmitting = false;
                  errorText = msg;
                });
                return;
              }

              // Give Home Assistant a moment to update the registry before listing.
              await Future.delayed(const Duration(milliseconds: 400));

              // Refresh areas list
              print(
                '✏️ [Edit Area] Before refresh - Current areas count: ${areasService.areas.length}',
              );

              // Try viewModel WebSocket first
              Map<String, dynamic>? listResp = await viewModel
                  .sendWebSocketCommand('config/area_registry/list', {
                    'id': 3,
                    'type': 'config/area_registry/list',
                  });

              print(
                '✏️ [Edit Area] ViewModel WebSocket response - Success: ${listResp?['success']}, Has result: ${listResp?['result'] != null}',
              );

              // Fallback: if viewModel WebSocket fails, use singleton directly
              if (listResp == null || listResp['success'] != true) {
                print(
                  '✏️ [Edit Area] ViewModel WebSocket failed, trying singleton WebSocket',
                );
                try {
                  final loginViewModel = Provider.of<LoginViewModel>(
                    sheetContext,
                    listen: false,
                  );
                  final tokenData = await loginViewModel.getStoredTokenData();
                  if (tokenData != null) {
                    final accessToken = tokenData['access_token'] as String;
                    final ws = HomeAssistantWebSocket();
                    final connected = await ws.connect(accessToken);
                    if (connected) {
                      listResp = await ws.sendCommand(
                        'config/area_registry/list',
                        {'id': 3, 'type': 'config/area_registry/list'},
                      );
                      print(
                        '✏️ [Edit Area] Singleton WebSocket response - Success: ${listResp?['success']}, Has result: ${listResp?['result'] != null}',
                      );
                    } else {
                      print(
                        '✏️ [Edit Area] ERROR: Failed to connect singleton WebSocket',
                      );
                    }
                  } else {
                    print('✏️ [Edit Area] ERROR: No access token available');
                  }
                } catch (e) {
                  print(
                    '✏️ [Edit Area] ERROR: Exception in singleton WebSocket fallback: $e',
                  );
                }
              }

              if (listResp != null && listResp['success'] == true) {
                final areasList = listResp['result'] as List<dynamic>?;
                print(
                  '✏️ [Edit Area] Areas list from response: ${areasList?.length ?? 0} areas',
                );
                if (areasList != null) {
                  print(
                    '✏️ [Edit Area] Calling setAreasFromData with ${areasList.length} areas',
                  );
                  areasService.setAreasFromData(areasList);
                  print(
                    '✏️ [Edit Area] After setAreasFromData - Areas count: ${areasService.areas.length}',
                  );
                  print('✏️ [Edit Area] Calling notifyListeners()');
                  areasService.notifyListeners();
                  print(
                    '✏️ [Edit Area] After notifyListeners() - Areas count: ${areasService.areas.length}',
                  );
                } else {
                  print('✏️ [Edit Area] ERROR: areasList is null');
                }
              } else {
                print(
                  '✏️ [Edit Area] ERROR: Response is null or not successful after all attempts',
                );
              }

              // Refresh devices
              await viewModel.fetchDevicesForAllAreas();

              if (!mounted) return;

              // Close bottom sheet first
              print('✏️ [Edit Area] Closing bottom sheet');
              Navigator.of(sheetContext).pop();

              // Trigger a rebuild of the dashboard screen using post-frame callback
              print('✏️ [Edit Area] Scheduling post-frame callback');
              WidgetsBinding.instance.addPostFrameCallback((_) {
                print(
                  '✏️ [Edit Area] Post-frame callback executing - mounted: $mounted',
                );
                if (mounted) {
                  print(
                    '✏️ [Edit Area] Calling setState() - Areas count before: ${areasService.areas.length}',
                  );
                  setState(() {});
                  print(
                    '✏️ [Edit Area] After setState() - Areas count: ${areasService.areas.length}',
                  );
                  // Force areas service to notify again to ensure UI updates
                  print(
                    '✏️ [Edit Area] Calling notifyListeners() again in post-frame',
                  );
                  areasService.notifyListeners();
                  print(
                    '✏️ [Edit Area] Final areas count: ${areasService.areas.length}',
                  );
                } else {
                  print(
                    '✏️ [Edit Area] ERROR: Widget not mounted in post-frame callback',
                  );
                }
              });
            }

            final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;

            return AnimatedPadding(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Edit Area',
                            style: AppTextStyles.h3(
                              color: AppTheme.createProfileTitleColor,
                            ).copyWith(fontWeight: FontWeight.w700),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              sheetContext,
                              AppSpacing.s16,
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: AppTheme.createProfileInputBgColor,
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  sheetContext,
                                  AppSpacing.s12,
                                ),
                              ),
                              border: Border.all(
                                color: AppTheme.createProfileHintColor
                                    .withValues(alpha: 0.3),
                                width: 1,
                              ),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: ResponsiveUtils.getResponsiveSpacing(
                                sheetContext,
                                AppSpacing.s12,
                              ),
                            ),
                            child: TextField(
                              controller: controller,
                              enabled: !isSubmitting,
                              decoration: InputDecoration(
                                hintText: 'Area name',
                                hintStyle: AppTextStyles.body(
                                  color: AppTheme.createProfileHintColor,
                                ),
                                border: InputBorder.none,
                              ),
                              style: AppTextStyles.body(
                                color: AppTheme.createProfileTitleColor,
                              ),
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) => submit(),
                            ),
                          ),
                          if (errorText != null) ...[
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                sheetContext,
                                AppSpacing.s12,
                              ),
                            ),
                            Text(
                              errorText!,
                              style: AppTextStyles.bodySmall(
                                color: AppTheme.createProfileErrorTextColor,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      sheetContext,
                      AppSpacing.s12,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isSubmitting
                              ? null
                              : () => Navigator.of(sheetContext).pop(),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: AppTheme.createProfileHintColor.withValues(
                                alpha: 0.5,
                              ),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  sheetContext,
                                  AppSpacing.s12,
                                ),
                              ),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: AppTextStyles.button(
                              color: AppTheme.createProfileTitleColor,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: ResponsiveUtils.getResponsiveSpacing(
                          sheetContext,
                          AppSpacing.s12,
                        ),
                      ),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isSubmitting ? null : submit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor:
                                AppTheme.splashButtonBackgroundColor,
                            disabledBackgroundColor: AppTheme
                                .splashButtonBackgroundColor
                                .withValues(alpha: 0.5),
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  sheetContext,
                                  AppSpacing.s12,
                                ),
                              ),
                            ),
                          ),
                          child: isSubmitting
                              ? SizedBox(
                                  width: ResponsiveUtils.getResponsiveIconSize(
                                    sheetContext,
                                    AppSpacing.s20,
                                  ),
                                  height: ResponsiveUtils.getResponsiveIconSize(
                                    sheetContext,
                                    AppSpacing.s20,
                                  ),
                                  child: const CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : Text(
                                  'Save',
                                  style: AppTextStyles.button(
                                    color: AppTheme.textWhite,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showDeleteAreaConfirmationBottomSheet(
    DashboardViewModel viewModel,
    String areaName,
    String areaId,
    int deviceCount,
  ) async {
    final areasService = AreasService();

    await showAppBottomSheet<void>(
      context,
      builder: (sheetContext) {
        bool isDeleting = false;
        String? errorText;

        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> confirmDelete() async {
              setSheetState(() {
                isDeleting = true;
                errorText = null;
              });

              try {
                // Get devices for this area
                final devices = viewModel.getDevicesForArea(areaId);

                // Unassign all devices from this area
                for (final device in devices) {
                  final deviceId = device['id']?.toString();
                  if (deviceId == null) continue;

                  final unassignResp = await viewModel.sendWebSocketCommand(
                    'config/device_registry/update',
                    {'device_id': deviceId, 'area_id': null},
                  );

                  if (unassignResp == null) {
                    final ws = HomeAssistantWebSocket();
                    await ws.sendCommand('config/device_registry/update', {
                      'id': DateTime.now().millisecondsSinceEpoch,
                      'type': 'config/device_registry/update',
                      'device_id': deviceId,
                      'area_id': null,
                    });
                  }
                }

                // Delete the area
                Map<String, dynamic>? deleteResp = await viewModel
                    .sendWebSocketCommand('config/area_registry/delete', {
                      'area_id': areaId,
                    });

                if (deleteResp == null) {
                  final ws = HomeAssistantWebSocket();
                  deleteResp = await ws
                      .sendCommand('config/area_registry/delete', {
                        'id': DateTime.now().millisecondsSinceEpoch,
                        'type': 'config/area_registry/delete',
                        'area_id': areaId,
                      });
                }

                if (!mounted) return;

                if (deleteResp == null || deleteResp['success'] != true) {
                  final err = deleteResp?['error'];
                  String msg;
                  if (err is Map) {
                    msg =
                        (err['message'] ??
                                err['code'] ??
                                'Failed to delete area')
                            .toString();
                  } else if (err != null) {
                    msg = err.toString();
                  } else {
                    msg =
                        'Failed to delete area. Please check connection and admin permissions.';
                  }

                  setSheetState(() {
                    isDeleting = false;
                    errorText = msg;
                  });
                  return;
                }

                // Give Home Assistant a moment to update the registry before listing.
                await Future.delayed(const Duration(milliseconds: 400));

                // Refresh areas list
                print(
                  '🗑️ [Delete Area] Before refresh - Current areas count: ${areasService.areas.length}',
                );

                // Try viewModel WebSocket first
                Map<String, dynamic>? listResp = await viewModel
                    .sendWebSocketCommand('config/area_registry/list', {
                      'id': 4,
                      'type': 'config/area_registry/list',
                    });

                print(
                  '🗑️ [Delete Area] ViewModel WebSocket response - Success: ${listResp?['success']}, Has result: ${listResp?['result'] != null}',
                );

                // Fallback: if viewModel WebSocket fails, use singleton directly
                if (listResp == null || listResp['success'] != true) {
                  print(
                    '🗑️ [Delete Area] ViewModel WebSocket failed, trying singleton WebSocket',
                  );
                  try {
                    final loginViewModel = Provider.of<LoginViewModel>(
                      sheetContext,
                      listen: false,
                    );
                    final tokenData = await loginViewModel.getStoredTokenData();
                    if (tokenData != null) {
                      final accessToken = tokenData['access_token'] as String;
                      final ws = HomeAssistantWebSocket();
                      final connected = await ws.connect(accessToken);
                      if (connected) {
                        listResp = await ws.sendCommand(
                          'config/area_registry/list',
                          {'id': 4, 'type': 'config/area_registry/list'},
                        );
                        print(
                          '🗑️ [Delete Area] Singleton WebSocket response - Success: ${listResp?['success']}, Has result: ${listResp?['result'] != null}',
                        );
                      } else {
                        print(
                          '🗑️ [Delete Area] ERROR: Failed to connect singleton WebSocket',
                        );
                      }
                    } else {
                      print(
                        '🗑️ [Delete Area] ERROR: No access token available',
                      );
                    }
                  } catch (e) {
                    print(
                      '🗑️ [Delete Area] ERROR: Exception in singleton WebSocket fallback: $e',
                    );
                  }
                }

                if (listResp != null && listResp['success'] == true) {
                  final areasList = listResp['result'] as List<dynamic>?;
                  print(
                    '🗑️ [Delete Area] Areas list from response: ${areasList?.length ?? 0} areas',
                  );
                  if (areasList != null) {
                    print(
                      '🗑️ [Delete Area] Calling setAreasFromData with ${areasList.length} areas',
                    );
                    areasService.setAreasFromData(areasList);
                    print(
                      '🗑️ [Delete Area] After setAreasFromData - Areas count: ${areasService.areas.length}',
                    );
                    print('🗑️ [Delete Area] Calling notifyListeners()');
                    areasService.notifyListeners();
                    print(
                      '🗑️ [Delete Area] After notifyListeners() - Areas count: ${areasService.areas.length}',
                    );
                  } else {
                    print('🗑️ [Delete Area] ERROR: areasList is null');
                  }
                } else {
                  print(
                    '🗑️ [Delete Area] ERROR: Response is null or not successful after all attempts',
                  );
                }

                // Refresh devices
                await viewModel.fetchDevicesForAllAreas();

                if (!mounted) return;

                // Close bottom sheet first
                print('🗑️ [Delete Area] Closing bottom sheet');
                Navigator.of(sheetContext).pop();

                // Clear toggle overrides for deleted area and trigger rebuild
                // Use WidgetsBinding to ensure we're in the right context
                print('🗑️ [Delete Area] Scheduling post-frame callback');
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  print(
                    '🗑️ [Delete Area] Post-frame callback executing - mounted: $mounted',
                  );
                  if (mounted) {
                    print(
                      '🗑️ [Delete Area] Calling setState() - Areas count before: ${areasService.areas.length}',
                    );
                    setState(() {
                      _areaToggleOverrides.remove(areaId);
                    });
                    print(
                      '🗑️ [Delete Area] After setState() - Areas count: ${areasService.areas.length}',
                    );
                    // Force areas service to notify again to ensure UI updates
                    print(
                      '🗑️ [Delete Area] Calling notifyListeners() again in post-frame',
                    );
                    areasService.notifyListeners();
                    print(
                      '🗑️ [Delete Area] Final areas count: ${areasService.areas.length}',
                    );
                  } else {
                    print(
                      '🗑️ [Delete Area] ERROR: Widget not mounted in post-frame callback',
                    );
                  }
                });
              } catch (e) {
                if (!mounted) return;
                setSheetState(() {
                  isDeleting = false;
                  errorText = 'Error: ${e.toString()}';
                });
              }
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Delete Area',
                  style: AppTextStyles.h3(
                    color: AppTheme.createProfileTitleColor,
                  ).copyWith(fontWeight: FontWeight.w700),
                  textAlign: TextAlign.center,
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    sheetContext,
                    AppSpacing.s16,
                  ),
                ),
                Text(
                  '$deviceCount device${deviceCount != 1 ? 's' : ''} will be unassigned from "$areaName".',
                  style: AppTextStyles.body(
                    color: AppTheme.createProfileTitleColor,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (errorText != null) ...[
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      sheetContext,
                      AppSpacing.s12,
                    ),
                  ),
                  Text(
                    errorText!,
                    style: AppTextStyles.bodySmall(
                      color: AppTheme.createProfileErrorTextColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    sheetContext,
                    AppSpacing.s24,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isDeleting
                            ? null
                            : () => Navigator.of(sheetContext).pop(),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: AppTheme.createProfileHintColor.withValues(
                              alpha: 0.5,
                            ),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              ResponsiveUtils.getResponsiveSpacing(
                                sheetContext,
                                AppSpacing.s12,
                              ),
                            ),
                          ),
                        ),
                        child: Text(
                          'Cancel',
                          style: AppTextStyles.button(
                            color: AppTheme.createProfileTitleColor,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: ResponsiveUtils.getResponsiveSpacing(
                        sheetContext,
                        AppSpacing.s12,
                      ),
                    ),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: isDeleting ? null : confirmDelete,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.createProfileErrorTextColor,
                          disabledBackgroundColor: AppTheme
                              .createProfileErrorTextColor
                              .withValues(alpha: 0.5),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              ResponsiveUtils.getResponsiveSpacing(
                                sheetContext,
                                AppSpacing.s12,
                              ),
                            ),
                          ),
                        ),
                        child: isDeleting
                            ? SizedBox(
                                width: ResponsiveUtils.getResponsiveIconSize(
                                  sheetContext,
                                  AppSpacing.s20,
                                ),
                                height: ResponsiveUtils.getResponsiveIconSize(
                                  sheetContext,
                                  AppSpacing.s20,
                                ),
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : Text(
                                'Delete',
                                style: AppTextStyles.button(
                                  color: AppTheme.textWhite,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  String? _getAreaBackgroundImagePath(String areaName) {
    final normalizedName = areaName.toLowerCase();

    // These are the bg assets currently present in assets/images/
    if (normalizedName.contains('living') ||
        normalizedName.contains('lounge')) {
      return 'assets/images/livingroom_bg.png';
    }
    if (normalizedName.contains('kitchen')) {
      return 'assets/images/kitchen_bg.png';
    }
    if (normalizedName.contains('bedroom') ||
        normalizedName.contains('bed room')) {
      return 'assets/images/bedroom_bg.png';
    }
    if (normalizedName.contains('garage')) {
      return 'assets/images/garage_bg.png';
    }

    return null;
  }

  String? _getNewAreaIconAssetPath(String areaName) {
    final normalizedName = areaName.toLowerCase();

    // Prefer new_{area}.png icons when available.
    if (normalizedName.contains('living') ||
        normalizedName.contains('lounge')) {
      return 'assets/images/new_livingroom.png';
    }
    if (normalizedName.contains('kitchen')) {
      return 'assets/images/new_kitchen.png';
    }
    if (normalizedName.contains('bedroom') ||
        normalizedName.contains('bed room')) {
      return 'assets/images/new_bedroom.png';
    }
    if (normalizedName.contains('garage')) {
      return 'assets/images/new_garage.png';
    }

    return null;
  }

  LinearGradient _getAreaGradient(String areaName, int index) {
    final normalizedName = areaName.toLowerCase();

    // Define gradients for common areas
    if (normalizedName.contains('living') ||
        normalizedName.contains('lounge')) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xFF2E8BC5), const Color(0xFF5BA3F5)],
      );
    } else if (normalizedName.contains('kitchen')) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xFFC59C2E), const Color(0xFFFFB74D)],
      );
    } else if (normalizedName.contains('bedroom') ||
        normalizedName.contains('bed room')) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xFF79C52E), const Color(0xFF81C784)],
      );
    } else if (normalizedName.contains('garage')) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xFFC52E6A), const Color(0xFFF48FB1)],
      );
    } else if (normalizedName.contains('office')) {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xFF9C27B0), const Color(0xFFBA68C8)],
      );
    }

    // Random (but deterministic) gradient for custom/new areas.
    final rand = Random(normalizedName.hashCode);
    final hue = rand.nextDouble() * 360.0;
    final base = HSLColor.fromAHSL(1.0, hue, 0.55, 0.55).toColor();
    final light = HSLColor.fromAHSL(1.0, hue, 0.55, 0.72).toColor();
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [base, light],
    );

    // Default gradients based on index
    final gradients = [
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xFF4A90E2), const Color(0xFF5BA3F5)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xFFFFA726), const Color(0xFFFFB74D)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xFF66BB6A), const Color(0xFF81C784)],
      ),
      LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [const Color(0xFFEC407A), const Color(0xFFF48FB1)],
      ),
    ];

    return gradients[index % gradients.length];
  }

  bool _getAreaToggleState(DashboardViewModel viewModel, String areaId) {
    if (areaId.isEmpty) return false;
    final devices = viewModel.getDevicesForArea(areaId);
    // Check if any device in the area is on
    for (final device in devices) {
      final deviceId = device['id']?.toString() ?? '';
      final primaryEntityId = viewModel.getPrimaryEntityId(deviceId);
      if (primaryEntityId != null) {
        final state = viewModel.getEntityState(primaryEntityId);
        if (state != null) {
          final entityState = state['state']?.toString() ?? '';
          if (primaryEntityId.startsWith('light.') ||
              primaryEntityId.startsWith('switch.')) {
            if (entityState == 'on') return true;
          } else if (primaryEntityId.startsWith('lock.')) {
            if (entityState == 'unlocked') return true;
          }
        }
      }
    }
    return false;
  }

  Future<bool> _toggleAreaDevices(
    DashboardViewModel viewModel,
    String areaId,
    bool turnOn,
  ) async {
    if (areaId.isEmpty) return false;

    final devices = viewModel.getDevicesForArea(areaId);
    if (devices.isEmpty) return false;

    var allSuccess = true;
    for (final device in devices) {
      final deviceId = device['id']?.toString() ?? '';
      final primaryEntityId = viewModel.getPrimaryEntityId(deviceId);

      if (primaryEntityId != null) {
        final domain = primaryEntityId.split('.').first;
        if (domain == 'light' || domain == 'switch') {
          final ok = await _callDeviceService(
            context,
            viewModel,
            domain,
            turnOn ? 'turn_on' : 'turn_off',
            primaryEntityId,
          );
          allSuccess = allSuccess && ok;
        } else if (domain == 'lock') {
          final ok = await _callDeviceService(
            context,
            viewModel,
            domain,
            turnOn ? 'unlock' : 'lock',
            primaryEntityId,
          );
          allSuccess = allSuccess && ok;
        }
      }
    }

    return allSuccess;
  }

  Widget _buildThermostatSection() {
    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        // Get first climate device (thermostat)
        final climateDevices = viewModel.devices.where((device) {
          final deviceId = device['id']?.toString() ?? '';
          return viewModel.isClimateDevice(deviceId);
        }).toList();

        // Get climate entity state if available
        Map<String, dynamic>? climateState;
        String? climateEntityId;
        if (climateDevices.isNotEmpty) {
          final firstClimateDevice = climateDevices.first;
          final deviceId = firstClimateDevice['id']?.toString() ?? '';
          final deviceName =
              firstClimateDevice['name']?.toString() ?? 'unknown';

          climateEntityId = viewModel.getFirstClimateEntityId(deviceId);
          if (climateEntityId != null) {
            climateState = viewModel.getEntityState(climateEntityId);

            // Validate climate state has required attributes
            if (climateState != null) {
              final attributes =
                  climateState['attributes'] as Map<String, dynamic>? ?? {};
              // Ensure we have temperature data
              if (!attributes.containsKey('current_temperature') &&
                  !attributes.containsKey('temperature')) {
                // If no temperature data, might be unavailable
                climateState = null;
              }
            }
          }
        }

        // Determine thermostat state from climate entity
        final hvacMode =
            climateState?['state']?.toString().toLowerCase() ?? 'off';
        final isOn = hvacMode != 'off' && hvacMode != 'unavailable';
        final currentThermostatState = isOn ? 1 : 0;

        return Container(
          margin: EdgeInsets.only(
            top: MediaQuery.of(context).size.height * 0.02, // 2% margin on top
            left: MediaQuery.of(context).size.width * 0.04, // 2% margin on left
            right:
                MediaQuery.of(context).size.width * 0.04, // 2% margin on right
          ),
          width:
              MediaQuery.of(context).size.width * 0.92, // 92% of screen width
          height:
              MediaQuery.of(context).size.height * 0.4, // 40% of screen height
          decoration: BoxDecoration(
            color: currentThermostatState < 1
                ? getThemoStateOffBGColor()
                : AppTheme.thermostatBgColor,
            borderRadius: BorderRadius.circular(AppSpacing.s24),
          ),
          child: Stack(
            children: [
              // Horizontal divider line (middle)
              Positioned(
                top: MediaQuery.of(context).size.height * 0.21, // Half of 40%
                left: 0,
                right: 0,
                child: Container(
                  height: 1,
                  color: currentThermostatState < 1
                      ? AppTheme.thermostatNAElementsColor
                      : AppTheme.isDarkMode
                      ? AppTheme.textColor.withOpacity(0.2)
                      : AppTheme.textFieldBorderColor.withOpacity(0.3),
                ),
              ),

              // Vertical divider line (middle)
              Positioned(
                left: MediaQuery.of(context).size.width * 0.46,
                top: 0,
                bottom: 0,
                child: Container(
                  width: 1,
                  color: currentThermostatState < 1
                      ? AppTheme.thermostatNAElementsColor
                      : AppTheme.isDarkMode
                      ? AppTheme.textColor.withOpacity(0.2)
                      : AppTheme.textFieldBorderColor.withOpacity(0.3),
                ),
              ),

              // Top-Left Quadrant: Off mode button
              if (climateEntityId != null)
                Positioned(
                  top: MediaQuery.of(context).size.height * 0.05,
                  left: MediaQuery.of(context).size.width * 0.05,
                  child: _buildHVACCornerButton(
                    climateState,
                    climateEntityId,
                    viewModel,
                    'off',
                    'top-left',
                  ),
                ),

              // Top-Right Quadrant: Heat mode button
              if (climateEntityId != null)
                Positioned(
                  top: MediaQuery.of(context).size.height * 0.05,
                  right: MediaQuery.of(context).size.width * 0.05,
                  child: _buildHVACCornerButton(
                    climateState,
                    climateEntityId,
                    viewModel,
                    'heat',
                    'top-right',
                  ),
                ),

              // Bottom-Left Quadrant: Cool mode button
              if (climateEntityId != null)
                Positioned(
                  bottom: MediaQuery.of(context).size.height * 0.05,
                  left: MediaQuery.of(context).size.width * 0.05,
                  child: _buildHVACCornerButton(
                    climateState,
                    climateEntityId,
                    viewModel,
                    'cool',
                    'bottom-left',
                  ),
                ),

              // Bottom-Right Quadrant: Auto (heat_cool) mode button
              if (climateEntityId != null)
                Positioned(
                  bottom: MediaQuery.of(context).size.height * 0.05,
                  right: MediaQuery.of(context).size.width * 0.05,
                  child: _buildHVACCornerButton(
                    climateState,
                    climateEntityId,
                    viewModel,
                    'heat_cool',
                    'bottom-right',
                  ),
                ),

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
      },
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

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (!isActive) {
          viewModel.callClimateService(climateEntityId, 'set_hvac_mode', {
            'hvac_mode': mode,
          });
        }
      },
      child: Column(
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
      ),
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
                  viewModel.callClimateService(
                    climateEntityId,
                    'set_hvac_mode',
                    {'hvac_mode': modeToRestore},
                  );
                } else {
                  // Turning off - save current mode and set to off
                  _lastHvacMode = hvacMode;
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

  Widget _buildCtrlButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          color: Colors.grey.shade900,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white12),
        ),
        child: Icon(icon, color: Colors.white, size: 30),
      ),
    );
  }

  /// Widget that measures button widths and adjusts gaps to align with thermostat right edge
  Widget _FilterButtonsLayout({
    Key? key,
    required List<String> areaNames,
    required List<bool> filterToggles,
    required double minGap,
    required double availableWidth,
    required double filterLeftEdge,
    required double thermostatRightEdge,
    required Widget Function(String name, int index, bool isActive)
    onBuildButton,
  }) {
    return _MeasuredFilterButtonsRow(
      key: key,
      areaNames: areaNames,
      filterToggles: filterToggles,
      minGap: minGap,
      availableWidth: availableWidth,
      filterLeftEdge: filterLeftEdge,
      thermostatRightEdge: thermostatRightEdge,
      onBuildButton: onBuildButton,
    );
  }

  Widget _buildFilterSection() {
    final areasService = AreasService();

    return ListenableBuilder(
      listenable: Listenable.merge([areasService, _mdiIconsLoadedNotifier]),
      builder: (context, child) {
        final areas = areasService.areas;
        final areaNames = areasService.getAreaNames();

        // Ensure filter toggles are properly sized
        final requiredLength = areaNames.isNotEmpty ? areaNames.length + 1 : 5;
        if (_filterToggles.length < requiredLength) {
          // Update filter toggles size synchronously
          final newToggles = List<bool>.filled(requiredLength, false);
          // Copy existing values if any
          for (
            int i = 0;
            i < _filterToggles.length && i < newToggles.length;
            i++
          ) {
            newToggles[i] = _filterToggles[i];
          }
          // Set first area (index 1) to be expanded by default if areas are loaded
          if (areaNames.isNotEmpty && newToggles.length > 1 && !newToggles[1]) {
            newToggles[1] = true;
          }
          // Update asynchronously to avoid setState during build
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _filterToggles = newToggles;
              });
            }
          });
        }

        // Always use areas from backend
        if (areaNames.isEmpty) {
          // Return empty container if no areas are loaded yet
          return SizedBox.shrink();
        }

        final screenWidth = MediaQuery.of(context).size.width;
        final containerWidth = screenWidth * 0.92;
        final minGap = ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s8,
        );
        // Thermostat section right edge: 4% margin + 92% width = 96% of screen width
        final thermostatRightEdge = screenWidth * 0.96;
        final filterLeftEdge = screenWidth * 0.04; // 4% margin on left
        final availableWidth = containerWidth; // Available width for buttons

        return Container(
          margin: EdgeInsets.only(
            left: filterLeftEdge,
            right: screenWidth * 0.04, // 4% margin on right
          ),
          width: containerWidth, // 92% of screen width (matches thermostat)
          height: AppSpacing.s64,
          child: _FilterButtonsLayout(
            key: ValueKey(
              'filter_buttons_${areaNames.length}_${areaNames.join('_')}',
            ), // Stable key to prevent unnecessary rebuilds
            areaNames: areaNames,
            filterToggles: _filterToggles,
            minGap: minGap,
            availableWidth: availableWidth,
            filterLeftEdge: filterLeftEdge,
            thermostatRightEdge: thermostatRightEdge,
            onBuildButton: (name, index, isActive) {
              IconData? iconData;
              String? iconPath;

              // Check if this is one of the first 5 default areas
              final isDefaultArea = _isDefaultArea(name);

              if (isDefaultArea) {
                // For default areas, always use SVG icons (ignore backend icons)
                iconPath = _getIconPathForArea(name);
              } else {
                // For areas beyond the first 5, use Material Icons from backend
                final area = areasService.getAreaByName(name);
                final backendIcon = area?.icon;

                if (backendIcon != null && backendIcon.isNotEmpty) {
                  // Check if it's a Material Design Icon
                  if (backendIcon.startsWith('mdi:')) {
                    // First check cache (fast - after async load completes)
                    if (_mdiIconCache.containsKey(backendIcon)) {
                      iconData = _mdiIconCache[backendIcon];
                      // If cached value is null, use Material Icon fallback
                      if (iconData == null) {
                        iconData = _getIconDataForArea(name);
                      }
                    } else {
                      // If not in cache yet, use Material Icon fallback (fast)
                      // MDI icons will be loaded asynchronously after areas/devices load
                      iconData = _getIconDataForArea(name);
                    }
                  } else if (backendIcon.startsWith('assets/') ||
                      backendIcon.startsWith('/assets/')) {
                    // It's an asset path - try to map to Material icon, otherwise use path
                    iconData = _getIconDataForArea(name);
                    if (iconData == null) {
                      iconPath = backendIcon;
                    }
                  } else if (backendIcon.startsWith('http://') ||
                      backendIcon.startsWith('https://')) {
                    // It's a URL - use Material icon fallback
                    iconData = _getIconDataForArea(name);
                  } else {
                    // Unknown format, try as Material icon first
                    iconData = _getIconDataForArea(name);
                  }
                } else {
                  // No backend icon, use Material icon fallback
                  iconData = _getIconDataForArea(name);
                }
              }

              return _buildFilterButton(
                name,
                iconPath,
                iconData,
                index,
                isActive: isActive,
              );
            },
          ),
        );
      },
    );
  }

  /// Load cached MDI icons from SharedPreferences
  /// Note: We store icon names and look them up from the enum to avoid tree-shaking issues
  Future<void> _loadMdiIconCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final allKeys = prefs.getKeys();

      // Find all MDI icon cache entries (keys starting with mdi_icon_)
      // Also handle old format with _codepoint suffix for migration
      final iconNameKeys = allKeys
          .where(
            (key) =>
                key.startsWith('mdi_icon_') &&
                !key.contains('_codepoint') &&
                !key.contains('_fontFamily') &&
                !key.contains('_fontPackage'),
          )
          .toList();

      // Also check for old format keys for migration
      final oldCodePointKeys = allKeys
          .where(
            (key) => key.endsWith('_codepoint') && key.startsWith('mdi_icon_'),
          )
          .toList();

      // Load from new format (icon names only)
      for (final iconNameKey in iconNameKeys) {
        final iconName = prefs.getString(iconNameKey);
        if (iconName != null) {
          // Look up the icon from the enum (this uses constant IconData values)
          final iconData = _getMdiIconFromEnum(iconName);
          if (iconData != null) {
            // Store in cache with full mdi: prefix
            _mdiIconCache['mdi:$iconName'] = iconData;
          }
        }
      }

      // Migrate old format to new format
      for (final codePointKey in oldCodePointKeys) {
        // Extract icon name: "mdi_icon_candelabra-fire_codepoint" -> "candelabra-fire"
        final iconName = codePointKey
            .replaceFirst('mdi_icon_', '')
            .replaceFirst('_codepoint', '');

        // Look up the icon from the enum (this uses constant IconData values)
        final iconData = _getMdiIconFromEnum(iconName);
        if (iconData != null) {
          // Store in cache with full mdi: prefix
          _mdiIconCache['mdi:$iconName'] = iconData;
          // Save in new format
          await _saveMdiIconToCache(iconName, iconData);
        }

        // Clean up old format keys
        try {
          await prefs.remove(codePointKey);
          await prefs.remove('mdi_icon_${iconName}_fontFamily');
          await prefs.remove('mdi_icon_${iconName}_fontPackage');
        } catch (e) {
          // Ignore cleanup errors
        }
      }

      // Notify that cached icons are loaded (if any were found)
      if (_mdiIconCache.isNotEmpty && mounted) {
        _mdiIconsLoadedNotifier.value = true;
      }
    } catch (e) {
      // Silently fail - cache will be rebuilt
    }
  }

  /// Save MDI icon to persistent cache (SharedPreferences)
  /// Store only the icon name to avoid tree-shaking issues with dynamic IconData
  Future<void> _saveMdiIconToCache(String iconName, IconData? iconData) async {
    if (iconData == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheKey = 'mdi_icon_$iconName';

      // Store only the icon name - we'll look it up from the enum when loading
      // This avoids tree-shaking issues with dynamic IconData creation
      await prefs.setString(cacheKey, iconName);
    } catch (e) {
      // Silently fail - non-critical
    }
  }

  /// Look up MDI icon from enum by name (uses constant IconData values)
  /// This method always uses enum values directly to avoid tree-shaking issues
  IconData? _getMdiIconFromEnum(String iconName) {
    try {
      // flutter_material_design_icons uses enum-based access (MdiIcons.iconName)
      // Convert dash-based names to underscore format for enum lookup
      // Try different name formats
      final nameVariations = <String>[
        iconName.replaceAll(
          '-',
          '_',
        ), // "candelabra-fire" -> "candelabra_fire" (primary)
        iconName, // Keep original dash-based as fallback
        // Convert kebab-case to camelCase: "candelabra-fire" -> "candelabraFire"
        iconName.split('-').isNotEmpty
            ? iconName.split('-')[0] +
                  iconName
                      .split('-')
                      .sublist(1)
                      .map(
                        (p) => p.isEmpty
                            ? ''
                            : p[0].toUpperCase() + p.substring(1),
                      )
                      .join('')
            : iconName,
      ];

      // Try to find icon by iterating through MdiIcons.values
      // The enum name format is typically underscore-based (e.g., candelabra_fire)
      // In flutter_material_design_icons, enum values ARE IconData directly
      for (final variation in nameVariations) {
        try {
          // Look for matching enum value by name
          final matchingIcon = MdiIcons.values.firstWhere((icon) {
            // Get enum name (e.g., "candelabra_fire")
            final enumName = icon.name.toLowerCase();
            final searchName = variation.toLowerCase();

            // Try exact match first
            if (enumName == searchName) return true;

            // Try with underscores normalized
            if (enumName.replaceAll('-', '_') ==
                searchName.replaceAll('-', '_')) {
              return true;
            }

            return false;
          }, orElse: () => throw StateError('Not found'));

          // In flutter_material_design_icons, enum values can be used directly as IconData
          // The enum value itself is the IconData (constant, tree-shakeable)
          return matchingIcon;
        } catch (e) {
          // Continue to next variation
        }
      }
    } catch (e) {
      // Silently fail and return null
    }
    return null;
  }

  /// Convert mdi icon name to MdiIcons using cached lookup first, then enum search
  IconData? _getMdiIcon(String iconName) {
    // Check in-memory cache first
    final cacheKey = 'mdi:$iconName';
    if (_mdiIconCache.containsKey(cacheKey)) {
      return _mdiIconCache[cacheKey];
    }

    // Look up from enum (uses constant IconData values)
    final iconData = _getMdiIconFromEnum(iconName);

    if (iconData != null) {
      // Cache it in memory and persist icon name to SharedPreferences
      _mdiIconCache[cacheKey] = iconData;
      _saveMdiIconToCache(iconName, iconData);
      return iconData;
    }

    // If not found, cache null in memory to avoid repeated lookups during this session
    // Don't persist null to SharedPreferences - allow retry on next app start
    _mdiIconCache[cacheKey] = null;
    return null;
  }

  /// Convert Home Assistant icon format (mdi:icon-name) to IconData
  /// Uses MDI package first (with dash-based names), falls back to Material Icons
  IconData? _getIconDataFromHomeAssistant(String? icon) {
    if (icon == null || icon.isEmpty) return null;

    // Handle Material Design Icons (mdi:icon-name)
    if (icon.startsWith('mdi:')) {
      final iconName = icon.substring(
        4,
      ); // Keep dash-based name (e.g., "candelabra-fire")

      // First, try MDI package with the original dash-based name
      final mdiIcon = _getMdiIcon(iconName);
      if (mdiIcon != null) {
        return mdiIcon;
      }

      // If MDI icon not found, fallback to Material Icon equivalent
      final normalizedName = iconName.replaceAll('-', '_');
      final materialIcon = _mapMaterialIconName(normalizedName);

      return materialIcon;
    }

    // If it's already an asset path, return null (will use SVG)
    return null;
  }

  /// Load MDI icons asynchronously after areas and devices are loaded
  /// This improves initial load performance by deferring expensive MDI icon lookups
  Future<void> _loadMdiIconsAsync() async {
    if (_mdiIconsLoaded) return;

    _mdiIconsLoaded = true;

    // Load MDI icons asynchronously to avoid blocking UI
    // Use Future.delayed to ensure it runs after the current frame
    Future.delayed(Duration.zero, () async {
      final areasService = AreasService();
      final areas = areasService.areas;

      // Double-check that areas are available
      if (areas.isEmpty) {
        // Reset the flag so it can be retried later
        _mdiIconsLoaded = false;
        return;
      }

      // Load MDI icons for non-default areas
      for (final area in areas) {
        final areaName = area.name;

        // Skip default areas (they use SVG icons)
        if (_isDefaultArea(areaName)) {
          continue;
        }

        final backendIcon = area.icon;
        if (backendIcon != null &&
            backendIcon.isNotEmpty &&
            backendIcon.startsWith('mdi:')) {
          // Load MDI icon (will use cache if available, otherwise lookup and cache)
          _getMdiIcon(backendIcon.substring(4));
        }
      }

      // Update UI after icons are loaded
      if (mounted) {
        setState(() {
          // Trigger rebuild to use cached MDI icons
        });
        // Notify listeners that MDI icons are loaded
        _mdiIconsLoadedNotifier.value = true;
      }
    });
  }

  /// Map Material icon names to IconData
  IconData _mapMaterialIconName(String iconName) {
    // Normalize icon name for matching (handle variants)
    final normalizedName = iconName.toLowerCase();

    // Handle home icons first (priority) - check for home variants
    if (normalizedName == 'home' ||
        normalizedName.startsWith('home_') ||
        normalizedName.contains('home_variant') ||
        normalizedName.contains('home_outline')) {
      // Check if it's outline variant
      if (normalizedName.contains('outline')) {
        return Icons.home_outlined;
      }
      return Icons.home;
    }

    // Map common Home Assistant Material Design Icons to Flutter Material Icons
    switch (normalizedName) {
      case 'lightbulb':
      case 'lightbulb_outline':
        return normalizedName.contains('outline')
            ? Icons.lightbulb_outline
            : Icons.lightbulb;
      case 'sofa':
      case 'sofa_outline':
        return Icons.chair;
      case 'chef_hat':
      case 'chef_hat_outline':
        return Icons.restaurant;
      case 'bed':
      case 'bed_outline':
        return Icons.bed;
      case 'garage':
      case 'garage_outline':
        return Icons.garage;
      case 'office_building':
      case 'office_building_outline':
        return Icons.business;
      case 'car':
      case 'car_outline':
        return Icons.directions_car;
      case 'bathroom':
      case 'bathroom_outline':
        return Icons.bathroom;
      case 'door':
      case 'door_outline':
        return Icons.door_front_door;
      case 'window':
      case 'window_outline':
        return Icons.window;
      case 'thermometer':
      case 'thermometer_outline':
        return Icons.thermostat;
      case 'fan':
      case 'fan_outline':
        return Icons.ac_unit;
      case 'alarm':
        return Icons.alarm;
      case 'alarm_outline':
        // Use alarm icon (outlined variant may not exist)
        return Icons.alarm;
      case 'alarm_light':
        return Icons.warning_amber;
      case 'alarm_light_outline':
        // Use direct Unicode code point U+0E318 for alarm-light-outline icon
        return IconData(0x0E318, fontFamily: 'MaterialIcons');
      case 'alert':
        return Icons.warning;
      case 'alert_outline':
        // Use warning (outlined variant may not exist)
        return Icons.warning;
      case 'air_filter':
      case 'air_filter_outline':
        return Icons.air;
      case 'filter':
      case 'filter_outline':
        return Icons.filter_alt;
      case 'television':
      case 'tv':
      case 'tv_outline':
        return Icons.tv;
      case 'music':
      case 'music_outline':
        return Icons.music_note;
      case 'security':
      case 'security_outline':
        return Icons.security;
      case 'lock':
      case 'lock_outline':
        return Icons.lock;
      case 'unlock':
      case 'unlock_outline':
        return Icons.lock_open;
      case 'water':
      case 'water_outline':
        return Icons.water_drop;
      case 'fire':
      case 'fire_outline':
        return Icons.local_fire_department;
      case 'candelabra':
      case 'candelabra_fire':
      case 'candelabra-fire':
        // Candelabra with fire - use fire department icon
        return Icons.local_fire_department;
      case 'snowflake':
      case 'snowflake_outline':
        return Icons.ac_unit;
      case 'sun':
      case 'sun_outline':
        return Icons.wb_sunny;
      case 'moon':
      case 'moon_outline':
        return Icons.dark_mode;
      case 'camera':
      case 'camera_outline':
        return Icons.camera_alt;
      case 'motion_sensor':
      case 'motion':
        return Icons.sensors;
      case 'temperature':
      case 'temp':
        return Icons.thermostat;
      case 'humidity':
        return Icons.water_drop;
      case 'power':
      case 'power_outline':
        return Icons.power;
      case 'wifi':
      case 'wifi_outline':
        return Icons.wifi;
      case 'bluetooth':
        return Icons.bluetooth;
      default:
        // Try partial matching for common icons (with priority)
        // Check for home first (highest priority)
        if (normalizedName.contains('home') &&
            !normalizedName.contains('alarm')) {
          return normalizedName.contains('outline')
              ? Icons.home_outlined
              : Icons.home;
        }
        // Check for alarm/alert icons
        if (normalizedName.contains('alarm')) {
          // Check for alarm-light specifically
          if (normalizedName.contains('alarm_light') ||
              normalizedName.contains('alarm-light')) {
            // Use direct Unicode code point U+0E318 for alarm-light icons
            if (normalizedName.contains('outline')) {
              return IconData(0x0E318, fontFamily: 'MaterialIcons');
            }
            return Icons.warning_amber;
          }
          // Regular alarm
          return Icons.alarm;
        }
        if (normalizedName.contains('alert')) {
          return Icons.warning;
        }
        // Check for lightbulb (but not alarm-light)
        if (normalizedName.contains('lightbulb') ||
            (normalizedName.contains('light') &&
                !normalizedName.contains('alarm'))) {
          return normalizedName.contains('outline')
              ? Icons.lightbulb_outline
              : Icons.lightbulb;
        }
        // Check for door (but be careful not to match words containing "door" in other contexts)
        if (normalizedName == 'door' ||
            normalizedName == 'door_outline' ||
            normalizedName.startsWith('door_')) {
          return Icons.door_front_door;
        }
        if (normalizedName.contains('bed')) {
          return Icons.bed;
        }
        if (normalizedName.contains('garage')) {
          return Icons.garage;
        }
        if (normalizedName.contains('kitchen') ||
            normalizedName.contains('chef')) {
          return Icons.restaurant;
        }
        if (normalizedName.contains('office') ||
            normalizedName.contains('business')) {
          return Icons.business;
        }
        // Check for candelabra/fire related icons
        if (normalizedName.contains('candelabra')) {
          return Icons.local_fire_department;
        }
        // Check for air/filter related icons
        if (normalizedName.contains('air') &&
            normalizedName.contains('filter')) {
          return Icons.air;
        }
        if (normalizedName.contains('filter')) {
          return Icons.filter_alt;
        }
        if (normalizedName.contains('air')) {
          return Icons.air;
        }
        // Check for fire/flame related icons
        if (normalizedName.contains('fire') ||
            normalizedName.contains('flame')) {
          return Icons.local_fire_department;
        }
        // Check for TV/television
        if (normalizedName.contains('tv') ||
            normalizedName.contains('television')) {
          return Icons.tv;
        }
        // Check for music/audio
        if (normalizedName.contains('music') ||
            normalizedName.contains('audio')) {
          return Icons.music_note;
        }
        // Check for security/lock
        if (normalizedName.contains('security') ||
            normalizedName.contains('lock')) {
          if (normalizedName.contains('unlock') ||
              normalizedName.contains('open')) {
            return Icons.lock_open;
          }
          return Icons.lock;
        }
        // Check for water/humidity
        if (normalizedName.contains('water') ||
            normalizedName.contains('humidity')) {
          return Icons.water_drop;
        }
        // Check for temperature
        if (normalizedName.contains('temperature') ||
            normalizedName.contains('temp')) {
          return Icons.thermostat;
        }
        // Check for camera
        if (normalizedName.contains('camera')) {
          return Icons.camera_alt;
        }
        // Check for motion/sensor
        if (normalizedName.contains('motion') ||
            normalizedName.contains('sensor')) {
          return Icons.sensors;
        }
        // Check for wifi
        if (normalizedName.contains('wifi') ||
            normalizedName.contains('wi_fi')) {
          return Icons.wifi;
        }
        // Check for power
        if (normalizedName.contains('power') &&
            !normalizedName.contains('powerpoint')) {
          return Icons.power;
        }
        // Default fallback - return home icon for unknown icons
        return Icons.home;
    }
  }

  /// Get Material Icon for an area name (fallback when no backend icon)
  IconData? _getIconDataForArea(String areaName) {
    final normalizedName = areaName.toLowerCase();

    // Map area names to Material Icons (using icons that exist in Flutter Material Icons)
    if (normalizedName.contains('living') ||
        normalizedName.contains('lounge')) {
      return Icons.chair; // Living room icon
    } else if (normalizedName.contains('kitchen')) {
      return Icons.restaurant; // Kitchen icon
    } else if (normalizedName.contains('bedroom') ||
        normalizedName.contains('bed room')) {
      return Icons.bed;
    } else if (normalizedName.contains('garage')) {
      return Icons.garage;
    } else if (normalizedName.contains('office')) {
      return Icons.business;
    } else if (normalizedName.contains('bathroom') ||
        normalizedName.contains('bath room')) {
      return Icons.bathroom;
    } else if (normalizedName.contains('dining')) {
      return Icons.restaurant_menu; // Dining room icon
    } else if (normalizedName.contains('laundry') ||
        normalizedName.contains('washing')) {
      return Icons.local_laundry_service;
    } else if (normalizedName.contains('garden') ||
        normalizedName.contains('yard')) {
      return Icons.yard;
    } else if (normalizedName.contains('basement')) {
      return Icons.storage; // Basement icon
    } else if (normalizedName.contains('attic')) {
      return Icons.roofing;
    } else if (normalizedName.contains('hallway') ||
        normalizedName.contains('hall')) {
      return Icons.door_front_door; // Hallway icon
    } else if (normalizedName.contains('study') ||
        normalizedName.contains('library')) {
      return Icons.menu_book;
    } else if (normalizedName.contains('balcony') ||
        normalizedName.contains('patio')) {
      return Icons.balcony;
    } else if (normalizedName.contains('pool')) {
      return Icons.pool;
    } else if (normalizedName.contains('gym') ||
        normalizedName.contains('fitness')) {
      return Icons.fitness_center;
    } else if (normalizedName.contains('storage') ||
        normalizedName.contains('closet')) {
      return Icons.inventory_2;
    }

    // Default icon for unknown areas - use home icon
    return Icons.home;
  }

  /// Check if area is one of the first 5 default areas (use SVG icons for these)
  bool _isDefaultArea(String areaName) {
    final normalizedName = areaName.toLowerCase();
    final defaultAreas = [
      'living room',
      'livingroom',
      'lounge',
      'kitchen',
      'bedroom',
      'bed room',
      'garage',
      'office',
    ];
    return defaultAreas.any(
      (defaultArea) => normalizedName.contains(defaultArea),
    );
  }

  /// Get icon path for an area name (for first 5 default areas only)
  String? _getIconPathForArea(String areaName) {
    // Only return SVG paths for the first 5 default areas
    if (!_isDefaultArea(areaName)) {
      return null; // Use Material Icons for non-default areas
    }

    final normalizedName = areaName.toLowerCase();

    // Map area names to icon paths (only for default areas)
    if (normalizedName.contains('living') ||
        normalizedName.contains('lounge')) {
      return 'assets/images/livingroom_icon_1.svg';
    } else if (normalizedName.contains('kitchen')) {
      return 'assets/images/kitchen_icon_1.svg';
    } else if (normalizedName.contains('bedroom') ||
        normalizedName.contains('bed room')) {
      return 'assets/images/bedroom_icon_1.svg';
    } else if (normalizedName.contains('garage')) {
      return 'assets/images/garage_icon_1.svg';
    } else if (normalizedName.contains('office')) {
      return 'assets/images/office_icon_1.svg';
    }

    return null;
  }

  Widget _buildFilterButton(
    String label,
    String? iconPath,
    IconData? iconData,
    int index, {
    required bool isActive,
  }) {
    // Use the isActive parameter instead of accessing _filterToggles directly
    // to avoid RangeError when the array hasn't been resized yet
    final bool isExpanded = isActive;

    return GestureDetector(
      onTap: () {
        setState(() {
          // Ensure _filterToggles is large enough
          if (_filterToggles.length <= index) {
            _filterToggles = List<bool>.filled(index + 1, false);
          }
          // Deselect all buttons
          for (int i = 1; i < _filterToggles.length; i++) {
            _filterToggles[i] = false;
          }
          // Expand the clicked button
          _filterToggles[index] = true;
        });
      },
      onLongPress: () {
        // Show devices capabilities dialog for this area
        final areasService = AreasService();
        final areaNames = areasService.getAreaNames();

        // Always use area names from backend
        String? areaName;
        String? areaId;

        if (index > 0 && index <= areaNames.length) {
          areaName = areaNames[index - 1];
          final area = areasService.getAreaByName(areaName);
          if (area != null) {
            areaId = area.areaId;
          }
        }

        if (areaName != null) {
          _showAreaDevicesCapabilitiesDialog(context, areaName, areaId);
        }
      },
      onDoubleTap: () {
        if (index == 1) {
          AppTheme.toggleDarkMode();
          // Trigger a rebuild to update the UI
          setState(() {});
        } else if (index == 2) {
          // Toggle test widget visibility for Kitchen area
          setState(() {
            _showTestWidget = !_showTestWidget;
          });
        } else if (index == 4) {
          // Toggle test widget visibility for Kitchen area
          setState(() {
            if (_thermostatState == -1) {
              _thermostatState = 0;
            } else {
              _thermostatState = -1;
            }
          });
        } else if (index == 5) {
          // Toggle integrations section for 4th button (Office)
          setState(() {
            _showIntegrations = !_showIntegrations;
            if (_showIntegrations && _viewModel != null) {
              // Fetch integrations when showing
              _viewModel!.fetchIntegrations();
            }
          });
        }
      },
      child: AnimatedContainer(
        duration: Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        padding: EdgeInsets.symmetric(
          horizontal: isExpanded ? AppSpacing.s16 : AppSpacing.s12,
          vertical: AppSpacing.s12,
        ),
        decoration: BoxDecoration(
          color: isExpanded
              ? AppTheme.thermostatDarkRadialColor
              : AppTheme.thermostatBgColor,
          borderRadius: BorderRadius.circular(AppSpacing.s16),
        ),
        child: Row(
          mainAxisSize: isExpanded ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Use IconData if provided (from backend), otherwise use SVG path
            iconData != null
                ? Icon(
                    iconData,
                    size: AppSpacing.s20,
                    color: isExpanded
                        ? AppTheme.lightWelcomeStartButtonBg
                        : (AppTheme.isDarkMode
                              ? AppTheme.textColor
                              : AppTheme.textColor),
                  )
                : iconPath != null
                ? SvgPicture.asset(
                    isExpanded
                        ? iconPath
                        : AppTheme.isDarkMode
                        ? iconPath.replaceFirst('_1.svg', '_2.svg')
                        : iconPath,
                    width: AppSpacing.s20,
                    height: AppSpacing.s20,
                  )
                : SizedBox(width: AppSpacing.s20, height: AppSpacing.s20),
            if (isExpanded) ...[
              SizedBox(width: AppSpacing.s8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: AppTextStyles.bodySmallWeight(
                  color: AppTheme.lightWelcomeStartButtonBg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceGrid() {
    final areasService = AreasService();

    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        return ListenableBuilder(
          listenable: areasService,
          builder: (context, child) {
            // Get selected area IDs based on filter toggles
            // Use areaNames to match the order of filter buttons
            final areaNames = areasService.getAreaNames();
            final selectedAreaIds = <String>[];

            // Match filter toggle indices with area names (same order as filter buttons)
            for (int i = 0; i < areaNames.length; i++) {
              final toggleIndex = i + 1; // Filter toggles start at index 1
              final isToggled =
                  toggleIndex < _filterToggles.length &&
                  _filterToggles[toggleIndex];
              if (isToggled) {
                // Find the area by name to get its ID
                final areaName = areaNames[i];
                final area = areasService.getAreaByName(areaName);
                if (area != null) {
                  selectedAreaIds.add(area.areaId);
                }
              }
            }

            // Get ALL devices first (not filtered by area yet)
            // We need all devices to check for multiple light entities that might be in different areas
            final allDevicesList = viewModel.devices;

            // Filter devices by selected areas (for normal devices)
            // But we'll handle virtual devices separately after creation
            final devices = selectedAreaIds.isEmpty
                ? viewModel.getDevicesForAreas(
                    [],
                  ) // Will still return weather devices
                : viewModel.getDevicesForAreas(selectedAreaIds);

            // Don't return early even if devices.isEmpty - we need to process allDevicesList
            // to create virtual devices for multi-light devices that might be in different areas
            // if (devices.isEmpty) {
            //   return Padding(...);
            // }

            // Separate devices into switches and non-switches
            // For devices with multiple light entities, create separate virtual devices for each light
            final switchDevices = <Map<String, dynamic>>[];
            final nonSwitchDevices = <Map<String, dynamic>>[];
            final virtualDevices =
                <Map<String, dynamic>>[]; // Store virtual devices separately

            // Process ALL devices (not just filtered ones) to find devices with multiple lights
            // This ensures we can create virtual devices even if the parent device is in a different area
            // But filter out system/internal devices that shouldn't be displayed
            for (final device in allDevicesList) {
              final deviceId = device['id']?.toString() ?? '';
              final deviceName = device['name']?.toString() ?? 'unknown';
              final nameLower = deviceName.toLowerCase();
              final manufacturer =
                  device['manufacturer']?.toString().toLowerCase() ?? '';

              // Exclude climate devices (thermostats) from device grid
              if (viewModel.isClimateDevice(deviceId)) {
                continue; // Skip climate devices - they're shown in thermostat section
              }

              // Exclude system/internal devices
              final isSystemDevice =
                  nameLower.contains('home assistant') ||
                  nameLower.contains('homeassistant') ||
                  nameLower == 'backup' ||
                  nameLower.contains('system') ||
                  nameLower.contains('core') ||
                  nameLower.contains('server') ||
                  nameLower.contains('hci0') ||
                  nameLower.contains('mac address') ||
                  manufacturer.contains('home assistant') ||
                  manufacturer.contains('homeassistant');

              if (isSystemDevice) {
                continue;
              }

              // Only process devices that have exposed entities (should_expose flag)
              // This includes both controllable devices (lights, switches) and data-display devices (sensors)
              final exposedEntities = viewModel.getExposedEntitiesForDevice(
                deviceId,
              );
              if (exposedEntities.isEmpty) {
                continue;
              }

              // Exclude pseudo "Sun" device/entity from device grid.
              if (nameLower == 'sun' ||
                  exposedEntities.any((e) {
                    final eId = e['entity_id']?.toString() ?? '';
                    return eId.startsWith('sun.');
                  })) {
                continue;
              }

              // Check if device has multiple light entities - if so, create separate cards for each
              final lightEntities = exposedEntities.where((e) {
                final eId = e['entity_id']?.toString() ?? '';
                return eId.startsWith('light.');
              }).toList();

              // If device has multiple light entities, create separate virtual devices for each
              if (lightEntities.length > 1) {
                // Create a separate virtual device card for each light entity
                for (final lightEntity in lightEntities) {
                  final lightEntityId =
                      lightEntity['entity_id']?.toString() ?? '';
                  final lightEntityName =
                      lightEntity['name']?.toString() ?? 'unnamed';

                  // Check if entity has its own area_id (entities can have different areas than their device)
                  // First try from entity data, then from viewModel's entity registry
                  var entityAreaId = lightEntity['area_id']?.toString();

                  // If not found in entity data, try getting it from entity registry
                  if (entityAreaId == null || entityAreaId.isEmpty) {
                    entityAreaId = viewModel.getEntityAreaId(lightEntityId);
                  }

                  // Create a virtual device map for this light entity
                  final virtualDevice = Map<String, dynamic>.from(device);
                  virtualDevice['_is_virtual'] = true; // Mark as virtual
                  virtualDevice['_light_entity_id'] =
                      lightEntityId; // Store the specific light entity ID
                  virtualDevice['_light_entity_name'] =
                      lightEntityName; // Store the light entity name
                  virtualDevice['name'] =
                      lightEntityName; // Use light entity name as device name

                  // Use entity's area_id if available, otherwise fall back to device's area_id
                  if (entityAreaId != null && entityAreaId.isNotEmpty) {
                    virtualDevice['area_id'] = entityAreaId;
                  }

                  // Store virtual devices separately to filter by their area_id later
                  virtualDevices.add(virtualDevice);
                }
              } else {
                // Device has 0 or 1 light entity - add if it has exposed entities and is in selected area
                // This includes both controllable devices (lights, switches) and data-display devices (sensors)
                final deviceAreaId = device['area_id']?.toString();
                final isInSelectedArea =
                    selectedAreaIds.isEmpty ||
                    (deviceAreaId != null &&
                        selectedAreaIds.any(
                          (selectedAreaId) =>
                              selectedAreaId.toString().toLowerCase() ==
                              deviceAreaId.toLowerCase(),
                        ));

                // Also check if it's in the filtered devices list (for weather devices, etc.)
                final isInFilteredDevices = devices.any(
                  (d) => d['id']?.toString() == deviceId,
                );

                // Add device if:
                // 1. It's in the filtered devices list (already passed all filters including should_expose), OR
                // 2. It has exposed entities (sensors, controllable devices) and is in selected area
                if (isInFilteredDevices ||
                    (isInSelectedArea && exposedEntities.isNotEmpty)) {
                  if (viewModel.isSwitchDevice(deviceId)) {
                    switchDevices.add(device);
                  } else {
                    nonSwitchDevices.add(device);
                  }
                }
              }
            }

            // Filter virtual devices by selected areas and add them to appropriate lists
            for (final virtualDevice in virtualDevices) {
              final virtualDeviceAreaId = virtualDevice['area_id']?.toString();

              // If areas are selected, only include virtual devices from selected areas
              // If no areas selected, include all virtual devices
              // Compare area IDs as strings, handling case sensitivity
              final areaMatches =
                  selectedAreaIds.isEmpty ||
                  (virtualDeviceAreaId != null &&
                      selectedAreaIds.any(
                        (selectedAreaId) =>
                            selectedAreaId.toString().toLowerCase() ==
                            virtualDeviceAreaId.toLowerCase(),
                      ));

              if (areaMatches) {
                final originalDeviceId = virtualDevice['id']?.toString() ?? '';
                if (viewModel.isSwitchDevice(originalDeviceId)) {
                  switchDevices.add(virtualDevice);
                } else {
                  nonSwitchDevices.add(virtualDevice);
                }
              }
            }

            // If no devices to show after processing, show empty message
            if (switchDevices.isEmpty && nonSwitchDevices.isEmpty) {
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
                child: Container(
                  padding: EdgeInsets.all(AppSpacing.s32),
                  child: Center(
                    child: Text(
                      selectedAreaIds.isEmpty
                          ? 'Select an area to view devices'
                          : 'No devices found in selected areas',
                      style: AppTextStyles.body(
                        color: AppTheme.textColor.withOpacity(0.6),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
              child: Column(
                children: [
                  // Show all non-switch devices as wide cards
                  ...nonSwitchDevices.asMap().entries.map((entry) {
                    final index = entry.key;
                    final device = entry.value;
                    return Column(
                      children: [
                        _buildDeviceCardFromData(device, isWide: true),
                        if (index < nonSwitchDevices.length - 1 ||
                            switchDevices.isNotEmpty)
                          SizedBox(height: AppSpacing.s12),
                      ],
                    );
                  }),
                  // Grid for switch devices
                  if (switchDevices.isNotEmpty) ...[
                    if (nonSwitchDevices.isNotEmpty)
                      SizedBox(height: AppSpacing.s12),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 1.2,
                            crossAxisSpacing: AppSpacing.s12,
                            mainAxisSpacing: AppSpacing.s12,
                          ),
                      itemCount: switchDevices.length,
                      itemBuilder: (context, i) {
                        return _buildDeviceCardFromData(
                          switchDevices[i],
                          isWide: false,
                        );
                      },
                    ),
                  ],
                  // Test widget - FullSliderWidget
                  if (_showTestWidget) ...[
                    if (nonSwitchDevices.isNotEmpty || switchDevices.isNotEmpty)
                      SizedBox(height: AppSpacing.s20),
                    Builder(
                      builder: (context) {
                        final isDarkMode = AppTheme.isDarkMode;
                        final isNonZero = _testBrightnessValue > 0.0;

                        // Theme-based values when percentage is non-zero
                        // backgroundColor stays the same regardless of percentage
                        final backgroundColor = AppTheme.sliderBackgroundColor;

                        final icon = isNonZero
                            ? (isDarkMode
                                  ? 'assets/images/bulb_slider_on_dark.svg'
                                  : 'assets/images/bulb_slider_on_light.svg')
                            : (isDarkMode
                                  ? 'assets/images/bulb_slider_off_dark.svg'
                                  : 'assets/images/bulb_slider_off_light.svg');

                        final iconBorderColor = isNonZero
                            ? AppTheme.sliderIconBorderColor
                            : AppTheme.sliderZeroIconBorderColor;

                        final iconBorderWidth = isNonZero ? 2.0 : 3.0;

                        final iconBackgroundColor = isNonZero
                            ? AppTheme.sliderIconBackgroundColor
                            : AppTheme.sliderZeroIconBackgroundColor;

                        final textColor = isNonZero
                            ? AppTheme.sliderTextColor
                            : AppTheme.textColor;

                        final textInvColor = isNonZero
                            ? AppTheme.sliderTextInvColor
                            : AppTheme.textColor;

                        final filledColor = AppTheme.sliderFilledColor;
                        // iconColor should be same as iconBorderColor
                        final iconColor = iconBorderColor;

                        return FullSliderWidget(
                          text: 'Device Name',
                          percent: _testBrightnessValue,
                          onChanged: (value) {
                            setState(() {
                              _testBrightnessValue = value;
                            });
                          },
                          icon: icon,
                          iconBorderColor: iconBorderColor,
                          iconBorderWidth: iconBorderWidth,
                          iconBackgroundColor: iconBackgroundColor,
                          backgroundColor: backgroundColor,
                          textColor: textColor,
                          textInvColor: textInvColor,
                          filledColor: filledColor,
                          iconColor: iconColor,
                        );
                      },
                    ),
                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s20,
                      ),
                    ),
                    // Blinds FullSliderWidget
                    Builder(
                      builder: (context) {
                        final isDarkMode = AppTheme.isDarkMode;
                        final isNonZero = _testBlindValue > 0.0;

                        // Theme-based values when percentage is non-zero
                        // backgroundColor stays the same regardless of percentage
                        final backgroundColor = AppTheme.sliderBackgroundColor;

                        final icon = isNonZero
                            ? (isDarkMode
                                  ? 'assets/images/blinds_slider_dark_on.svg'
                                  : 'assets/images/blinds_slider_light_on.svg')
                            : (isDarkMode
                                  ? 'assets/images/blinds_slider_dark_off.svg'
                                  : 'assets/images/blinds_slider_light_off.svg');

                        final iconBorderColor = isNonZero
                            ? AppTheme.sliderIconBorderColor
                            : AppTheme.sliderZeroIconBorderColor;

                        final iconBorderWidth = isNonZero ? 2.0 : 3.0;

                        final iconBackgroundColor = isNonZero
                            ? AppTheme.sliderIconBackgroundColor
                            : AppTheme.sliderZeroIconBackgroundColor;

                        final textColor = isNonZero
                            ? AppTheme.sliderTextColor
                            : AppTheme.textColor;

                        final textInvColor = isNonZero
                            ? AppTheme.sliderTextInvColor
                            : AppTheme.textColor;

                        final filledColor = AppTheme.sliderFilledColor;
                        // iconColor should be same as iconBorderColor
                        final iconColor = iconBorderColor;

                        return FullSliderWidget(
                          text: 'Blind',
                          percent: _testBlindValue,
                          onChanged: (value) {
                            setState(() {
                              _testBlindValue = value;
                            });
                          },
                          icon: icon,
                          iconBorderColor: iconBorderColor,
                          iconBorderWidth: iconBorderWidth,
                          iconBackgroundColor: iconBackgroundColor,
                          backgroundColor: backgroundColor,
                          textColor: textColor,
                          textInvColor: textInvColor,
                          filledColor: filledColor,
                          iconColor: iconColor,
                        );
                      },
                    ),
                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s20,
                      ),
                    ),
                    // Garage FullSliderWidget
                    Builder(
                      builder: (context) {
                        final isDarkMode = AppTheme.isDarkMode;
                        final isNonZero = _testGarageValue > 0.0;

                        // Theme-based values when percentage is non-zero
                        // backgroundColor stays the same regardless of percentage
                        final backgroundColor = AppTheme.sliderBackgroundColor;

                        final icon = isNonZero
                            ? (isDarkMode
                                  ? 'assets/images/garage_slider_dark_on.svg'
                                  : 'assets/images/garage_slider_light_on.svg')
                            : (isDarkMode
                                  ? 'assets/images/garage_slider_dark_off.svg'
                                  : 'assets/images/garage_slider_light_off.svg');

                        final iconBorderColor = isNonZero
                            ? AppTheme.sliderIconBorderColor
                            : AppTheme.sliderZeroIconBorderColor;

                        final iconBorderWidth = isNonZero ? 2.0 : 3.0;

                        final iconBackgroundColor = isNonZero
                            ? AppTheme.sliderIconBackgroundColor
                            : AppTheme.sliderZeroIconBackgroundColor;

                        final textColor = isNonZero
                            ? AppTheme.sliderTextColor
                            : AppTheme.textColor;

                        final textInvColor = isNonZero
                            ? AppTheme.sliderTextInvColor
                            : AppTheme.textColor;

                        final filledColor = AppTheme.sliderFilledColor;
                        // iconColor should be same as iconBorderColor
                        final iconColor = iconBorderColor;

                        return FullSliderWidget(
                          text: 'Garage',
                          percent: _testGarageValue,
                          onChanged: (value) {
                            setState(() {
                              _testGarageValue = value;
                            });
                          },
                          icon: icon,
                          iconBorderColor: iconBorderColor,
                          iconBorderWidth: iconBorderWidth,
                          iconBackgroundColor: iconBackgroundColor,
                          backgroundColor: backgroundColor,
                          textColor: textColor,
                          textInvColor: textInvColor,
                          filledColor: filledColor,
                          iconColor: iconColor,
                        );
                      },
                    ),
                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s20,
                      ),
                    ),
                    // Two switch widgets in a row
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s20,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: SwitchWidget(
                              icon: SvgPicture.asset(
                                _light1IsOn
                                    ? (AppTheme.isDarkMode
                                          ? 'assets/images/bulb_dark_on.svg'
                                          : 'assets/images/bulb_light_on.svg')
                                    : (AppTheme.isDarkMode
                                          ? 'assets/images/bulb_light_on.svg'
                                          : 'assets/images/bulb_light_off.svg'),
                                width: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s32,
                                ),
                                height: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s32,
                                ),
                                colorFilter: ColorFilter.mode(
                                  _light1IsOn
                                      ? AppTheme.switchOnIconColor
                                      : AppTheme.switchOffIconColor,
                                  BlendMode.srcIn,
                                ),
                              ),
                              title: 'light_1',
                              text: _light1IsOn ? 'on' : 'off',
                              isOn: _light1IsOn,
                              onChanged: (value) {
                                setState(() {
                                  _light1IsOn = value;
                                });
                              },
                              backgroundColor: _light1IsOn
                                  ? AppTheme.switchOnBackgroundColor
                                  : AppTheme.switchOffBackgroundColor,
                              borderColor: _light1IsOn
                                  ? AppTheme.switchOnBorderColor
                                  : AppTheme.switchOffBorderColor,
                              borderWidth: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s2,
                              ),
                              titleColor: _light1IsOn
                                  ? AppTheme.switchOnTextColor
                                  : AppTheme.switchOffTextColor,
                              textColor: _light1IsOn
                                  ? AppTheme.switchOnTextColor
                                  : AppTheme.switchOffTextColor,
                              removeOuterPadding: true,
                            ),
                          ),
                          SizedBox(
                            width: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s12,
                            ),
                          ),
                          Expanded(
                            child: SwitchWidget(
                              icon: SvgPicture.asset(
                                !_garageDoorIsOpen
                                    ? (AppTheme.isDarkMode
                                          ? 'assets/images/lock_dark_open.svg'
                                          : 'assets/images/lock_light_open.svg')
                                    : (AppTheme.isDarkMode
                                          ? 'assets/images/lock_dark_close.svg'
                                          : 'assets/images/lock_light_close.svg'),
                                width: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s32,
                                ),
                                height: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s32,
                                ),
                                colorFilter: ColorFilter.mode(
                                  _garageDoorIsOpen
                                      ? AppTheme.switchOnIconColor
                                      : AppTheme.switchOffIconColor,
                                  BlendMode.srcIn,
                                ),
                              ),
                              title: 'garage door',
                              text: _garageDoorIsOpen ? 'unlocked' : 'locked',
                              isOn: _garageDoorIsOpen,
                              onChanged: (value) {
                                setState(() {
                                  _garageDoorIsOpen = value;
                                });
                              },
                              backgroundColor: _garageDoorIsOpen
                                  ? AppTheme.switchOnBackgroundColor
                                  : AppTheme.switchOffBackgroundColor,
                              borderColor: _garageDoorIsOpen
                                  ? AppTheme.switchOnBorderColor
                                  : AppTheme.switchOffBorderColor,
                              borderWidth: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s2,
                              ),
                              titleColor: _garageDoorIsOpen
                                  ? AppTheme.switchOnTextColor
                                  : AppTheme.switchOffTextColor,
                              textColor: _garageDoorIsOpen
                                  ? AppTheme.switchOnTextColor
                                  : AppTheme.switchOffTextColor,
                              removeOuterPadding: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  // Get icon for sensor based on device class
  IconData _getSensorIcon(String deviceClass) {
    switch (deviceClass.toLowerCase()) {
      case 'temperature':
        return Icons.thermostat;
      case 'humidity':
        return Icons.water_drop;
      case 'battery':
        return Icons.battery_std;
      case 'pressure':
        return Icons.speed;
      case 'illuminance':
      case 'light':
        return Icons.light_mode;
      case 'motion':
        return Icons.directions_run;
      case 'door':
      case 'window':
        return Icons.door_front_door;
      case 'smoke':
        return Icons.smoke_free;
      case 'gas':
        return Icons.air;
      case 'power':
      case 'energy':
        return Icons.bolt;
      case 'co2':
        return Icons.co2;
      default:
        return Icons.sensors;
    }
  }

  // Get icon for weather condition or sensor name
  IconData _getWeatherIcon(String? name, String deviceClass) {
    // Check if this is a weather condition
    if (name?.toLowerCase() == 'condition') {
      return Icons.wb_sunny; // Weather condition icon
    }

    // Check if this is wind speed
    if (name?.toLowerCase().contains('wind') == true) {
      return Icons.air;
    }

    // Fall back to device class icon
    return _getSensorIcon(deviceClass);
  }

  // Get weather condition icon based on condition string
  IconData _getWeatherConditionIcon(String? condition) {
    if (condition == null) return Icons.wb_sunny;

    final cond = condition.toLowerCase();
    if (cond.contains('sunny') || cond.contains('clear')) {
      return Icons.wb_sunny;
    } else if (cond.contains('partly') && cond.contains('cloudy')) {
      return Icons.wb_cloudy; // Partly cloudy - shows cloud with sun
    } else if (cond.contains('cloudy')) {
      return Icons.cloud_outlined;
    } else if (cond.contains('rain')) {
      return Icons.grain;
    } else if (cond.contains('snow')) {
      return Icons.ac_unit;
    } else if (cond.contains('fog') || cond.contains('mist')) {
      return Icons.blur_on;
    } else if (cond.contains('wind')) {
      return Icons.air;
    }
    return Icons.wb_cloudy; // Default
  }

  // Get color for sensor icon
  Color _getSensorIconColor(String deviceClass, bool isDarkMode) {
    switch (deviceClass.toLowerCase()) {
      case 'temperature':
        return isDarkMode ? const Color(0xFFFF6B6B) : const Color(0xFFE63946);
      case 'humidity':
        return isDarkMode ? const Color(0xFF4A90E2) : const Color(0xFF1E88E5);
      case 'battery':
        return isDarkMode ? const Color(0xFF4CAF50) : const Color(0xFF2E7D32);
      case 'motion':
        return isDarkMode ? const Color(0xFFFFA726) : const Color(0xFFF57C00);
      case 'pressure':
        return isDarkMode ? const Color(0xFF9C27B0) : const Color(0xFF7B1FA2);
      default:
        return AppTheme.deviceCardText.withOpacity(0.9);
    }
  }

  // Get color for weather icon
  Color _getWeatherIconColor(
    String? name,
    String deviceClass,
    bool isDarkMode,
  ) {
    // Weather condition icon
    if (name?.toLowerCase() == 'condition') {
      return isDarkMode ? const Color(0xFFFFD700) : const Color(0xFFFFA500);
    }

    // Wind icon
    if (name?.toLowerCase().contains('wind') == true) {
      return isDarkMode ? const Color(0xFF87CEEB) : const Color(0xFF4682B4);
    }

    // Fall back to device class color
    return _getSensorIconColor(deviceClass, isDarkMode);
  }

  Widget _buildDeviceCardFromData(
    Map<String, dynamic> deviceData, {
    bool isWide = false,
  }) {
    final isDarkMode = AppTheme.isDarkMode;

    // Check if this is a virtual device (created for individual light entities)
    final isVirtual = deviceData['_is_virtual'] == true;
    final virtualLightEntityName = deviceData['_light_entity_name']?.toString();

    // For virtual devices, use the light entity name; otherwise use device name
    final deviceName = isVirtual && virtualLightEntityName != null
        ? virtualLightEntityName
        : (deviceData['name_by_user']?.toString() ??
              deviceData['name']?.toString() ??
              'Unknown Device');

    final manufacturer = deviceData['manufacturer']?.toString() ?? '';
    final model = deviceData['model']?.toString() ?? '';
    final deviceDisplayType = model.isNotEmpty && manufacturer.isNotEmpty
        ? '$manufacturer $model'
        : (model.isNotEmpty
              ? model
              : manufacturer.isNotEmpty
              ? manufacturer
              : 'Device');
    final deviceId = deviceData['id']?.toString() ?? '';

    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        // Get sensor values for this device (using should_expose)
        final sensorValues = viewModel.getSensorValuesForDevice(deviceId);
        final isWeather = viewModel.isWeatherDevice(deviceId);

        // Get weather-specific data
        final weatherCondition = isWeather
            ? viewModel.getWeatherCondition(deviceId)
            : null;
        final weatherEntityName = isWeather
            ? viewModel.getWeatherEntityName(deviceId)
            : null;
        final displayName = isWeather && weatherEntityName != null
            ? '$deviceName $weatherEntityName'
            : deviceName;

        // Extract temperature and humidity for weather devices
        String? temperature;
        String? temperatureUnit;
        String? humidity;
        for (final sensor in sensorValues) {
          final name = sensor['name']?.toString().toLowerCase() ?? '';
          if (name == 'temperature') {
            temperature = sensor['value']?.toString();
            temperatureUnit = sensor['unit']?.toString();
          } else if (name == 'humidity') {
            humidity = sensor['value']?.toString();
          }
        }

        // Check if this is a virtual device (created for individual light entities)
        final isVirtual = deviceData['_is_virtual'] == true;
        final virtualLightEntityId = deviceData['_light_entity_id']?.toString();
        final virtualLightEntityName = deviceData['_light_entity_name']
            ?.toString();

        // Get device type and primary entity ID
        final deviceType = viewModel.getDeviceType(deviceId);
        String? primaryEntityId;

        // For virtual devices, use the specific light entity ID
        if (isVirtual && virtualLightEntityId != null) {
          primaryEntityId = virtualLightEntityId;
        } else {
          primaryEntityId = viewModel.getPrimaryEntityId(deviceId);
        }

        // Get exposed entities directly to check entity details
        final exposedEntities = viewModel.getExposedEntitiesForDevice(deviceId);

        // Get device capabilities for the dialog (still needed for long press)
        final capabilities = viewModel.getDeviceCapabilities(deviceId);

        // Search through exposed entities to find switch/light entities
        // Check entity_id directly instead of relying on capabilities categorization
        String? effectivePrimaryEntityId;

        // For virtual devices, use the virtual light entity ID directly
        if (isVirtual && virtualLightEntityId != null) {
          effectivePrimaryEntityId = virtualLightEntityId;
        } else {
          // For normal devices, find the primary entity
          for (final entity in exposedEntities) {
            final entityId = entity['entity_id']?.toString();
            if (entityId != null) {
              if (entityId.startsWith('switch.')) {
                if (effectivePrimaryEntityId == null) {
                  effectivePrimaryEntityId = entityId;
                }
              } else if (entityId.startsWith('light.') &&
                  effectivePrimaryEntityId == null) {
                effectivePrimaryEntityId = entityId;
              } else if (entityId.startsWith('lock.') &&
                  effectivePrimaryEntityId == null) {
                effectivePrimaryEntityId = entityId;
              }
            }
          }

          // If still null, check if primaryEntityId is a switch/light/lock entity
          if (effectivePrimaryEntityId == null &&
              primaryEntityId != null &&
              (primaryEntityId.startsWith('switch.') ||
                  primaryEntityId.startsWith('light.') ||
                  primaryEntityId.startsWith('lock.'))) {
            effectivePrimaryEntityId = primaryEntityId;
          }
        }

        // Add logging for capabilities
        if (kDebugMode) {
          print('Device: $deviceName (ID: $deviceId)');
          print('Capabilities: $capabilities');
          print(
            'Exposed entities: ${exposedEntities.map((e) => e['entity_id']?.toString()).toList()}',
          );
          print('Effective primary entity ID: $effectivePrimaryEntityId');
        }

        // Check if the effective entity ID indicates it's a switch, light, or lock
        final isEntitySwitchOrLightOrLock =
            effectivePrimaryEntityId != null &&
            (effectivePrimaryEntityId.startsWith('switch.') ||
                effectivePrimaryEntityId.startsWith('light.') ||
                effectivePrimaryEntityId.startsWith('lock.'));

        // Show widgets if we have a valid switch/light/lock entity ID
        // This ensures we only show controls when we can actually control the device
        final shouldShowSwitchWidgets =
            effectivePrimaryEntityId != null && isEntitySwitchOrLightOrLock;

        return InkWell(
          onTap: () {
            if (deviceType == 'light' && primaryEntityId != null) {
              _showLightControlDialog(
                context,
                primaryEntityId,
                deviceName,
                viewModel,
              );
            }
            // Removed capabilities dialog from tap - now opens on long press
          },
          onLongPress: () {
            if (capabilities.isNotEmpty) {
              _showDeviceCapabilitiesDialog(
                context,
                deviceId,
                deviceName,
                capabilities,
              );
            }
          },
          borderRadius: BorderRadius.circular(AppSpacing.s16),
          child: Builder(
            builder: (context) {
              // Check if we should show switch widgets to determine background
              final showWidgets =
                  shouldShowSwitchWidgets && effectivePrimaryEntityId != null;
              return Container(
                decoration: BoxDecoration(
                  color: showWidgets
                      ? Colors.transparent
                      : AppTheme.deviceCardBackground,
                  borderRadius: BorderRadius.circular(AppSpacing.s16),
                ),
                padding: EdgeInsets.all(AppSpacing.s16),
                child: isWide
                    ? deviceType == 'weather' && weatherCondition != null
                          ? _buildWeatherCard(
                              weatherCondition: weatherCondition,
                              displayName: displayName,
                              temperature: temperature,
                              temperatureUnit: temperatureUnit,
                              humidity: humidity,
                              isDarkMode: isDarkMode,
                            )
                          : deviceType == 'media_player' &&
                                primaryEntityId != null
                          ? _buildMediaPlayerCard(
                              deviceName: deviceName,
                              entityId: primaryEntityId!,
                              viewModel: viewModel,
                            )
                          : shouldShowSwitchWidgets &&
                                effectivePrimaryEntityId != null
                          ? _buildSwitchLightWidgets(
                              entityId: effectivePrimaryEntityId!,
                              deviceName: deviceName,
                              deviceType: deviceType,
                              viewModel: viewModel,
                              isWide: true,
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SvgPicture.asset(
                                  'assets/images/dev_blub_1.svg',
                                  width: AppSpacing.s24,
                                  height: AppSpacing.s24,
                                  colorFilter: ColorFilter.mode(
                                    isDarkMode
                                        ? const Color(0xFFACF2C8)
                                        : const Color(0xFF256A49),
                                    BlendMode.srcIn,
                                  ),
                                ),
                                SizedBox(width: AppSpacing.s12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        deviceName,
                                        style: AppTextStyles.body(
                                          color: AppTheme.deviceCardText,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      SizedBox(height: AppSpacing.s4),
                                      // Display sensor values if available
                                      if (sensorValues.isNotEmpty) ...[
                                        SizedBox(height: AppSpacing.s8),
                                        ...sensorValues.take(2).map((sensor) {
                                          final sensorName =
                                              sensor['name']?.toString() ??
                                              sensor['device_class']
                                                  ?.toString() ??
                                              'Sensor';
                                          final sensorValue =
                                              sensor['value']?.toString() ?? '';
                                          final sensorUnit =
                                              sensor['unit']?.toString() ?? '';
                                          final deviceClass =
                                              sensor['device_class']
                                                  ?.toString() ??
                                              '';
                                          final displayValue =
                                              sensorUnit.isNotEmpty
                                              ? '$sensorValue $sensorUnit'
                                              : sensorValue;

                                          return Padding(
                                            padding: EdgeInsets.only(
                                              bottom: AppSpacing.s6,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  _getWeatherIcon(
                                                    sensorName,
                                                    deviceClass,
                                                  ),
                                                  size: 16,
                                                  color: _getWeatherIconColor(
                                                    sensorName,
                                                    deviceClass,
                                                    isDarkMode,
                                                  ),
                                                ),
                                                SizedBox(width: AppSpacing.s8),
                                                Expanded(
                                                  child: Text(
                                                    '$sensorName $displayValue',
                                                    style:
                                                        AppTextStyles.bodySmall(
                                                          color: AppTheme
                                                              .deviceCardText
                                                              .withOpacity(0.9),
                                                        ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        }).toList(),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            )
                    : deviceType == 'media_player' && primaryEntityId != null
                    ? _buildMediaPlayerCard(
                        deviceName: deviceName,
                        entityId: primaryEntityId!,
                        viewModel: viewModel,
                      )
                    : shouldShowSwitchWidgets &&
                          effectivePrimaryEntityId != null
                    ? _buildSwitchLightWidgets(
                        entityId: effectivePrimaryEntityId!,
                        deviceName: deviceName,
                        deviceType: deviceType,
                        viewModel: viewModel,
                        isWide: false,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SvgPicture.asset(
                            'assets/images/dev_blub_1.svg',
                            width: AppSpacing.s24,
                            height: AppSpacing.s24,
                            colorFilter: ColorFilter.mode(
                              isDarkMode
                                  ? const Color(0xFFACF2C8)
                                  : const Color(0xFF256A49),
                              BlendMode.srcIn,
                            ),
                          ),
                          SizedBox(height: AppSpacing.s8),
                          Text(
                            deviceName,
                            style: AppTextStyles.body(
                              color: AppTheme.deviceCardText,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: AppSpacing.s4),
                          Text(
                            deviceDisplayType,
                            style: AppTextStyles.bodySmall(
                              color: AppTheme.deviceCardText.withOpacity(0.8),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          // Display sensor values if available
                          if (sensorValues.isNotEmpty) ...[
                            SizedBox(height: AppSpacing.s8),
                            ...sensorValues.take(3).map((sensor) {
                              final sensorName =
                                  sensor['name']?.toString() ??
                                  sensor['device_class']?.toString() ??
                                  'Sensor';
                              final sensorValue =
                                  sensor['value']?.toString() ?? '';
                              final sensorUnit =
                                  sensor['unit']?.toString() ?? '';
                              final deviceClass =
                                  sensor['device_class']?.toString() ?? '';
                              final displayValue = sensorUnit.isNotEmpty
                                  ? '$sensorValue $sensorUnit'
                                  : sensorValue;

                              return Padding(
                                padding: EdgeInsets.only(bottom: AppSpacing.s6),
                                child: Row(
                                  children: [
                                    Icon(
                                      _getWeatherIcon(sensorName, deviceClass),
                                      size: 16,
                                      color: _getWeatherIconColor(
                                        sensorName,
                                        deviceClass,
                                        isDarkMode,
                                      ),
                                    ),
                                    SizedBox(width: AppSpacing.s8),
                                    Expanded(
                                      child: Text(
                                        '$sensorName $displayValue',
                                        style: AppTextStyles.bodySmall(
                                          color: AppTheme.deviceCardText
                                              .withOpacity(0.9),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ],
                        ],
                      ),
              );
            },
          ),
        );
      },
    );
  }

  // Helper method to call device service
  // Matches the behavior of device capabilities dialog for consistent state updates
  Future<bool> _callDeviceService(
    BuildContext context,
    DashboardViewModel viewModel,
    String domain,
    String service,
    String entityId,
  ) async {
    // Set loading state
    setState(() {
      _loadingEntities[entityId] = true;
    });

    var success = false;
    try {
      if (domain == 'light') {
        success = await viewModel.callLightService(entityId, service);
      } else if (domain == 'switch') {
        success = await viewModel.callSwitchService(entityId, service);
      } else if (domain == 'lock') {
        success = await viewModel.callLockService(entityId, service);
      }

      if (success) {
        // Wait for Home Assistant to process the state change
        // Then refresh states multiple times to ensure we get the updated state
        // This matches the behavior in device capabilities dialog
        await Future.delayed(const Duration(milliseconds: 500));
        await viewModel.refreshStates();

        // Check state and refresh again if needed (with retries)
        for (int i = 0; i < 3; i++) {
          await Future.delayed(const Duration(milliseconds: 300));
          await viewModel.refreshStates();
        }
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to $service $domain'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } finally {
      // Clear loading state
      if (mounted) {
        setState(() {
          _loadingEntities[entityId] = false;
        });
      }
    }

    return success;
  }

  // Build switch/light/lock widgets for device cards
  Widget _buildSwitchLightWidgets({
    required String entityId,
    required String deviceName,
    required String deviceType,
    required DashboardViewModel viewModel,
    required bool isWide,
  }) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, child) {
        final state = viewModel.getEntityState(entityId);
        final isLoading = _loadingEntities[entityId] ?? false;

        // Determine domain based on entity ID prefix or device type
        final domain = entityId.startsWith('light.')
            ? 'light'
            : (entityId.startsWith('lock.')
                  ? 'lock'
                  : (entityId.startsWith('switch.')
                        ? 'switch'
                        : (deviceType == 'light' ? 'light' : 'switch')));

        // For lock devices, check state differently (locked/unlocked)
        final bool isOn;
        final String statusText;
        if (domain == 'lock') {
          final lockState = state?['state']?.toString() ?? 'unknown';
          isOn = lockState == 'unlocked';
          statusText = isOn ? 'unlocked' : 'locked';

          // Log lock capabilities
          if (kDebugMode) {
            print('Lock device: $deviceName');
            print('Lock entity ID: $entityId');
            print('Lock state: $lockState');
            print('Lock state map: $state');
            print('Lock attributes: ${state?['attributes']}');
          }
        } else {
          isOn = state?['state']?.toString() == 'on';
          statusText = isOn ? 'on' : 'off';
        }

        // Determine icon based on domain
        Widget iconWidget;
        if (domain == 'lock') {
          // Use lock SVG icons
          final isDarkMode = AppTheme.isDarkMode;
          iconWidget = SvgPicture.asset(
            isOn
                ? (isDarkMode
                      ? 'assets/images/lock_dark_open.svg'
                      : 'assets/images/lock_light_open.svg')
                : (isDarkMode
                      ? 'assets/images/lock_dark_close.svg'
                      : 'assets/images/lock_light_close.svg'),
            width: ResponsiveUtils.getResponsiveIconSize(context, 32),
            height: ResponsiveUtils.getResponsiveIconSize(context, 32),
            colorFilter: ColorFilter.mode(
              isOn ? AppTheme.switchOnIconColor : AppTheme.switchOffIconColor,
              BlendMode.srcIn,
            ),
          );
        } else {
          // Use Material icons for light/switch
          final IconData switchIcon = domain == 'light'
              ? (isOn ? Icons.lightbulb : Icons.lightbulb_outline)
              : (isOn ? Icons.toggle_on : Icons.toggle_off);
          iconWidget = Icon(
            switchIcon,
            size: ResponsiveUtils.getResponsiveIconSize(context, 32),
            color: isOn
                ? AppTheme.switchOnIconColor
                : AppTheme.switchOffIconColor,
          );
        }

        // Show only SwitchWidget (on/off), no ToggleWidget
        // Loading overlay should only cover the SwitchWidget, not the entire Row
        // Use a key to maintain widget identity and consistent sizing
        return Row(
          children: [
            Expanded(
              child: Stack(
                children: [
                  // SwitchWidget - always rendered to maintain consistent size
                  // Wrap in SizedBox to maintain consistent width during updates
                  SizedBox(
                    width: double.infinity,
                    child: Opacity(
                      opacity: isLoading ? 0.5 : 1.0,
                      child: SwitchWidget(
                        key: ValueKey('switch_$entityId'),
                        icon: iconWidget,
                        title: deviceName,
                        text: statusText,
                        isOn: isOn,
                        onChanged: isLoading
                            ? (value) {}
                            : (value) {
                                // For lock devices, use lock/unlock services
                                if (domain == 'lock') {
                                  _callDeviceService(
                                    context,
                                    viewModel,
                                    domain,
                                    value ? 'unlock' : 'lock',
                                    entityId,
                                  );
                                } else {
                                  _callDeviceService(
                                    context,
                                    viewModel,
                                    domain,
                                    value ? 'turn_on' : 'turn_off',
                                    entityId,
                                  );
                                }
                              },
                        backgroundColor: isOn
                            ? AppTheme.switchOnBackgroundColor
                            : AppTheme.switchOffBackgroundColor,
                        borderColor: isOn
                            ? AppTheme.switchOnBorderColor
                            : AppTheme.switchOffBorderColor,
                        borderWidth: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s2,
                        ),
                        titleColor: isOn
                            ? AppTheme.switchOnTextColor
                            : AppTheme.switchOffTextColor,
                        textColor: isOn
                            ? AppTheme.switchOnTextColor
                            : AppTheme.switchOffTextColor,
                        removeOuterPadding: true,
                      ),
                    ),
                  ),
                  // Loading overlay - covers the entire SwitchWidget area with exact same size
                  if (isLoading)
                    Positioned.fill(
                      child: AbsorbPointer(
                        child: Stack(
                          children: [
                            // Semi-transparent overlay
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.3),
                                borderRadius: BorderRadius.circular(
                                  ResponsiveUtils.getResponsiveSpacing(
                                    context,
                                    AppSpacing.s16,
                                  ),
                                ),
                              ),
                            ),
                            // Container matching SwitchWidget decoration exactly
                            Container(
                              decoration: BoxDecoration(
                                color: (isOn
                                    ? AppTheme.switchOnBackgroundColor
                                    : AppTheme.switchOffBackgroundColor),
                                borderRadius: BorderRadius.circular(
                                  ResponsiveUtils.getResponsiveSpacing(
                                    context,
                                    AppSpacing.s16,
                                  ),
                                ),
                                border: Border.all(
                                  color: (isOn
                                      ? AppTheme.switchOnBorderColor
                                      : AppTheme.switchOffBorderColor),
                                  width: ResponsiveUtils.getResponsiveSpacing(
                                    context,
                                    AppSpacing.s2,
                                  ),
                                ),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircularProgressIndicator(
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        AppTheme.textColor,
                                      ),
                                    ),
                                    SizedBox(
                                      height:
                                          ResponsiveUtils.getResponsiveSpacing(
                                            context,
                                            AppSpacing.s8,
                                          ),
                                    ),
                                    Text(
                                      'Updating...',
                                      style: AppTextStyles.bodySmall(
                                        color: AppTheme.textColor,
                                      ),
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
            ),
            // Leave space where toggle widget was
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
            ),
            Expanded(child: SizedBox()),
          ],
        );
      },
    );
  }

  // Build media player card
  Widget _buildMediaPlayerCard({
    required String deviceName,
    required String entityId,
    required DashboardViewModel viewModel,
  }) {
    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        final state = viewModel.getEntityState(entityId);
        final attributes = state?['attributes'] as Map<String, dynamic>? ?? {};
        final mediaTitle = attributes['media_title']?.toString() ?? '';
        final mediaArtist = attributes['media_artist']?.toString() ?? '';
        final appName = attributes['app_name']?.toString() ?? '';
        final isPlaying = state?['state']?.toString() == 'playing';

        // Get supported features from entity attributes (bitmask)
        // Following frontend approach: uses supported_features from entity state
        final supportedFeatures = attributes['supported_features'] as int? ?? 0;

        // MediaPlayerEntityFeature constants from frontend:
        // PAUSE = 1, SEEK = 2, VOLUME_SET = 4, VOLUME_MUTE = 8,
        // PREVIOUS_TRACK = 16, NEXT_TRACK = 32, TURN_ON = 128, TURN_OFF = 256,
        // PLAY_MEDIA = 512, VOLUME_STEP = 1024, SELECT_SOURCE = 2048,
        // STOP = 4096, CLEAR_PLAYLIST = 8192, PLAY = 16384
        final bool supportsPlay = (supportedFeatures & 16384) != 0; // PLAY
        final bool supportsPause = (supportedFeatures & 1) != 0; // PAUSE
        final bool supportsStop = (supportedFeatures & 4096) != 0; // STOP
        final bool supportsPreviousTrack =
            (supportedFeatures & 16) != 0; // PREVIOUS_TRACK
        final bool supportsNextTrack =
            (supportedFeatures & 32) != 0; // NEXT_TRACK
        final bool supportsTurnOn = (supportedFeatures & 128) != 0; // TURN_ON
        final bool supportsTurnOff = (supportedFeatures & 256) != 0; // TURN_OFF
        final bool supportsVolumeSet =
            (supportedFeatures & 4) != 0; // VOLUME_SET
        final bool supportsVolumeMute =
            (supportedFeatures & 8) != 0; // VOLUME_MUTE
        final bool supportsVolumeStep =
            (supportedFeatures & 1024) != 0; // VOLUME_STEP

        // Display media info - prefer app_name, then media_title, then media_artist
        final mediaInfo = appName.isNotEmpty
            ? appName
            : (mediaTitle.isNotEmpty
                  ? mediaTitle
                  : (mediaArtist.isNotEmpty ? mediaArtist : 'No media'));

        // Get device ID from entity
        final deviceId = viewModel.getDeviceIdFromEntityId(entityId);

        // Check if this is an Android TV Remote (has both media_player and remote entities)
        final isAndroidTV =
            deviceId != null && viewModel.isAndroidTVRemote(deviceId);
        final remoteEntityId = isAndroidTV
            ? viewModel.getFirstRemoteEntityId(deviceId)
            : null;

        // Get available commands from remote entity if it's Android TV
        // Check what commands are actually available from the remote entity attributes
        List<String>? availableRemoteCommands;
        bool remoteSupportsPower = false;
        bool remoteSupportsPlay = false;
        bool remoteSupportsPause = false;
        bool remoteSupportsStop = false;
        bool remoteSupportsNext = false;
        bool remoteSupportsPrevious = false;

        if (isAndroidTV && remoteEntityId != null) {
          final remoteState = viewModel.getEntityState(remoteEntityId);
          final remoteAttributes =
              remoteState?['attributes'] as Map<String, dynamic>? ?? {};

          // Try different attribute names that might contain commands
          if (remoteAttributes.containsKey('commands')) {
            final commands = remoteAttributes['commands'] as List<dynamic>?;
            if (commands != null) {
              availableRemoteCommands = commands.map((cmd) {
                if (cmd is String) return cmd.toUpperCase();
                if (cmd is Map) {
                  return (cmd['command']?.toString() ??
                          cmd['key']?.toString() ??
                          cmd.toString())
                      .toUpperCase();
                }
                return cmd.toString().toUpperCase();
              }).toList();
            }
          } else if (remoteAttributes.containsKey('command_list')) {
            final commands = remoteAttributes['command_list'] as List<dynamic>?;
            if (commands != null) {
              availableRemoteCommands = commands
                  .map((cmd) => cmd.toString().toUpperCase())
                  .toList();
            }
          } else if (remoteAttributes.containsKey('available_commands')) {
            final commands =
                remoteAttributes['available_commands'] as List<dynamic>?;
            if (commands != null) {
              availableRemoteCommands = commands
                  .map((cmd) => cmd.toString().toUpperCase())
                  .toList();
            }
          }

          // Check which remote commands are available (don't hardcode)
          if (availableRemoteCommands != null) {
            remoteSupportsPower =
                availableRemoteCommands.contains('POWER') ||
                availableRemoteCommands.contains('KEYCODE_POWER');
            remoteSupportsPlay =
                availableRemoteCommands.contains('MEDIA_PLAY') ||
                availableRemoteCommands.contains('KEYCODE_MEDIA_PLAY');
            remoteSupportsPause =
                availableRemoteCommands.contains('MEDIA_PAUSE') ||
                availableRemoteCommands.contains('KEYCODE_MEDIA_PAUSE');
            remoteSupportsStop =
                availableRemoteCommands.contains('MEDIA_STOP') ||
                availableRemoteCommands.contains('KEYCODE_MEDIA_STOP');
            remoteSupportsNext =
                availableRemoteCommands.contains('MEDIA_NEXT') ||
                availableRemoteCommands.contains('KEYCODE_MEDIA_NEXT');
            remoteSupportsPrevious =
                availableRemoteCommands.contains('MEDIA_PREVIOUS') ||
                availableRemoteCommands.contains('KEYCODE_MEDIA_PREVIOUS');
          } else {
            // If commands list not available, assume Android TV Remote supports common commands
            // This is a fallback - ideally commands should be available from entity attributes
            remoteSupportsPower = true;
            remoteSupportsPlay = true;
            remoteSupportsPause = true;
            remoteSupportsStop = true;
            remoteSupportsNext = true;
            remoteSupportsPrevious = true;
          }
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header with device name and TV icon
            Row(
              children: [
                Icon(
                  Icons.tv,
                  color: AppTheme.deviceCardText,
                  size: AppSpacing.s20,
                ),
                SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: Text(
                    deviceName,
                    style: AppTextStyles.body(color: AppTheme.deviceCardText),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.more_vert,
                    color: AppTheme.deviceCardText,
                    size: AppSpacing.s20,
                  ),
                  onPressed: () {
                    // Show capabilities dialog
                    if (deviceId != null) {
                      final capabilities = viewModel.getDeviceCapabilities(
                        deviceId,
                      );
                      if (capabilities.isNotEmpty) {
                        _showDeviceCapabilitiesDialog(
                          context,
                          deviceId,
                          deviceName,
                          capabilities,
                        );
                      }
                    }
                  },
                ),
              ],
            ),
            SizedBox(height: AppSpacing.s16),
            // Media info section
            Container(
              padding: EdgeInsets.all(AppSpacing.s12),
              decoration: BoxDecoration(
                color: AppTheme.serverCardBackground,
                borderRadius: BorderRadius.circular(AppSpacing.s8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.music_note,
                    color: AppTheme.deviceCardText.withValues(alpha: 0.7),
                    size: AppSpacing.s16,
                  ),
                  SizedBox(width: AppSpacing.s8),
                  Expanded(
                    child: Text(
                      mediaInfo,
                      style: AppTextStyles.bodySmall(
                        color: AppTheme.deviceCardText.withValues(alpha: 0.9),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: AppSpacing.s16),
            // Media controls
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Power - show if device supports turn_on/turn_off or remote supports POWER
                if ((!isAndroidTV && (supportsTurnOn || supportsTurnOff)) ||
                    (isAndroidTV && remoteSupportsPower))
                  _buildMediaControlButton(
                    icon: Icons.power_settings_new,
                    onTap: () {
                      if (isAndroidTV &&
                          remoteEntityId != null &&
                          remoteSupportsPower) {
                        // For Android TV Remote, use POWER toggle command
                        _callRemoteService(remoteEntityId!, 'POWER', viewModel);
                      } else if (supportsTurnOn || supportsTurnOff) {
                        // For regular media players (including HomeKit), check current state and toggle
                        // HomeKit TVs use media_player.turn_off/turn_on (same as web interface)
                        final currentState =
                            state?['state']?.toString().toLowerCase() ?? 'off';
                        final isOff =
                            currentState == 'off' ||
                            currentState == 'unavailable' ||
                            currentState == 'idle';
                        final service = isOff ? 'turn_on' : 'turn_off';
                        _callMediaPlayerService(entityId, service, viewModel);
                      }
                    },
                  ),
                // Previous - show if device supports previous track or remote supports MEDIA_PREVIOUS
                if ((!isAndroidTV && supportsPreviousTrack) ||
                    (isAndroidTV && remoteSupportsPrevious))
                  _buildMediaControlButton(
                    icon: Icons.skip_previous,
                    onTap: () {
                      if (isAndroidTV &&
                          remoteEntityId != null &&
                          remoteSupportsPrevious) {
                        _callRemoteService(
                          remoteEntityId!,
                          'MEDIA_PREVIOUS',
                          viewModel,
                        );
                      } else if (supportsPreviousTrack) {
                        _callMediaPlayerService(
                          entityId,
                          'media_previous_track',
                          viewModel,
                        );
                      }
                    },
                  ),
                // Play/Pause controls - show based on actual capabilities
                if (isAndroidTV && remoteEntityId != null) ...[
                  // For Android TV Remote: Show separate Play and Pause buttons if supported
                  if (remoteSupportsPlay)
                    _buildMediaControlButton(
                      icon: Icons.play_arrow,
                      onTap: () => _callRemoteService(
                        remoteEntityId!,
                        'MEDIA_PLAY',
                        viewModel,
                      ),
                    ),
                  if (remoteSupportsPause)
                    _buildMediaControlButton(
                      icon: Icons.pause,
                      onTap: () => _callRemoteService(
                        remoteEntityId!,
                        'MEDIA_PAUSE',
                        viewModel,
                      ),
                    ),
                ]
                // For regular media players: Show Play/Pause toggle based on supported_features
                else if (supportsPlay || supportsPause)
                  _buildMediaControlButton(
                    icon: isPlaying ? Icons.pause : Icons.play_arrow,
                    onTap: () => _callMediaPlayerService(
                      entityId,
                      isPlaying ? 'media_pause' : 'media_play',
                      viewModel,
                    ),
                  ),
                // Stop - show if device supports stop or remote supports MEDIA_STOP
                if ((!isAndroidTV && supportsStop) ||
                    (isAndroidTV && remoteSupportsStop))
                  _buildMediaControlButton(
                    icon: Icons.stop,
                    onTap: () {
                      if (isAndroidTV &&
                          remoteEntityId != null &&
                          remoteSupportsStop) {
                        _callRemoteService(
                          remoteEntityId!,
                          'MEDIA_STOP',
                          viewModel,
                        );
                      } else if (supportsStop) {
                        _callMediaPlayerService(
                          entityId,
                          'media_stop',
                          viewModel,
                        );
                      }
                    },
                  ),
                // Next - show if device supports next track or remote supports MEDIA_NEXT
                if ((!isAndroidTV && supportsNextTrack) ||
                    (isAndroidTV && remoteSupportsNext))
                  _buildMediaControlButton(
                    icon: Icons.skip_next,
                    onTap: () {
                      if (isAndroidTV &&
                          remoteEntityId != null &&
                          remoteSupportsNext) {
                        _callRemoteService(
                          remoteEntityId!,
                          'MEDIA_NEXT',
                          viewModel,
                        );
                      } else if (supportsNextTrack) {
                        _callMediaPlayerService(
                          entityId,
                          'media_next_track',
                          viewModel,
                        );
                      }
                    },
                  ),
                // Cast
                _buildMediaControlButton(
                  icon: Icons.cast,
                  onTap: () {
                    // Show capabilities dialog for more options
                    if (deviceId != null) {
                      final capabilities = viewModel.getDeviceCapabilities(
                        deviceId,
                      );
                      if (capabilities.isNotEmpty) {
                        _showDeviceCapabilitiesDialog(
                          context,
                          deviceId,
                          deviceName,
                          capabilities,
                        );
                      }
                    }
                  },
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildMediaControlButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppTheme.serverCardBackground,
          shape: BoxShape.circle,
          border: Border.all(
            color: AppTheme.deviceCardText.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
        child: Icon(icon, color: AppTheme.deviceCardText, size: AppSpacing.s20),
      ),
    );
  }

  Future<void> _callMediaPlayerService(
    String entityId,
    String service,
    DashboardViewModel viewModel,
  ) async {
    final success = await viewModel.callMediaPlayerService(entityId, service);

    if (!success && context.mounted) {
      // Show error message if service call failed
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to execute $service on $entityId'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // Helper method to find the correct remote command from available commands
  String? _findRemoteCommand(
    List<String>? availableCommands,
    List<String> possibleNames,
  ) {
    if (availableCommands == null || availableCommands.isEmpty) {
      // If no available commands, return the first possible name as fallback
      return possibleNames.isNotEmpty ? possibleNames.first : null;
    }

    // Try to find a matching command (case-insensitive)
    for (final possibleName in possibleNames) {
      final found = availableCommands.firstWhere(
        (cmd) => cmd.toUpperCase() == possibleName.toUpperCase(),
        orElse: () => '',
      );
      if (found.isNotEmpty) {
        return found; // Return the exact command as it appears in the list
      }
    }

    // If no match found, return the first possible name as fallback
    return possibleNames.isNotEmpty ? possibleNames.first : null;
  }

  Future<void> _callRemoteService(
    String entityId,
    String command,
    DashboardViewModel viewModel,
  ) async {
    final success = await viewModel.callRemoteService(entityId, command);

    if (!success && context.mounted) {
      // Show error message if service call failed
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to execute $command on $entityId'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _callDeviceAutomationAction(
    String deviceId,
    String entityRegistryId,
    String domain,
    String actionType,
    DashboardViewModel viewModel,
  ) async {
    final success = await viewModel.callDeviceAutomationAction(
      deviceId,
      entityRegistryId,
      domain,
      actionType,
    );

    if (!success && context.mounted) {
      // Show error message if action failed
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to execute $actionType on device'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  // Show device capabilities dialog
  void _showDeviceCapabilitiesDialog(
    BuildContext context,
    String deviceId,
    String deviceName,
    Map<String, List<Map<String, dynamic>>> capabilities,
  ) {
    // Get the viewModel from the current context
    final viewModel = Provider.of<DashboardViewModel>(context, listen: false);

    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return DeviceCapabilitiesDialog(
          deviceId: deviceId,
          deviceName: deviceName,
          capabilities: capabilities,
          viewModel: viewModel,
        );
      },
    );
  }

  // Show area devices capabilities dialog
  void _showAreaDevicesCapabilitiesDialog(
    BuildContext context,
    String areaName,
    String? areaId,
  ) {
    final viewModel = Provider.of<DashboardViewModel>(context, listen: false);
    final areasService = AreasService();

    // Get devices for this area
    List<String> areaIds = [];
    if (areaId != null) {
      areaIds = [areaId];
    } else {
      // Try to find area by name
      final area = areasService.getAreaByName(areaName);
      if (area != null) {
        areaIds = [area.areaId];
      }
    }

    final devices = viewModel.getDevicesForAreas(areaIds);

    if (devices.isEmpty) {
      // Show message if no devices found
      showDialog(
        context: context,
        builder: (BuildContext dialogContext) {
          return AlertDialog(
            backgroundColor: AppTheme.isDarkMode
                ? AppTheme.darkFormCardBackground
                : AppTheme.lightFormCardBackground,
            title: Text(
              areaName,
              style: AppTextStyles.h4(color: AppTheme.textColor),
            ),
            content: Text(
              'No devices found in this area',
              style: AppTextStyles.body(color: AppTheme.textColor),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(
                  'OK',
                  style: AppTextStyles.body(color: AppTheme.popupTitleColor),
                ),
              ),
            ],
          );
        },
      );
      return;
    }

    // Show dialog with list of devices
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.isDarkMode
              ? AppTheme.darkFormCardBackground
              : AppTheme.lightFormCardBackground,
          title: Text(
            '$areaName Devices',
            style: AppTextStyles.h4(color: AppTheme.textColor),
          ),
          content: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.6,
            ),
            width: double.maxFinite,
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: devices.length,
              itemBuilder: (context, index) {
                final device = devices[index];
                final deviceId = device['id']?.toString() ?? '';
                final deviceName =
                    device['name_by_user']?.toString() ??
                    device['name']?.toString() ??
                    'Unknown Device';
                final capabilities = viewModel.getDeviceCapabilities(deviceId);
                final deviceType = viewModel.getDeviceType(deviceId);
                final primaryEntityId = viewModel.getPrimaryEntityId(deviceId);

                // Check if device has capabilities or is a light device
                final hasCapabilities = capabilities.isNotEmpty;
                final isLightDevice =
                    deviceType == 'light' && primaryEntityId != null;

                return ListTile(
                  title: Text(
                    deviceName,
                    style: AppTextStyles.body(color: AppTheme.textColor),
                  ),
                  trailing: (hasCapabilities || isLightDevice)
                      ? Icon(
                          Icons.arrow_forward_ios,
                          size: 16,
                          color: AppTheme.textColor.withOpacity(0.6),
                        )
                      : null,
                  onTap: (hasCapabilities || isLightDevice)
                      ? () {
                          Navigator.of(dialogContext).pop();
                          // For light devices, always show capabilities dialog (which includes light controls)
                          // For other devices, show capabilities dialog if available
                          if (isLightDevice || hasCapabilities) {
                            _showDeviceCapabilitiesDialog(
                              context,
                              deviceId,
                              deviceName,
                              capabilities,
                            );
                          }
                        }
                      : null,
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Close',
                style: AppTextStyles.body(color: AppTheme.popupTitleColor),
              ),
            ),
          ],
        );
      },
    );
  }

  // Show light control dialog
  void _showLightControlDialog(
    BuildContext context,
    String entityId,
    String deviceName,
    DashboardViewModel viewModel,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(
            horizontal: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
            vertical: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s24,
            ),
          ),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
            ),
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
            ),
            decoration: BoxDecoration(
              color: AppTheme.isDarkMode
                  ? AppTheme.darkFormCardBackground
                  : AppTheme.lightFormCardBackground,
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with close button
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Light Control',
                      style: AppTextStyles.h2(color: AppTheme.textColor),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: AppTheme.textColor),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                // Light control widget
                Flexible(
                  child: SingleChildScrollView(
                    child: LightControlWidget(
                      entityId: entityId,
                      deviceName: deviceName,
                      viewModel: viewModel,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Build special weather card layout matching web interface
  Widget _buildWeatherCard({
    required String weatherCondition,
    required String displayName,
    String? temperature,
    String? temperatureUnit,
    String? humidity,
    required bool isDarkMode,
  }) {
    // Capitalize first letter of condition
    final conditionText = weatherCondition.isNotEmpty
        ? weatherCondition[0].toUpperCase() + weatherCondition.substring(1)
        : weatherCondition;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Weather condition icon (left)
        Icon(
          _getWeatherConditionIcon(weatherCondition),
          size: 48,
          color: isDarkMode ? const Color(0xFFFFD700) : const Color(0xFFFFA500),
        ),
        SizedBox(width: AppSpacing.s16),
        // Middle section: Condition text + Device name
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Condition text (large, prominent)
              Text(
                conditionText,
                style: AppTextStyles.body(
                  color: AppTheme.deviceCardText,
                ).copyWith(fontSize: 18, fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              SizedBox(height: AppSpacing.s4),
              // Device + Entity name (smaller, grey)
              Text(
                displayName,
                style: AppTextStyles.bodySmall(
                  color: AppTheme.deviceCardText.withOpacity(0.7),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        // Right section: Temperature + Humidity
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Temperature (large, prominent)
            if (temperature != null)
              Text(
                '$temperature ${temperatureUnit ?? '°C'}',
                style: AppTextStyles.body(
                  color: AppTheme.deviceCardText,
                ).copyWith(fontSize: 20, fontWeight: FontWeight.w600),
              ),
            // Humidity (smaller, with icon)
            if (humidity != null) ...[
              SizedBox(height: AppSpacing.s4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.water_drop,
                    size: 16,
                    color: AppTheme.deviceCardText.withOpacity(0.7),
                  ),
                  SizedBox(width: AppSpacing.s4),
                  Text(
                    '$humidity%',
                    style: AppTextStyles.bodySmall(
                      color: AppTheme.deviceCardText.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildWebSocketTestSection() {
    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        return Container(
          margin: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          padding: EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            color: AppTheme.thermostatBgColor,
            borderRadius: BorderRadius.circular(AppSpacing.s16),
            border: Border.all(
              color: AppTheme.isDarkMode
                  ? AppTheme.textColor.withOpacity(0.2)
                  : AppTheme.textFieldBorderColor.withOpacity(0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'WebSocket Test',
                style: AppTextStyles.body(color: AppTheme.textColor),
              ),
              SizedBox(height: AppSpacing.s12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: viewModel.isWebSocketConnected
                          ? () async {
                              // Test WebSocket connection by getting states with new payload
                              final response = await viewModel
                                  .sendWebSocketCommand('get_states', {
                                    'id': 2,
                                    'type': 'get_states',
                                  });
                              if (response != null &&
                                  response['success'] == true) {
                                final states =
                                    response['result'] as List<dynamic>?;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'WebSocket test successful! Got ${states?.length ?? 0} states',
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              } else {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'WebSocket test failed: ${response?['error'] ?? 'Unknown error'}',
                                    ),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.welcomeStartButtonBg,
                        foregroundColor: AppTheme.welcomeStartButtonText,
                      ),
                      child: Text('Test Connection'),
                    ),
                  ),
                  SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        await viewModel.initializeWebSocketConnection();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.popupButtonColor,
                        foregroundColor: AppTheme.isDarkMode
                            ? AppTheme.darkWelcomeStartButtonText
                            : AppTheme.lightWelcomeStartButtonText,
                      ),
                      child: Text('Reconnect'),
                    ),
                  ),
                ],
              ),
              SizedBox(height: AppSpacing.s12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed:
                          viewModel.isWebSocketConnected &&
                              !viewModel.isLoadingEntities
                          ? () async {
                              await viewModel.refreshEntities();
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.serverIconColor,
                        foregroundColor: AppTheme.serverIconBackground,
                      ),
                      child: viewModel.isLoadingEntities
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  AppTheme.serverIconBackground,
                                ),
                              ),
                            )
                          : Text('Refresh Entities'),
                    ),
                  ),
                  SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed:
                          viewModel.isWebSocketConnected &&
                              !viewModel.isLoadingStates
                          ? () async {
                              await viewModel.refreshStates();
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryGray,
                        foregroundColor: Colors.white,
                      ),
                      child: viewModel.isLoadingStates
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : Text('Refresh States'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDeviceListSection() {
    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        return Container(
          margin: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          padding: EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            color: AppTheme.thermostatBgColor,
            borderRadius: BorderRadius.circular(AppSpacing.s16),
            border: Border.all(
              color: AppTheme.isDarkMode
                  ? AppTheme.textColor.withOpacity(0.2)
                  : AppTheme.textFieldBorderColor.withOpacity(0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Climate Entities (Thermostats)',
                    style: AppTextStyles.body(color: AppTheme.textColor),
                  ),
                  Spacer(),
                  if (viewModel.getClimateEntities().isNotEmpty)
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppSpacing.s8,
                        vertical: AppSpacing.s4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.serverIconColor,
                        borderRadius: BorderRadius.circular(AppSpacing.s12),
                      ),
                      child: Text(
                        '${viewModel.getClimateEntities().length}',
                        style: AppTextStyles.bodySmall(
                          color: AppTheme.serverIconBackground,
                        ),
                      ),
                    ),
                ],
              ),
              SizedBox(height: AppSpacing.s12),

              if (viewModel.entityError != null)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(AppSpacing.s12),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(AppSpacing.s8),
                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: AppSpacing.s16,
                      ),
                      SizedBox(width: AppSpacing.s8),
                      Expanded(
                        child: Text(
                          viewModel.entityError!,
                          style: AppTextStyles.bodySmall(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ),

              if (viewModel.isLoadingEntities)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(AppSpacing.s20),
                  child: Center(
                    child: Column(
                      children: [
                        CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppTheme.serverIconColor,
                          ),
                        ),
                        SizedBox(height: AppSpacing.s12),
                        Text(
                          'Loading entities...',
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              if (!viewModel.isLoadingEntities && viewModel.entityError == null)
                if (viewModel.getClimateEntities().isEmpty)
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(AppSpacing.s20),
                    child: Center(
                      child: Column(
                        children: [
                          Text(
                            'No climate entities found.',
                            style: AppTextStyles.bodySmall(
                              color: AppTheme.textColor,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          SizedBox(height: AppSpacing.s8),
                          Text(
                            'Total entities: ${viewModel.entities.length}, Total states: ${viewModel.entityStates.length}',
                            style: AppTextStyles.bodySmall(
                              color: AppTheme.textColor.withOpacity(0.7),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Column(
                    children: viewModel.getClimateEntityStates().map<Widget>((
                      climateData,
                    ) {
                      final entity =
                          climateData['entity'] as Map<String, dynamic>;
                      final state =
                          climateData['state'] as Map<String, dynamic>?;
                      final currentTemp = climateData['current_temp'];
                      final targetTemp = climateData['target_temp'];
                      final hvacMode = climateData['hvac_mode'];

                      return _buildClimateEntityCard(
                        entity,
                        state,
                        currentTemp,
                        targetTemp,
                        hvacMode,
                      );
                    }).toList(),
                  ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHomeAssistantDeviceCard(Map<String, dynamic> device, int index) {
    final name = device['name'] ?? 'Unknown Device';
    final manufacturer = device['manufacturer'] ?? 'Unknown';
    final model = device['model'] ?? 'Unknown Model';
    final swVersion = device['sw_version'] ?? 'Unknown';
    final areaId = device['area_id'];

    return Container(
      margin: EdgeInsets.only(bottom: AppSpacing.s8),
      padding: EdgeInsets.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: AppTheme.isDarkMode
            ? AppTheme.darkFormCardBackground
            : AppTheme.lightFormCardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.s8),
        border: Border.all(
          color: AppTheme.isDarkMode
              ? AppTheme.textColor.withOpacity(0.1)
              : AppTheme.textFieldBorderColor.withOpacity(0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.device_hub,
                color: AppTheme.serverIconColor,
                size: AppSpacing.s20,
              ),
              SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Text(
                  name,
                  style: AppTextStyles.body(color: AppTheme.textColor),
                ),
              ),
              if (areaId != null)
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.s6,
                    vertical: AppSpacing.s2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.serverIconColor.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(AppSpacing.s8),
                  ),
                  child: Text(
                    'Area: $areaId',
                    style: AppTextStyles.bodySmall(
                      color: AppTheme.serverIconColor,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: AppSpacing.s4),
          Text(
            '$manufacturer $model',
            style: AppTextStyles.bodySmall(
              color: AppTheme.textColor.withOpacity(0.7),
            ),
          ),
          if (swVersion != 'Unknown')
            Text(
              'Version: $swVersion',
              style: AppTextStyles.bodySmall(
                color: AppTheme.textColor.withOpacity(0.5),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildYHEntityCard(Map<String, dynamic> entity, int index) {
    final entityId = entity['entity_id'] ?? 'unknown';
    final name = entity['name'] ?? entityId;
    final platform = entity['platform'] ?? 'unknown';
    final deviceId = entity['device_id'];

    return Container(
      margin: EdgeInsets.only(bottom: AppSpacing.s8),
      padding: EdgeInsets.all(AppSpacing.s12),
      decoration: BoxDecoration(
        color: AppTheme.isDarkMode
            ? AppTheme.darkFormCardBackground
            : AppTheme.lightFormCardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.s8),
        border: Border.all(
          color: AppTheme.isDarkMode
              ? AppTheme.textColor.withOpacity(0.1)
              : AppTheme.textFieldBorderColor.withOpacity(0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.thermostat,
                color: AppTheme.serverIconColor,
                size: AppSpacing.s20,
              ),
              SizedBox(width: AppSpacing.s8),
              Expanded(
                child: Text(
                  name,
                  style: AppTextStyles.body(color: AppTheme.textColor),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.s6,
                  vertical: AppSpacing.s2,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.serverIconColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(AppSpacing.s8),
                ),
                child: Text(
                  platform,
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.serverIconColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.s4),
          Text(
            'Entity ID: $entityId',
            style: AppTextStyles.bodySmall(
              color: AppTheme.textColor.withOpacity(0.7),
            ),
          ),
          if (deviceId != null)
            Text(
              'Device ID: $deviceId',
              style: AppTextStyles.bodySmall(
                color: AppTheme.textColor.withOpacity(0.5),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildClimateEntityCard(
    Map<String, dynamic> entity,
    Map<String, dynamic>? state,
    dynamic currentTemp,
    dynamic targetTemp,
    dynamic hvacMode,
  ) {
    final entityId = entity['entity_id'] ?? 'unknown';
    final name = entity['name'] ?? entityId;
    final platform = entity['platform'] ?? 'unknown';

    return Container(
      margin: EdgeInsets.only(bottom: AppSpacing.s12),
      padding: EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: AppTheme.isDarkMode
            ? AppTheme.darkFormCardBackground
            : AppTheme.lightFormCardBackground,
        borderRadius: BorderRadius.circular(AppSpacing.s12),
        border: Border.all(
          color: AppTheme.isDarkMode
              ? AppTheme.textColor.withOpacity(0.1)
              : AppTheme.textFieldBorderColor.withOpacity(0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.thermostat,
                color: AppTheme.serverIconColor,
                size: AppSpacing.s24,
              ),
              SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: AppTextStyles.body(color: AppTheme.textColor),
                    ),
                    Text(
                      'Entity ID: $entityId',
                      style: AppTextStyles.bodySmall(
                        color: AppTheme.textColor.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.s8,
                  vertical: AppSpacing.s4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.serverIconColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(AppSpacing.s8),
                ),
                child: Text(
                  platform,
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.serverIconColor,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: AppSpacing.s12),

          // Temperature and HVAC Mode Display
          if (currentTemp != null || targetTemp != null || hvacMode != null)
            Container(
              padding: EdgeInsets.all(AppSpacing.s12),
              decoration: BoxDecoration(
                color: AppTheme.thermostatBgColor,
                borderRadius: BorderRadius.circular(AppSpacing.s8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  // Current Temperature
                  if (currentTemp != null)
                    Column(
                      children: [
                        Text(
                          'Current',
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.textColor.withOpacity(0.7),
                          ),
                        ),
                        Text(
                          '${currentTemp.toStringAsFixed(1)}°C',
                          style: AppTextStyles.body(color: AppTheme.textColor),
                        ),
                      ],
                    ),

                  // Target Temperature
                  if (targetTemp != null)
                    Column(
                      children: [
                        Text(
                          'Target',
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.textColor.withOpacity(0.7),
                          ),
                        ),
                        Text(
                          '${targetTemp.toStringAsFixed(1)}°C',
                          style: AppTextStyles.body(color: AppTheme.textColor),
                        ),
                      ],
                    ),

                  // HVAC Mode
                  if (hvacMode != null)
                    Column(
                      children: [
                        Text(
                          'Mode',
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.textColor.withOpacity(0.7),
                          ),
                        ),
                        Text(
                          hvacMode.toString().toUpperCase(),
                          style: AppTextStyles.body(color: AppTheme.textColor),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatesSection() {
    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        return Container(
          margin: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          padding: EdgeInsets.all(AppSpacing.s16),
          decoration: BoxDecoration(
            color: AppTheme.thermostatBgColor,
            borderRadius: BorderRadius.circular(AppSpacing.s16),
            border: Border.all(
              color: AppTheme.isDarkMode
                  ? AppTheme.textColor.withOpacity(0.2)
                  : AppTheme.textFieldBorderColor.withOpacity(0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'States API Information',
                style: AppTextStyles.body(color: AppTheme.textColor),
              ),
              SizedBox(height: AppSpacing.s12),

              // States count and loading status
              Row(
                children: [
                  Icon(
                    Icons.data_usage,
                    color: AppTheme.textColor.withOpacity(0.7),
                    size: 16,
                  ),
                  SizedBox(width: AppSpacing.s8),
                  Text(
                    'Total States: ${viewModel.entityStates.length}',
                    style: AppTextStyles.bodySmall(
                      color: AppTheme.textColor.withOpacity(0.7),
                    ),
                  ),
                  Spacer(),
                  if (viewModel.isLoadingStates)
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          AppTheme.textColor,
                        ),
                      ),
                    ),
                ],
              ),

              SizedBox(height: AppSpacing.s8),

              // YH Thermostat information
              if (viewModel.getYHThermostatStatesOnly().isNotEmpty) ...[
                Text(
                  'YH Thermostat Found:',
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.textColor.withOpacity(0.7),
                  ),
                ),
                SizedBox(height: AppSpacing.s4),
                ...viewModel.getYHThermostatStatesOnly().map((state) {
                  final entityId = state['entity_id'] ?? '';
                  final friendlyName =
                      state['attributes']?['friendly_name'] ?? '';
                  final currentTemp =
                      state['attributes']?['current_temperature'];
                  final targetTemp = state['attributes']?['temperature'];
                  final hvacMode = state['state'];

                  return Container(
                    margin: EdgeInsets.only(bottom: AppSpacing.s8),
                    padding: EdgeInsets.all(AppSpacing.s8),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundWhite.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(AppSpacing.s8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          friendlyName.isNotEmpty ? friendlyName : entityId,
                          style: AppTextStyles.bodySmall(
                            color: AppTheme.textColor,
                          ),
                        ),
                        SizedBox(height: AppSpacing.s4),
                        Row(
                          children: [
                            if (currentTemp != null) ...[
                              Text(
                                'Current: ${currentTemp.toStringAsFixed(1)}°C',
                                style: AppTextStyles.bodySmall(
                                  color: AppTheme.textColor.withOpacity(0.7),
                                ),
                              ),
                              SizedBox(width: AppSpacing.s12),
                            ],
                            if (targetTemp != null) ...[
                              Text(
                                'Target: ${targetTemp.toStringAsFixed(1)}°C',
                                style: AppTextStyles.bodySmall(
                                  color: AppTheme.textColor.withOpacity(0.7),
                                ),
                              ),
                              SizedBox(width: AppSpacing.s12),
                            ],
                            if (hvacMode != null)
                              Text(
                                'Mode: ${hvacMode.toString().toUpperCase()}',
                                style: AppTextStyles.bodySmall(
                                  color: AppTheme.textColor.withOpacity(0.7),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ] else ...[
                Text(
                  'No YH Thermostat found in states',
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.textColor.withOpacity(0.7),
                  ),
                ),
              ],

              SizedBox(height: AppSpacing.s12),

              // Climate states summary
              if (viewModel.getStatesByDomain('climate').isNotEmpty) ...[
                Text(
                  'Climate States: ${viewModel.getStatesByDomain('climate').length}',
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.textColor.withOpacity(0.7),
                  ),
                ),
              ],

              // Error display
              if (viewModel.statesError != null) ...[
                SizedBox(height: AppSpacing.s8),
                Container(
                  padding: EdgeInsets.all(AppSpacing.s8),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(AppSpacing.s8),
                    border: Border.all(color: Colors.red.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.red, size: 16),
                      SizedBox(width: AppSpacing.s8),
                      Expanded(
                        child: Text(
                          viewModel.statesError!,
                          style: AppTextStyles.bodySmall(color: Colors.red),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildDynamicThermostatSection() {
    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        final yhThermostatStates = viewModel.getYHThermostatStatesOnly();

        if (yhThermostatStates.isEmpty) {
          return Container(
            margin: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
            padding: EdgeInsets.all(AppSpacing.s16),
            decoration: BoxDecoration(
              color: AppTheme.thermostatBgColor,
              borderRadius: BorderRadius.circular(AppSpacing.s16),
              border: Border.all(
                color: AppTheme.isDarkMode
                    ? AppTheme.textColor.withOpacity(0.2)
                    : AppTheme.textFieldBorderColor.withOpacity(0.3),
              ),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.thermostat,
                  color: AppTheme.textColor.withOpacity(0.5),
                  size: ResponsiveUtils.getResponsiveIconSize(context, 48),
                ),
                SizedBox(height: AppSpacing.s12),
                Text(
                  'No YH Thermostat Found',
                  style: AppTextStyles.body(
                    color: AppTheme.textColor.withOpacity(0.7),
                  ),
                ),
                SizedBox(height: AppSpacing.s8),
                Text(
                  'Connect your YH Thermostat to see controls here',
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.textColor.withOpacity(0.5),
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        // Use the first YH Thermostat found
        final thermostatState = yhThermostatStates.first;
        return _buildYHThermostatWidget(context, thermostatState, viewModel);
      },
    );
  }

  Widget _buildYHThermostatWidget(
    BuildContext context,
    Map<String, dynamic> thermostatState,
    DashboardViewModel viewModel,
  ) {
    final entityId = thermostatState['entity_id'] ?? '';
    final friendlyName =
        thermostatState['attributes']?['friendly_name'] ?? entityId;
    final currentTemp =
        thermostatState['attributes']?['current_temperature']?.toDouble() ??
        22.0;
    final targetTemp =
        thermostatState['attributes']?['temperature']?.toDouble() ?? 24.0;
    final hvacMode = thermostatState['state']?.toString();
    final hvacModes =
        thermostatState['attributes']?['hvac_modes'] as List<dynamic>?;

    // Calculate responsive dimensions
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final containerWidth = screenWidth * 0.92;
    final containerHeight = screenHeight * 0.4;

    // Determine HVAC mode status
    final isHeating = hvacMode?.toLowerCase() == 'heat';
    final isCooling = hvacMode?.toLowerCase() == 'cool';
    final isOff = hvacMode?.toLowerCase() == 'off';
    final isIdle = hvacMode?.toLowerCase() == 'idle';

    // Theme colors
    final primaryColor = isHeating
        ? Colors.orange
        : (isCooling ? Colors.blue : AppTheme.textColor.withOpacity(0.7));
    final backgroundColor = AppTheme.thermostatBgColor;
    final textColor = AppTheme.textColor;
    final secondaryTextColor = AppTheme.textColor.withOpacity(0.7);

    return Container(
      margin: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
      width: containerWidth,
      height: containerHeight,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppSpacing.s24),
        border: Border.all(
          color: AppTheme.isDarkMode
              ? AppTheme.textColor.withOpacity(0.2)
              : AppTheme.textFieldBorderColor.withOpacity(0.3),
        ),
      ),
      child: Column(
        children: [
          // Header
          Padding(
            padding: EdgeInsets.all(AppSpacing.s16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(friendlyName, style: AppTextStyles.body(color: textColor)),
                Icon(
                  Icons.more_vert,
                  color: textColor.withOpacity(0.7),
                  size: ResponsiveUtils.getResponsiveIconSize(context, 20),
                ),
              ],
            ),
          ),

          // Syncfusion Radial Gauge
          Expanded(
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.s16),
              child: SfRadialGauge(
                backgroundColor: Colors.transparent,
                enableLoadingAnimation: true,
                animationDuration: 2000,
                axes: <RadialAxis>[
                  RadialAxis(
                    minimum: 15,
                    maximum: 35,
                    startAngle: 180,
                    endAngle: 0,
                    interval: 5,
                    radiusFactor: 0.8,
                    axisLineStyle: AxisLineStyle(
                      thickness: 20,
                      color: secondaryTextColor.withOpacity(0.3),
                      thicknessUnit: GaugeSizeUnit.logicalPixel,
                    ),
                    pointers: <GaugePointer>[
                      // Current temperature pointer
                      RangePointer(
                        value: currentTemp,
                        width: 20,
                        color: primaryColor,
                        enableAnimation: true,
                        animationDuration: 1000,
                        cornerStyle: CornerStyle.bothCurve,
                      ),
                      // Target temperature marker
                      NeedlePointer(
                        value: targetTemp,
                        needleColor: primaryColor,
                        needleStartWidth: 1,
                        needleEndWidth: 8,
                        knobStyle: KnobStyle(
                          knobRadius: 0.12,
                          color: primaryColor,
                          borderColor: Colors.white,
                          borderWidth: 2,
                        ),
                        tailStyle: TailStyle(
                          color: primaryColor,
                          width: 8,
                          length: 0.2,
                        ),
                        enableAnimation: true,
                        animationDuration: 1000,
                      ),
                    ],
                    annotations: <GaugeAnnotation>[
                      // Current temperature display
                      GaugeAnnotation(
                        widget: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              hvacMode?.toUpperCase() ?? 'OFF',
                              style: AppTextStyles.bodySmall(
                                color: primaryColor,
                              ),
                            ),
                            SizedBox(height: AppSpacing.s4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${currentTemp.toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontSize:
                                        ResponsiveUtils.getResponsiveFontSize(
                                          context,
                                          36,
                                        ),
                                    fontWeight: FontWeight.bold,
                                    color: textColor,
                                  ),
                                ),
                                Padding(
                                  padding: EdgeInsets.only(top: AppSpacing.s2),
                                  child: Text(
                                    '°C',
                                    style: TextStyle(
                                      fontSize:
                                          ResponsiveUtils.getResponsiveFontSize(
                                            context,
                                            14,
                                          ),
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                if (currentTemp % 1 != 0)
                                  Padding(
                                    padding: EdgeInsets.only(
                                      top: AppSpacing.s4,
                                    ),
                                    child: Text(
                                      '.${((currentTemp % 1) * 10).toInt()}',
                                      style: TextStyle(
                                        fontSize:
                                            ResponsiveUtils.getResponsiveFontSize(
                                              context,
                                              20,
                                            ),
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            SizedBox(height: AppSpacing.s4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.thermostat,
                                  color: primaryColor,
                                  size: ResponsiveUtils.getResponsiveIconSize(
                                    context,
                                    14,
                                  ),
                                ),
                                SizedBox(width: AppSpacing.s2),
                                Text(
                                  '${targetTemp.toStringAsFixed(1)} °C',
                                  style: AppTextStyles.bodySmall(
                                    color: primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        angle: 90,
                        positionFactor: 0.0,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // Temperature adjustment buttons
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.s32,
              vertical: AppSpacing.s16,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Decrease button
                GestureDetector(
                  onTap: () {
                    // TODO: Implement temperature decrease
                  },
                  child: Container(
                    width: ResponsiveUtils.getResponsiveIconSize(context, 48),
                    height: ResponsiveUtils.getResponsiveIconSize(context, 48),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.backgroundWhite.withOpacity(0.8),
                      border: Border.all(
                        color: textColor.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      Icons.remove,
                      color: textColor,
                      size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                    ),
                  ),
                ),

                // Increase button
                GestureDetector(
                  onTap: () {
                    // TODO: Implement temperature increase
                  },
                  child: Container(
                    width: ResponsiveUtils.getResponsiveIconSize(context, 48),
                    height: ResponsiveUtils.getResponsiveIconSize(context, 48),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppTheme.backgroundWhite.withOpacity(0.8),
                      border: Border.all(
                        color: textColor.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Icon(
                      Icons.add,
                      color: textColor,
                      size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom mode controls
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.s20,
              0,
              AppSpacing.s20,
              AppSpacing.s16,
            ),
            child: Row(
              children: [
                // Heating mode button
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      // TODO: Implement heating mode toggle
                    },
                    child: Container(
                      height: ResponsiveUtils.getResponsiveButtonHeight(
                        context,
                      ),
                      decoration: BoxDecoration(
                        color: isHeating ? primaryColor : backgroundColor,
                        borderRadius: BorderRadius.circular(AppSpacing.s12),
                        border: Border.all(
                          color: isHeating
                              ? primaryColor
                              : textColor.withOpacity(0.3),
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.local_fire_department,
                          color: isHeating
                              ? Colors.white
                              : textColor.withOpacity(0.7),
                          size: ResponsiveUtils.getResponsiveIconSize(
                            context,
                            20,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                SizedBox(width: AppSpacing.s12),

                // Power button
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      // TODO: Implement power toggle
                    },
                    child: Container(
                      height: ResponsiveUtils.getResponsiveButtonHeight(
                        context,
                      ),
                      decoration: BoxDecoration(
                        color: isOff ? backgroundColor : primaryColor,
                        borderRadius: BorderRadius.circular(AppSpacing.s12),
                        border: Border.all(
                          color: isOff
                              ? textColor.withOpacity(0.3)
                              : primaryColor,
                        ),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.power_settings_new,
                          color: isOff
                              ? textColor.withOpacity(0.7)
                              : Colors.white,
                          size: ResponsiveUtils.getResponsiveIconSize(
                            context,
                            20,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSessionExpiredDialog(BuildContext context) {
    final viewModel = Provider.of<DashboardViewModel>(context, listen: false);

    // Reset the flag to prevent multiple dialogs
    viewModel.resetSessionExpired();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        final screenWidth = MediaQuery.of(context).size.width;
        final isDarkMode = AppTheme.isDarkMode;

        return AlertDialog(
          backgroundColor: AppTheme.popupBackground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(screenWidth * 0.06),
          ),
          title: Text(
            'Session Expired',
            style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
              fontWeight: FontWeight.bold,
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 18),
            ),
          ),
          content: Text(
            'Your session has expired. Please login again.',
            style: AppTextStyles.body(color: AppTheme.textColor),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                // Navigate to login screen
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                  (route) => false, // Remove all previous routes
                );
              },
              child: Text(
                'Okay',
                style: AppTextStyles.body(
                  color: AppTheme.popupTitleColor,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildIntegrationsSection() {
    return Consumer<DashboardViewModel>(
      builder: (context, viewModel, child) {
        if (viewModel.isLoadingIntegrations) {
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
            child: Container(
              padding: EdgeInsets.all(AppSpacing.s32),
              child: Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(AppTheme.textColor),
                ),
              ),
            ),
          );
        }

        if (viewModel.integrationsError != null) {
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
            child: Container(
              padding: EdgeInsets.all(AppSpacing.s32),
              child: Center(
                child: Text(
                  viewModel.integrationsError!,
                  style: AppTextStyles.body(
                    color: AppTheme.textColor.withOpacity(0.6),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        if (viewModel.integrations.isEmpty) {
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
            child: Container(
              padding: EdgeInsets.all(AppSpacing.s32),
              child: Center(
                child: Text(
                  'No integrations found',
                  style: AppTextStyles.body(
                    color: AppTheme.textColor.withOpacity(0.6),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        return Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title
              Text(
                'Integrations',
                style: AppTextStyles.h4(color: AppTheme.textColor),
              ),
              SizedBox(height: AppSpacing.s16),
              // Integrations List
              ...viewModel.integrations.map((integration) {
                final entryId = integration['entry_id']?.toString() ?? '';
                final title =
                    integration['title']?.toString() ??
                    integration['domain']?.toString() ??
                    'Unknown';
                final domain = integration['domain']?.toString() ?? '';
                final state = integration['state']?.toString() ?? '';

                return Container(
                  margin: EdgeInsets.only(bottom: AppSpacing.s12),
                  padding: EdgeInsets.all(AppSpacing.s16),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundWhite,
                    borderRadius: BorderRadius.circular(AppSpacing.s12),
                    border: Border.all(
                      color: AppTheme.textColor.withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: AppTextStyles.body(
                                color: AppTheme.textColor,
                              ).copyWith(fontWeight: FontWeight.bold),
                            ),
                            if (domain.isNotEmpty) ...[
                              SizedBox(height: AppSpacing.s4),
                              Text(
                                domain,
                                style: AppTextStyles.bodySmall(
                                  color: AppTheme.textColor.withOpacity(0.6),
                                ),
                              ),
                            ],
                            if (state.isNotEmpty) ...[
                              SizedBox(height: AppSpacing.s4),
                              Text(
                                'State: $state',
                                style: AppTextStyles.bodySmall(
                                  color: AppTheme.textColor.withOpacity(0.6),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      // Three dots menu
                      PopupMenuButton<String>(
                        icon: Icon(
                          Icons.more_vert,
                          color: AppTheme.textColor.withOpacity(0.6),
                          size: ResponsiveUtils.getResponsiveIconSize(
                            context,
                            AppSpacing.s20,
                          ),
                        ),
                        color: AppTheme.backgroundWhite,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppSpacing.s8),
                        ),
                        onSelected: (value) async {
                          if (value == 'edit') {
                            _showEditIntegrationDialog(
                              context,
                              viewModel,
                              entryId,
                              title,
                            );
                          } else if (value == 'delete') {
                            _showDeleteIntegrationDialog(
                              context,
                              viewModel,
                              entryId,
                              title,
                            );
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem<String>(
                            value: 'edit',
                            child: Text(
                              AppConstants.edit,
                              style: AppTextStyles.body(
                                color: AppTheme.textColor,
                              ),
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete',
                            child: Text(
                              AppConstants.delete,
                              style: AppTextStyles.body(
                                color: AppTheme.personDetailsDeleteText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ],
          ),
        );
      },
    );
  }

  void _showEditIntegrationDialog(
    BuildContext context,
    DashboardViewModel viewModel,
    String entryId,
    String currentTitle,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return _EditIntegrationDialog(
          entryId: entryId,
          currentTitle: currentTitle,
          viewModel: viewModel,
        );
      },
    );
  }

  void _showDeleteIntegrationDialog(
    BuildContext context,
    DashboardViewModel viewModel,
    String entryId,
    String integrationTitle,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppTheme.personDetailsBackground,
          title: Text(
            'Delete Integration',
            style: AppTextStyles.h4(color: AppTheme.personDetailsTextColor),
          ),
          content: Text(
            'Are you sure you want to delete "$integrationTitle"? This action cannot be undone.',
            style: AppTextStyles.body(color: AppTheme.personDetailsTextColor),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(
                AppConstants.cancel,
                style: AppTextStyles.body(
                  color: AppTheme.personDetailsTextColor,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);

                final success = await viewModel.deleteIntegration(entryId);

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        success
                            ? 'Integration deleted successfully'
                            : 'Failed to delete integration',
                      ),
                      backgroundColor: success ? Colors.green : Colors.red,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
              child: Text(
                AppConstants.delete,
                style: AppTextStyles.body(
                  color: AppTheme.personDetailsDeleteText,
                ).copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EditIntegrationDialog extends StatefulWidget {
  final String entryId;
  final String currentTitle;
  final DashboardViewModel viewModel;

  const _EditIntegrationDialog({
    required this.entryId,
    required this.currentTitle,
    required this.viewModel,
  });

  @override
  State<_EditIntegrationDialog> createState() => _EditIntegrationDialogState();
}

class _EditIntegrationDialogState extends State<_EditIntegrationDialog> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentTitle);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.personDetailsBackground,
      title: Text(
        'Edit Integration',
        style: AppTextStyles.h4(color: AppTheme.personDetailsTextColor),
      ),
      content: TextField(
        controller: _controller,
        style: AppTextStyles.body(color: AppTheme.personDetailsTextColor),
        decoration: InputDecoration(
          labelText: 'Name',
          labelStyle: AppTextStyles.body(
            color: AppTheme.personDetailsTextColor.withOpacity(0.7),
          ),
          enabledBorder: UnderlineInputBorder(
            borderSide: BorderSide(
              color: AppTheme.personDetailsTextColor.withOpacity(0.3),
            ),
          ),
          focusedBorder: UnderlineInputBorder(
            borderSide: BorderSide(color: AppTheme.personDetailsTextColor),
          ),
        ),
        autofocus: true,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            AppConstants.cancel,
            style: AppTextStyles.body(color: AppTheme.personDetailsTextColor),
          ),
        ),
        TextButton(
          onPressed: () async {
            final newTitle = _controller.text.trim();
            if (newTitle.isEmpty) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Name cannot be empty'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
              return;
            }

            Navigator.pop(context);

            final success = await widget.viewModel.updateIntegration(
              widget.entryId,
              newTitle,
            );

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    success
                        ? 'Integration updated successfully'
                        : 'Failed to update integration',
                  ),
                  backgroundColor: success ? Colors.green : Colors.red,
                  duration: const Duration(seconds: 2),
                ),
              );
            }
          },
          child: Text(
            AppConstants.update,
            style: AppTextStyles.body(
              color: AppTheme.createUserCloseText,
            ).copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

/// StatefulWidget that measures button widths and adjusts gaps to align with thermostat
class _MeasuredFilterButtonsRow extends StatefulWidget {
  final List<String> areaNames;
  final List<bool> filterToggles;
  final double minGap;
  final double availableWidth;
  final double filterLeftEdge;
  final double thermostatRightEdge;
  final Widget Function(String name, int index, bool isActive) onBuildButton;

  const _MeasuredFilterButtonsRow({
    Key? key,
    required this.areaNames,
    required this.filterToggles,
    required this.minGap,
    required this.availableWidth,
    required this.filterLeftEdge,
    required this.thermostatRightEdge,
    required this.onBuildButton,
  }) : super(key: key);

  @override
  State<_MeasuredFilterButtonsRow> createState() =>
      _MeasuredFilterButtonsRowState();
}

class _MeasuredFilterButtonsRowState extends State<_MeasuredFilterButtonsRow> {
  final GlobalKey _measureKey = GlobalKey();
  double? _contentWidth;
  double? _calculatedGap;
  bool _isMeasuring = true;

  @override
  void initState() {
    super.initState();
    // Schedule measurement after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureAndAdjust());
  }

  @override
  void didUpdateWidget(_MeasuredFilterButtonsRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Re-measure only if area names or toggles actually changed (not on every parent rebuild)
    final areaNamesChanged = !_listEquals(
      oldWidget.areaNames,
      widget.areaNames,
    );
    final togglesChanged = !_listEquals(
      oldWidget.filterToggles,
      widget.filterToggles,
    );

    if (areaNamesChanged || togglesChanged) {
      // Only re-measure if area names changed (length or content), not just toggles
      if (areaNamesChanged &&
          (oldWidget.areaNames.length != widget.areaNames.length ||
              _calculatedGap == null)) {
        if (mounted) {
          setState(() {
            _isMeasuring = true;
            _calculatedGap = null;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _measureAndAdjust();
          });
        }
      }
      // If only toggles changed, don't re-measure - just keep existing layout
    }
  }

  bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _measureAndAdjust() {
    if (!mounted) return; // Prevent measurement if widget is disposed
    final RenderBox? renderBox =
        _measureKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null && renderBox.hasSize) {
      final measuredWidth = renderBox.size.width;

      // Calculate the right edge of filter content
      final filterContentRightEdge = widget.filterLeftEdge + measuredWidth;

      double calculatedGap;
      bool needsRightAlign = false;

      // If content right edge is less than thermostat right edge, adjust gaps
      if (filterContentRightEdge < widget.thermostatRightEdge) {
        // Calculate how much space we need to add
        final spaceToAdd = widget.thermostatRightEdge - filterContentRightEdge;
        final numGaps = widget.areaNames.length > 1
            ? widget.areaNames.length - 1
            : 0;

        if (numGaps > 0) {
          // Distribute extra space across gaps
          calculatedGap = widget.minGap + (spaceToAdd / numGaps);
        } else {
          calculatedGap = widget.minGap;
        }
        needsRightAlign = true;
      } else {
        // Content is wider, use minimum gap (will be scrollable)
        calculatedGap = widget.minGap;
        needsRightAlign = false;
      }

      if (mounted) {
        setState(() {
          _contentWidth = measuredWidth;
          _calculatedGap = calculatedGap;
          _isMeasuring = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // First pass: measure with minimum gap
    if (_isMeasuring) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        child: Row(
          key: _measureKey,
          children: [
            for (int i = 0; i < widget.areaNames.length; i++) ...[
              if (i > 0) SizedBox(width: widget.minGap),
              widget.onBuildButton(
                widget.areaNames[i],
                i + 1,
                (i + 1 < widget.filterToggles.length)
                    ? widget.filterToggles[i + 1]
                    : false,
              ),
            ],
          ],
        ),
      );
    }

    // Second pass: use calculated gap
    final gap = _calculatedGap ?? widget.minGap;
    final needsRightAlign =
        _contentWidth != null &&
        (widget.filterLeftEdge + (_contentWidth ?? 0)) <
            widget.thermostatRightEdge;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.zero,
      child: Row(
        mainAxisAlignment: needsRightAlign
            ? MainAxisAlignment
                  .end // Right-align if content is smaller
            : MainAxisAlignment
                  .start, // Left-align if content is larger (scrollable)
        children: [
          for (int i = 0; i < widget.areaNames.length; i++) ...[
            if (i > 0) SizedBox(width: gap),
            widget.onBuildButton(
              widget.areaNames[i],
              i + 1,
              (i + 1 < widget.filterToggles.length)
                  ? widget.filterToggles[i + 1]
                  : false,
            ),
          ],
        ],
      ),
    );
  }
}

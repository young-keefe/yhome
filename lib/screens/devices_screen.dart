import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../models/device.dart';
import '../services/areas_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/devices_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';
import '../widgets/app_bottom_sheet.dart';
import '../widgets/device_edit_dialog.dart';
import 'login_screen.dart';
import 'select_device_type_screen.dart';

class DevicesScreen extends StatelessWidget {
  final String? initialAreaName;

  const DevicesScreen({
    super.key,
    this.initialAreaName,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => DevicesViewModel(),
      child: _DevicesScreenContent(initialAreaName: initialAreaName),
    );
  }
}

class _DevicesScreenContent extends StatefulWidget {
  final String? initialAreaName;

  const _DevicesScreenContent({this.initialAreaName});

  @override
  State<_DevicesScreenContent> createState() => _DevicesScreenContentState();
}

class _DevicesScreenContentState extends State<_DevicesScreenContent> {
  final Map<String, bool> _hasUserToggledArea = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  static const _AreaHeaderStyle _defaultAreaHeaderStyle = _AreaHeaderStyle(
    Color(0xFFF0F0F0), // bg
    Color(0xFFC2C2C2), // accent
  );

  _AreaHeaderStyle _getAreaHeaderStyle(String areaName) {
    final name = areaName.toLowerCase();

    // living room
    if (name.contains('living') || name.contains('lounge')) {
      return const _AreaHeaderStyle(Color(0xFFE7F0F2), Color(0xFF2E8BC5));
    }
    // kitchen
    if (name.contains('kitchen')) {
      return const _AreaHeaderStyle(Color(0xFFF6E9E0), Color(0xFFC56D2E));
    }
    // bedroom
    if (name.contains('bedroom') || name.contains('master')) {
      return const _AreaHeaderStyle(Color(0xFFE9FFDF), Color(0xFF34C759));
    }
    // garage
    if (name.contains('garage')) {
      return const _AreaHeaderStyle(Color(0xFFF2E7EC), Color(0xFFC6336E));
    }
    // office
    if (name.contains('office') || name.contains('study')) {
      return const _AreaHeaderStyle(Color(0xFFF0F0F0), Color(0xFFC2C2C2));
    }
    // unassigned or unknown
    if (name.contains('unassigned')) {
      return _defaultAreaHeaderStyle;
    }

    return _defaultAreaHeaderStyle;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Listen to search controller changes
    _searchController.addListener(_onSearchChanged);
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.updateStatusBarStyle();

      // Initialize WebSocket connection and fetch areas/devices
      final viewModel = Provider.of<DevicesViewModel>(context, listen: false);
      viewModel.initializeWebSocketConnection();

      // Expand the requested area (if provided) for convenience.
      final initialArea = widget.initialAreaName;
      if (initialArea != null && initialArea.trim().isNotEmpty) {
        // Wait a moment for areas/devices to load, then expand.
        Future.delayed(const Duration(milliseconds: 450), () {
          if (!mounted) return;
          viewModel.toggleRoomExpansion(initialArea);
        });
      }
    });
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.trim();
      
      // If searching, expand all rooms
      if (_searchQuery.isNotEmpty) {
        final viewModel = Provider.of<DevicesViewModel>(context, listen: false);
        viewModel.expandAllRooms();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Listen for session expired
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final viewModel = Provider.of<DevicesViewModel>(context, listen: false);
      if (mounted && viewModel.sessionExpired) {
        _showSessionExpiredDialog(context);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                // Search Bar Section
                _buildSearchBar(context, screenWidth),

                SizedBox(height: screenHeight * 0.025), // 2.5% of screen height
                // Main Content Area - Scrollable
                Expanded(
                  child: Consumer<DevicesViewModel>(
                    builder: (context, viewModel, child) {
                      return RefreshIndicator(
                        onRefresh: () async {
                          await viewModel.fetchDevicesForAllAreas();
                        },
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.05,
                          ), // 5% of screen width
                          child: Builder(
                            builder: (context) {
                        // Listen for session expired
                        if (viewModel.sessionExpired) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) {
                              _showSessionExpiredDialog(context);
                            }
                          });
                        }

                        return ListenableBuilder(
                          listenable: AreasService(),
                          builder: (context, child) {
                            final areasService = AreasService();
                            final areas = areasService.areas;

                            // Show loading indicator only while fetching areas
                            if (viewModel.isLoadingAreas) {
                              return Padding(
                                padding: EdgeInsets.all(screenHeight * 0.05),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      CircularProgressIndicator(
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          AppTheme.splashButtonBackgroundColor,
                                        ),
                                      ),
                                      SizedBox(height: screenHeight * 0.02),
                                      Text(
                                        'Loading areas...',
                                        style: AppTextStyles.body(
                                          color: AppTheme.createProfileHintColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            // Show error if any
                            if (viewModel.areasError != null ||
                                viewModel.devicesError != null) {
                              return Padding(
                                padding: EdgeInsets.all(screenHeight * 0.05),
                                child: Center(
                                  child: Text(
                                    viewModel.areasError ??
                                        viewModel.devicesError ??
                                        'Error loading data',
                                    style: AppTextStyles.body(
                                      color: AppTheme.createProfileErrorTextColor,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              );
                            }

                            // Show areas dynamically
                            if (areas.isEmpty) {
                              return Padding(
                                padding: EdgeInsets.all(screenHeight * 0.05),
                                child: Center(
                                  child: Text(
                                    'No areas found',
                                    style: AppTextStyles.body(
                                      color: AppTheme.createProfileHintColor,
                                    ),
                                  ),
                                ),
                              );
                            }

                            // Filter areas to show only those with matching devices when searching (case-insensitive)
                            final areasToShow = _searchQuery.isEmpty
                                ? areas
                                : areas.where((area) {
                                    final devices = viewModel.devicesByRoom[area.name] ?? [];
                                    return devices.any((device) {
                                      final deviceName = device.name.toLowerCase();
                                      final searchLower = _searchQuery.toLowerCase();
                                      return deviceName.contains(searchLower);
                                    });
                                  }).toList();
                            
                            // Also check Unassigned area (case-insensitive search)
                            final hasUnassignedDevices = _searchQuery.isEmpty
                                ? (viewModel.devicesByRoom.containsKey('Unassigned') && 
                                   (viewModel.devicesByRoom['Unassigned']?.isNotEmpty ?? false))
                                : (viewModel.devicesByRoom.containsKey('Unassigned') &&
                                   (viewModel.devicesByRoom['Unassigned']?.any((device) {
                                     final deviceName = device.name.toLowerCase();
                                     final searchLower = _searchQuery.toLowerCase();
                                     return deviceName.contains(searchLower);
                                   }) ?? false));

                            return Column(
                              children: [
                                // Room Cards with expandable functionality - dynamically generated
                                ...areasToShow.asMap().entries.map((entry) {
                                  final area = entry.value;
                                  final index = entry.key;
                                  return Column(
                                    children: [
                                      if (index > 0)
                                        SizedBox(height: screenHeight * 0.015),
                                      _buildExpandableRoomCard(
                                        context,
                                        area.name,
                                        _getAreaIcon(area.name),
                                        viewModel,
                                        screenHeight,
                                        screenWidth,
                                      ),
                                    ],
                                  );
                                }).toList(),
                                // Show Unassigned area if it has devices
                                if (hasUnassignedDevices) ...[
                                  if (areasToShow.isNotEmpty)
                                    SizedBox(height: screenHeight * 0.015),
                                  _buildExpandableRoomCard(
                                    context,
                                    'Unassigned',
                                    _getAreaIcon('Unassigned'),
                                    viewModel,
                                    screenHeight,
                                    screenWidth,
                                  ),
                                ],
                                SizedBox(
                                  height: screenHeight * 0.08,
                                ), // Extra space for floating button
                              ],
                            );
                          },
                        );
                            },
                          ),
                        ),
                      );
                    },
                  ),
                ),

                SizedBox(height: screenHeight * 0.01),

                // Bottom Navigation
                const BottomNavigationWidget(currentIndex: 1),
              ],
            ),
            // Floating Add Device Button
            Positioned(
              bottom: screenHeight * 0.12, // Above bottom navigation
              right: screenWidth * 0.05,
              child: _buildAddDeviceButton(context, screenHeight, screenWidth),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar(BuildContext context, double screenWidth) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
        vertical: AppSpacing.s16,
      ),
      child: Container(
        height: screenWidth * 0.12, // Responsive height based on screen width
        decoration: BoxDecoration(
          color: AppTheme.createProfileInputBgColor,
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
        ),
        child: Row(
          children: [
            SizedBox(width: screenWidth * 0.04),
            SvgPicture.asset(
              'assets/images/search_light.svg',
              width: screenWidth * 0.05,
              height: screenWidth * 0.05,
              colorFilter: ColorFilter.mode(
                AppTheme.createProfileIconColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(width: screenWidth * 0.03),
            Expanded(
              child: TextField(
                controller: _searchController,
                style: AppTextStyles.body(
                  color: AppTheme.createProfileTitleColor,
                ),
                decoration: InputDecoration(
                  hintText: 'Search',
                  hintStyle: AppTextStyles.body(
                    color: AppTheme.createProfileHintColor,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              ),
            ),
            SizedBox(width: screenWidth * 0.04),
          ],
        ),
      ),
    );
  }

  // Helper function to map area names to icons
  String _getAreaIcon(String areaName) {
    final name = areaName.toLowerCase();
    if (name.contains('living') || name.contains('lounge')) {
      return 'assets/images/livingroom_icon_1.svg';
    } else if (name.contains('kitchen')) {
      return 'assets/images/kitchen_icon_1.svg';
    } else if (name.contains('garage')) {
      return 'assets/images/garage_icon_1.svg';
    } else if (name.contains('bedroom') || name.contains('master')) {
      return 'assets/images/bedroom_icon_1.svg';
    } else if (name.contains('office') || name.contains('study')) {
      return 'assets/images/office_l_icon_1.svg';
    }
    // Default icon
    return 'assets/images/livingroom_icon_1.svg';
  }

  Widget _buildExpandableRoomCard(
    BuildContext context,
    String roomName,
    String iconPath,
    DevicesViewModel viewModel,
    double screenHeight,
    double screenWidth,
  ) {
    final headerStyle = _getAreaHeaderStyle(roomName);

    // If searching, always expand. Otherwise, use normal expansion logic
    final isExpanded = _searchQuery.isNotEmpty
        ? true
        : (_hasUserToggledArea[roomName] == null
            ? viewModel.isRoomExpanded(roomName)
            : viewModel.isRoomExpanded(roomName));

    return Column(
      children: [
        // Room Card Header
        GestureDetector(
          onTap: () {
            // Don't toggle if searching (keep all expanded)
            if (_searchQuery.isEmpty) {
              _hasUserToggledArea[roomName] = true;
              viewModel.toggleRoomExpansion(roomName);
            }
          },
          child: Container(
            width: double.infinity,
            height: screenHeight * 0.08, // Responsive height
            padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            decoration: BoxDecoration(
              color: headerStyle.backgroundColor,
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
              border: Border.all(
                color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                SvgPicture.asset(
                  iconPath,
                  width: screenWidth * 0.06,
                  height: screenWidth * 0.06,
                  colorFilter: ColorFilter.mode(
                    headerStyle.accentColor,
                    BlendMode.srcIn,
                  ),
                ),
                SizedBox(width: screenWidth * 0.04),
                Expanded(
                  child: Text(
                    roomName,
                    style: AppTextStyles.body(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                AnimatedRotation(
                  turns: isExpanded ? 0.25 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.keyboard_arrow_right,
                    color: headerStyle.accentColor,
                    size: screenWidth * 0.06,
                  ),
                ),
              ],
            ),
          ),
        ),

        // Device Sub-list (shown when expanded)
        if (isExpanded) ...[
          SizedBox(height: screenHeight * 0.01),
          _buildDeviceSubList(roomName, screenHeight, screenWidth),
        ],
      ],
    );
  }

  Widget _buildDeviceSubList(
    String roomName,
    double screenHeight,
    double screenWidth,
  ) {
    return Consumer<DevicesViewModel>(
      builder: (context, viewModel, child) {
        // If devices for this specific area are loading, show loading indicator
        if (viewModel.isLoadingAreaDevices(roomName)) {
          return Container(
            width: double.infinity,
            padding: EdgeInsets.all(screenHeight * 0.02),
            decoration: BoxDecoration(
              color: AppTheme.backgroundWhite,
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
              border: Border.all(
                color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: screenWidth * 0.05,
                    height: screenWidth * 0.05,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.splashButtonBackgroundColor,
                      ),
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.01),
                  Text(
                    'Loading devices...',
                    style: AppTextStyles.body(
                      color: AppTheme.createProfileHintColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final allDevices = viewModel.devicesByRoom[roomName] ?? [];
        
        // Filter devices by search query if searching (case-insensitive)
        final devices = _searchQuery.isEmpty
            ? allDevices
            : allDevices.where((device) {
                final deviceName = device.name.toLowerCase();
                final searchLower = _searchQuery.toLowerCase();
                return deviceName.contains(searchLower);
              }).toList();

        // If no devices (or no matching devices when searching), show message
        if (devices.isEmpty) {
          return Container(
            width: double.infinity,
            padding: EdgeInsets.all(screenHeight * 0.02),
            decoration: BoxDecoration(
              color: AppTheme.backgroundWhite,
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
              border: Border.all(
                color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: Center(
              child: Text(
                _searchQuery.isEmpty
                    ? 'No devices in $roomName'
                    : 'No devices found matching "$_searchQuery"',
                style: AppTextStyles.body(
                  color: AppTheme.createProfileHintColor,
                ),
              ),
            ),
          );
        }

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
            border: Border.all(
              color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Column(
            children: devices.asMap().entries.map((entry) {
              int index = entry.key;
              Device device = entry.value;

              return Column(
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      _showDeviceEditDialog(context, device);
                    },
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.04,
                        vertical: screenHeight * 0.02,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.devices,
                            color: AppTheme.createProfileIconColor,
                            size: screenWidth * 0.05,
                          ),
                          SizedBox(width: screenWidth * 0.03),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  device.name,
                                  style: AppTextStyles.body(
                                    color: AppTheme.createProfileTitleColor,
                                  ).copyWith(fontWeight: FontWeight.bold),
                                ),
                                if (device.label.isNotEmpty) ...[
                                  SizedBox(height: screenHeight * 0.005),
                                  Text(
                                    device.label,
                                    style: AppTextStyles.bodySmall(
                                      color: AppTheme.createProfileHintColor,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (index < devices.length - 1)
                    Container(
                      height: 1,
                      margin: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.04,
                      ),
                      color:
                          AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                    ),
                ],
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildAddDeviceButton(
    BuildContext context,
    double screenHeight,
    double screenWidth,
  ) {
    // Determine if device is tablet based on screen width
    final isTablet = screenWidth > 600;

    // Responsive sizing: 40% for phone, 25% for tablet
    final buttonWidth = isTablet ? screenWidth * 0.25 : screenWidth * 0.4;
    final buttonHeight = screenHeight * 0.06;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const SelectDeviceTypeScreen(),
          ),
        );
      },
      child: Container(
        width: buttonWidth,
        height: buttonHeight,
        decoration: BoxDecoration(
          color: AppTheme.splashButtonBackgroundColor,
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add,
              color: AppTheme.textWhite,
              size: screenWidth * 0.05,
            ),
            SizedBox(width: screenWidth * 0.02),
            Text(
              'Add Device',
              style: AppTextStyles.body(
                color: AppTheme.textWhite,
              ).copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeviceEditDialog(BuildContext context, Device device) {
    if (kDebugMode) {
      debugPrint(
        '[DevicesScreen] _showDeviceEditDialog: device=${device.name} id=${device.id}',
      );
    }
    final viewModel = Provider.of<DevicesViewModel>(context, listen: false);
    showAppBottomSheet<void>(
      context,
      isDismissible: false,
      enableDrag: false,
      heightFraction: 0.55,
      builder: (sheetContext) => DeviceEditDialog(
        device: device,
        viewModel: viewModel,
        asBottomSheet: true,
      ),
    );
  }

  void _showSessionExpiredDialog(BuildContext context) {
    final viewModel = Provider.of<DevicesViewModel>(context, listen: false);

    // Reset the flag to prevent multiple dialogs
    viewModel.resetSessionExpired();

    showAppBottomSheet<void>(
      context,
      isDismissible: false,
      enableDrag: false,
      builder: (sheetContext) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Session Expired',
              style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                sheetContext,
                AppSpacing.s12,
              ),
            ),
            Text(
              'Your session has expired. Please login again.',
              style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
            ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (context) => const LoginScreen()),
                    (route) => false,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.splashButtonBackgroundColor,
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
                  elevation: 0,
                ),
                child: Text(
                  'Okay',
                  style: AppTextStyles.body(color: AppTheme.textWhite)
                      .copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AreaHeaderStyle {
  final Color backgroundColor;
  final Color accentColor;
  const _AreaHeaderStyle(this.backgroundColor, this.accentColor);
}

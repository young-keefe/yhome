import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../models/device.dart';
import '../services/areas_service.dart';
import '../theme/app_theme.dart';
import '../viewmodels/devices_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';
import '../widgets/device_edit_dialog.dart';
import 'login_screen.dart';
import 'select_device_type_screen.dart';

class DevicesScreen extends StatelessWidget {
  const DevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => DevicesViewModel(),
      child: const _DevicesScreenContent(),
    );
  }
}

class _DevicesScreenContent extends StatefulWidget {
  const _DevicesScreenContent();

  @override
  State<_DevicesScreenContent> createState() => _DevicesScreenContentState();
}

class _DevicesScreenContentState extends State<_DevicesScreenContent> {
  final Map<String, bool> _hasUserToggledArea = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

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
    
    // Initialize theme based on system preference
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.initializeTheme(context);
      AppTheme.updateStatusBarStyle();

      // Initialize WebSocket connection and fetch areas/devices
      final viewModel = Provider.of<DevicesViewModel>(context, listen: false);
      viewModel.initializeWebSocketConnection();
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
      backgroundColor: AppTheme.backgroundColor,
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
                                      const CircularProgressIndicator(),
                                      SizedBox(height: screenHeight * 0.02),
                                      Text(
                                        'Loading areas...',
                                        style: AppTextStyles.body(
                                          color: AppTheme.textColor.withOpacity(
                                            0.6,
                                          ),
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
                                      color: AppTheme.textColor.withOpacity(
                                        0.6,
                                      ),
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
                                      color: AppTheme.textColor.withOpacity(
                                        0.6,
                                      ),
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
    final isDarkMode = AppTheme.isDarkMode;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
        vertical: AppSpacing.s16,
      ),
      child: Container(
        height: screenWidth * 0.12, // Responsive height based on screen width
        decoration: BoxDecoration(
          color: isDarkMode
              ? AppTheme.discoveryPopupBackground
              : AppTheme.devicesGridBgColor,
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
        ),
        child: Row(
          children: [
            SizedBox(width: screenWidth * 0.04),
            SvgPicture.asset(
              isDarkMode
                  ? 'assets/images/search_dark.svg'
                  : 'assets/images/search_light.svg',
              width: screenWidth * 0.05,
              height: screenWidth * 0.05,
              colorFilter: ColorFilter.mode(
                isDarkMode
                    ? AppTheme.textFieldBorderColor
                    : AppTheme.textFieldHeaderColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(width: screenWidth * 0.03),
            Expanded(
              child: TextField(
                controller: _searchController,
                style: AppTextStyles.body(
                  color: isDarkMode
                      ? AppTheme.textFieldBorderColor
                      : AppTheme.textFieldHeaderColor,
                ),
                decoration: InputDecoration(
                  hintText: 'Search',
                  hintStyle: AppTextStyles.body(
                    color: isDarkMode
                        ? AppTheme.textFieldBorderColor.withOpacity(0.6)
                        : AppTheme.textFieldHeaderColor.withOpacity(0.6),
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              ),
            ),
            GestureDetector(
              onDoubleTap: () {
                AppTheme.toggleDarkMode();
                AppTheme.updateStatusBarStyle();
                setState(() {
                  // Trigger rebuild
                });
              },
              child: SvgPicture.asset(
                isDarkMode
                    ? 'assets/images/search_trail_dark.svg'
                    : 'assets/images/search_trail_light.svg',
                width: screenWidth * 0.05,
                height: screenWidth * 0.05,
                colorFilter: ColorFilter.mode(
                  isDarkMode
                      ? AppTheme.textFieldBorderColor
                      : AppTheme.textFieldHeaderColor,
                  BlendMode.srcIn,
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
    // If searching, always expand. Otherwise, use normal expansion logic
    final isExpanded = _searchQuery.isNotEmpty
        ? true
        : (_hasUserToggledArea[roomName] == null
            ? viewModel.isRoomExpanded(roomName)
            : viewModel.isRoomExpanded(roomName));
    final isDarkMode = AppTheme.isDarkMode;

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
              color:
                  AppTheme.popupButtonColor, // Use theme color for room cards
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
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
                    AppTheme.serverIconBackground,
                    BlendMode.srcIn,
                  ),
                ),
                SizedBox(width: screenWidth * 0.04),
                Expanded(
                  child: Text(
                    roomName,
                    style: AppTextStyles.body(
                      color: AppTheme.serverIconBackground,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                AnimatedRotation(
                  turns: isExpanded ? 0.25 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    Icons.keyboard_arrow_right,
                    color: AppTheme.serverIconBackground,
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
    final isDarkMode = AppTheme.isDarkMode;

    return Consumer<DevicesViewModel>(
      builder: (context, viewModel, child) {
        // If devices for this specific area are loading, show loading indicator
        if (viewModel.isLoadingAreaDevices(roomName)) {
          return Container(
            width: double.infinity,
            padding: EdgeInsets.all(screenHeight * 0.02),
            decoration: BoxDecoration(
              color: AppTheme.backgroundColor,
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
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
                        isDarkMode
                            ? AppTheme.textFieldBorderColor
                            : AppTheme.textFieldHeaderColor,
                      ),
                    ),
                  ),
                  SizedBox(height: screenHeight * 0.01),
                  Text(
                    'Loading devices...',
                    style: AppTextStyles.body(
                      color: isDarkMode
                          ? AppTheme.textFieldBorderColor
                          : AppTheme.textFieldHeaderColor,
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
              color: AppTheme.backgroundColor,
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
            ),
            child: Center(
              child: Text(
                _searchQuery.isEmpty
                    ? 'No devices in $roomName'
                    : 'No devices found matching "$_searchQuery"',
                style: AppTextStyles.body(
                  color: isDarkMode
                      ? AppTheme.textFieldBorderColor
                      : AppTheme.textFieldHeaderColor,
                ),
              ),
            ),
          );
        }

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppTheme.backgroundColor,
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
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
                            color: isDarkMode
                                ? AppTheme.textFieldBorderColor
                                : AppTheme.textFieldHeaderColor,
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
                                    color: isDarkMode
                                        ? AppTheme.textColor
                                        : AppTheme.textColor,
                                  ).copyWith(fontWeight: FontWeight.bold),
                                ),
                                if (device.label.isNotEmpty) ...[
                                  SizedBox(height: screenHeight * 0.005),
                                  Text(
                                    device.label,
                                    style: AppTextStyles.bodySmall(
                                      color: isDarkMode
                                          ? AppTheme.textFieldBorderColor
                                          : AppTheme.textFieldHeaderColor,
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
                      color: isDarkMode
                          ? AppTheme.textFieldBorderColor
                          : AppTheme.secondaryLightGray,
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
          color: AppTheme.addDeviceBgColor,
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
              color: AppTheme.addDeviceTextColor,
              size: screenWidth * 0.05,
            ),
            SizedBox(width: screenWidth * 0.02),
            Text(
              'Add Device',
              style: AppTextStyles.body(
                color: AppTheme.addDeviceTextColor,
              ).copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeviceEditDialog(BuildContext context, Device device) {
    final viewModel = Provider.of<DevicesViewModel>(context, listen: false);
    showDialog(
      context: context,
      barrierDismissible: false, // Prevent accidental dismissal
      useRootNavigator: true,
      builder: (BuildContext dialogContext) {
        return DeviceEditDialog(device: device, viewModel: viewModel);
      },
    );
  }

  void _showSessionExpiredDialog(BuildContext context) {
    final viewModel = Provider.of<DevicesViewModel>(context, listen: false);

    // Reset the flag to prevent multiple dialogs
    viewModel.resetSessionExpired();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        final screenWidth = MediaQuery.of(context).size.width;
        final screenHeight = MediaQuery.of(context).size.height;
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
              fontSize: screenWidth * 0.05,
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
}

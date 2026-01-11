import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/set_location_viewmodel.dart';
import '../widgets/location_permission_dialog.dart';
import 'detected_devices_screen.dart';

class SetLocationScreen extends StatefulWidget {
  const SetLocationScreen({super.key});

  @override
  State<SetLocationScreen> createState() => _SetLocationScreenState();
}

class _SetLocationScreenState extends State<SetLocationScreen> {
  final _addressController = TextEditingController();
  final MapController _mapController = MapController();
  LatLng? _selectedLocation;

  @override
  void initState() {
    super.initState();
    // Set status bar style
    AppTheme.updateStatusBarStyle();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkLocationPermission();
    });
  }

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _checkLocationPermission() async {
    final viewModel = Provider.of<SetLocationViewModel>(context, listen: false);
    final hasPermission = await viewModel.checkLocationPermission();

    if (!hasPermission) {
      _showLocationPermissionDialog();
    } else {
      await viewModel.getCurrentLocation();
      _moveMapToCurrentLocation(viewModel);
    }
  }

  void _moveMapToCurrentLocation(SetLocationViewModel viewModel) {
    if (viewModel.currentPosition != null) {
      final currentLocation = LatLng(
        viewModel.currentPosition!.latitude,
        viewModel.currentPosition!.longitude,
      );

      setState(() {
        _selectedLocation = currentLocation;
      });

      _mapController.move(currentLocation, 13.5);

      // Get address for the current location
      _getAddressForLocation(currentLocation);
    }
  }

  void _showLocationPermissionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => LocationPermissionDialog(
        onOkPressed: () async {
          Navigator.of(context).pop();
          final viewModel = Provider.of<SetLocationViewModel>(
            context,
            listen: false,
          );
          await viewModel.requestLocationPermission();
          _moveMapToCurrentLocation(viewModel);
        },
      ),
    );
  }

  Future<void> _getAddressForLocation(LatLng location) async {
    final viewModel = Provider.of<SetLocationViewModel>(context, listen: false);
    try {
      final address = await viewModel.getAddressFromCoordinates(
        location.latitude,
        location.longitude,
      );

      if (address != null && mounted) {
        setState(() {
          _addressController.text = address;
        });
      }
    } catch (e) {
      // Error getting address
    }
  }

  void _onMapTap(TapPosition tapPosition, LatLng location) {
    setState(() {
      _selectedLocation = location;
    });

    // Get address for the new location
    _getAddressForLocation(location);
  }

  void _setLocation() async {
    final viewModel = Provider.of<SetLocationViewModel>(context, listen: false);

    // Use selected location if available, otherwise use address
    if (_selectedLocation != null) {
      // Set the selected coordinates
      viewModel.setSelectedLocation(
        _selectedLocation!.latitude,
        _selectedLocation!.longitude,
      );
    } else if (_addressController.text.isNotEmpty) {
      viewModel.setManualLocation(_addressController.text);
    }

    // Save location and update Home Assistant configuration
    final success = await viewModel.saveLocation();

    if (success) {
      // Navigate to detected devices screen on success
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const DetectedDevicesScreen()),
        );
      }
    } else {
      // Show error message if save failed
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(viewModel.errorMessage ?? 'Failed to save location'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: Consumer<SetLocationViewModel>(
          builder: (context, viewModel, child) {
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: ResponsiveUtils.getResponsiveContainerWidth(
                    context,
                  ),
                ),
                child: SingleChildScrollView(
                  padding: ResponsiveUtils.getResponsiveHorizontalPadding(
                    context,
                  ),
                  child: Column(
                    children: [
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),

                      // Progress indicators
                      _buildProgressIndicators(),

                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),

                      // Title
                      Text(
                        'Location',
                        style:
                            AppTextStyles.h2(
                              color: AppTheme.onboardingTitleColor,
                            ).copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                32,
                              ),
                            ),
                      ),

                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s12,
                        ),
                      ),

                      // Description
                      Text(
                        'This will determine configurations like temperature units, weather information, etc.',
                        style: AppTextStyles.body(color: AppTheme.hintsColor)
                            .copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                14,
                              ),
                            ),
                        textAlign: TextAlign.center,
                      ),

                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),

                      // Location input and map section
                      _buildLocationCard(viewModel),

                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s32,
                        ),
                      ),

                      // Set Location Button
                      _buildSetLocationButton(viewModel),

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
            );
          },
        ),
      ),
    );
  }

  Widget _buildProgressIndicators() {
    final dotSize = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s8,
    );
    final dotSpacing = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s8,
    );
    final activeDotWidth = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s16,
    );
    final inactiveDotWidth = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s36,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: inactiveDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarInactive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: inactiveDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarInactive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: activeDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarActive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: inactiveDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarInactive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
      ],
    );
  }

  Widget _buildLocationCard(SetLocationViewModel viewModel) {
    return Container(
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppTheme.formCardBackground,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor,
            blurRadius: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
            offset: Offset(
              0,
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s2),
            ),
          ),
        ],
      ),
      child: Column(
        children: [
          // Address input field
          _buildAddressInputField(viewModel),

          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),

          // Map display
          _buildMapDisplay(viewModel),
        ],
      ),
    );
  }

  Widget _buildAddressInputField(SetLocationViewModel viewModel) {
    return Container(
      padding: EdgeInsets.only(
        top: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Stack(
        children: [
          TextFormField(
            controller: _addressController,
            readOnly: true, // Make field read-only
            style: AppTextStyles.body(color: AppTheme.onboardingTitleColor)
                .copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                ),
            decoration: InputDecoration(
              hintText: 'Tap location icon to get address',
              hintStyle: AppTextStyles.body(color: AppTheme.hintsColor)
                  .copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      16,
                    ),
                  ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide(
                  color: AppTheme.textFieldBorderColor,
                  width: 1,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide(
                  color: AppTheme.textFieldBorderColor,
                  width: 1,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide(
                  color: AppTheme.textFieldBorderColor,
                  width: 2,
                ),
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
                vertical: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
              prefixIcon: Icon(
                Icons.location_on,
                color: AppTheme.textFieldBorderColor,
                size: ResponsiveUtils.getResponsiveIconSize(context, 20),
              ),
              suffixIcon: IconButton(
                onPressed: viewModel.isLoading
                    ? null
                    : () async {
                        // Get current location and update address
                        await viewModel.getCurrentLocation();
                        if (viewModel.currentPosition != null) {
                          _addressController.text = viewModel.address;
                          _moveMapToCurrentLocation(viewModel);
                        }
                      },
                icon: Icon(
                  Icons.my_location,
                  color: AppTheme.textFieldBorderColor,
                  size: ResponsiveUtils.getResponsiveIconSize(context, 20),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapDisplay(SetLocationViewModel viewModel) {
    // Default location (0,0) if no permission or location available
    final defaultLocation = const LatLng(0.0, 0.0);
    final currentLocation = viewModel.currentPosition != null
        ? LatLng(
            viewModel.currentPosition!.latitude,
            viewModel.currentPosition!.longitude,
          )
        : defaultLocation;

    return Container(
      height: 400,
      decoration: BoxDecoration(
        color: AppTheme.formCardBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.textFieldBorderColor, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          children: [
            // OpenStreetMap
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: currentLocation,
                initialZoom: viewModel.hasLocationPermission ? 13.5 : 2.0,
                minZoom: 1.0,
                maxZoom: 18.0,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all,
                ),
                onTap: _onMapTap,
              ),
              children: [
                // OpenStreetMap tiles
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.young.home.young_home',
                  maxZoom: 18,
                ),

                // Location marker (selected location or current location)
                if (_selectedLocation != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _selectedLocation!,
                        width: 40,
                        height: 40,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.serverIconColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.location_on,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),

            // Loading overlay
            if (viewModel.isLoading)
              Container(
                width: double.infinity,
                height: double.infinity,
                color: Colors.black.withValues(alpha: 0.3),
                child: const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              ),

            // Refresh button
            Positioned(
              bottom: 30,
              right: 10,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.welcomeTabBarActive,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: IconButton(
                  onPressed: viewModel.isLoading
                      ? null
                      : () async {
                          await viewModel.refreshLocation();
                          if (viewModel.currentPosition != null) {
                            _addressController.text = viewModel.address;
                            _moveMapToCurrentLocation(viewModel);
                          }
                        },
                  icon: const Icon(
                    Icons.refresh,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ),

            // Location permission status indicator
            if (!viewModel.hasLocationPermission)
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.location_off,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Location not available',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // Map credits
            Positioned(
              bottom: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Ukrainian flag icon
                    Container(
                      width: 12,
                      height: 8,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF005BBB), Color(0xFFFFD700)],
                          stops: [0.5, 0.5],
                        ),
                        borderRadius: BorderRadius.circular(1),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Leaflet | © OpenStreetMap, © CARTO',
                      style: TextStyle(
                        color: Colors.black87,
                        fontSize: 10,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Additional credits at bottom
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                ),
                child: RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 9,
                      fontWeight: FontWeight.w300,
                    ),
                    children: [
                      const TextSpan(text: 'Powered by '),
                      WidgetSpan(
                        child: GestureDetector(
                          onTap: () async {
                            final Uri url = Uri.parse(
                              'https://www.openstreetmap.org/',
                            );
                            try {
                              if (await canLaunchUrl(url)) {
                                await launchUrl(
                                  url,
                                  mode: LaunchMode.platformDefault,
                                );
                              } else {
                                // Fallback: try to launch with external application
                                await launchUrl(
                                  url,
                                  mode: LaunchMode.externalApplication,
                                );
                              }
                            } catch (e) {
                              // Show error message
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Unable to open OpenStreetMap website',
                                    ),
                                    duration: Duration(seconds: 3),
                                  ),
                                );
                              }
                            }
                          },
                          child: Text(
                            'OpenStreetMap',
                            style: TextStyle(
                              decoration: TextDecoration.underline,
                              color: Colors.blue,
                              fontSize: 9,
                              fontWeight: FontWeight.w300,
                            ),
                          ),
                        ),
                      ),
                      const TextSpan(text: ' ('),
                      WidgetSpan(
                        child: GestureDetector(
                          onTap: () async {
                            final Uri url = Uri.parse(
                              'https://osmfoundation.org/wiki/Privacy_Policy',
                            );
                            try {
                              if (await canLaunchUrl(url)) {
                                await launchUrl(
                                  url,
                                  mode: LaunchMode.platformDefault,
                                );
                              } else {
                                // Fallback: try to launch with external application
                                await launchUrl(
                                  url,
                                  mode: LaunchMode.externalApplication,
                                );
                              }
                            } catch (e) {
                              // Show error message
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Unable to open Privacy Policy',
                                    ),
                                    duration: Duration(seconds: 3),
                                  ),
                                );
                              }
                            }
                          },
                          child: Text(
                            'Privacy policy',
                            style: TextStyle(
                              decoration: TextDecoration.underline,
                              color: Colors.blue,
                              fontSize: 9,
                              fontWeight: FontWeight.w300,
                            ),
                          ),
                        ),
                      ),
                      const TextSpan(text: ')'),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSetLocationButton(SetLocationViewModel viewModel) {
    return Container(
      width: ResponsiveUtils.isMobile(context)
          ? MediaQuery.of(context).size.width *
                0.6 // 60% width for mobile
          : MediaQuery.of(context).size.width * 0.4, // 40% width for tablet
      height: ResponsiveUtils.getResponsiveButtonHeight(context),
      decoration: BoxDecoration(
        color: AppTheme.welcomeStartButtonBg,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor,
            blurRadius: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
            offset: Offset(
              0,
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s2),
            ),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: viewModel.isLoading ? null : _setLocation,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
          ),
          child: Center(
            child: viewModel.isLoading
                ? SizedBox(
                    width: ResponsiveUtils.getResponsiveIconSize(context, 20),
                    height: ResponsiveUtils.getResponsiveIconSize(context, 20),
                    child: CircularProgressIndicator(
                      strokeWidth: ResponsiveUtils.isMobile(context) ? 2 : 3,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: AppTheme.welcomeStartButtonText,
                        size: ResponsiveUtils.getResponsiveIconSize(
                          context,
                          20,
                        ),
                      ),
                      SizedBox(
                        width: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s8,
                        ),
                      ),
                      Text(
                        'Set Location',
                        style:
                            AppTextStyles.button(
                              color: AppTheme.welcomeStartButtonText,
                            ).copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                16,
                              ),
                            ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

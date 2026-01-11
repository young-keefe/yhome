import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/general_settings_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';

class GeneralSettingsScreen extends StatefulWidget {
  const GeneralSettingsScreen({super.key});

  @override
  State<GeneralSettingsScreen> createState() => _GeneralSettingsScreenState();
}

class _GeneralSettingsScreenState extends State<GeneralSettingsScreen> {
  final _homeNameController = TextEditingController();
  final _addressController = TextEditingController();
  final MapController _mapController = MapController();
  LatLng? _selectedLocation;
  GeneralSettingsViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    AppTheme.updateStatusBarStyle();
  }

  void _initializeViewModel(GeneralSettingsViewModel viewModel) {
    if (_viewModel != null) return; // Already initialized
    _viewModel = viewModel;

    // Listen to viewModel changes to update fields
    viewModel.addListener(_onViewModelChanged);

    // Defer loading settings until after build phase completes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Load settings and initialize fields
        viewModel.loadSettings().then((_) {
          if (mounted) {
            _initializeFromViewModel(viewModel);
          }
        });
      }
    });
  }

  void _onViewModelChanged() {
    if (mounted) {
      final viewModel = _viewModel;
      if (viewModel == null) return;

      // Only update home name from viewModel if controller is empty
      // This prevents overwriting user input
      if (viewModel.homeName.isNotEmpty && _homeNameController.text.isEmpty) {
        _homeNameController.text = viewModel.homeName;
      }

      // Update address if changed and not empty
      if (viewModel.address.isNotEmpty &&
          _addressController.text != viewModel.address) {
        _addressController.text = viewModel.address;
      }

      // Update map location if position changed
      if (viewModel.currentPosition != null) {
        final newLocation = LatLng(
          viewModel.currentPosition!.latitude,
          viewModel.currentPosition!.longitude,
        );
        if (_selectedLocation == null ||
            _selectedLocation!.latitude != newLocation.latitude ||
            _selectedLocation!.longitude != newLocation.longitude) {
          setState(() {
            _selectedLocation = newLocation;
          });
          Future.delayed(const Duration(milliseconds: 200), () {
            if (mounted && _selectedLocation != null) {
              _mapController.move(_selectedLocation!, 13.5);
            }
          });
        }
      }
    }
  }

  void _initializeFromViewModel(GeneralSettingsViewModel viewModel) {
    if (mounted) {
      setState(() {
        // Update home name only if controller is empty (initial load)
        if (viewModel.homeName.isNotEmpty && _homeNameController.text.isEmpty) {
          _homeNameController.text = viewModel.homeName;
        }

        // Update address only if controller is empty (initial load)
        if (viewModel.address.isNotEmpty && _addressController.text.isEmpty) {
          _addressController.text = viewModel.address;
        }

        // Update map location - similar to set_location_screen
        if (viewModel.currentPosition != null) {
          final location = LatLng(
            viewModel.currentPosition!.latitude,
            viewModel.currentPosition!.longitude,
          );
          _selectedLocation = location;

          // Move map to the loaded location after a delay
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted && _selectedLocation != null) {
              _mapController.move(_selectedLocation!, 13.5);
            }
          });
        }
      });
    }
  }

  @override
  void dispose() {
    // Remove listener
    _viewModel?.removeListener(_onViewModelChanged);

    _homeNameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _getAddressForLocation(LatLng location) async {
    final viewModel = _viewModel;
    if (viewModel == null) return;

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

    // Update viewModel position
    final viewModel = _viewModel;
    if (viewModel != null) {
      viewModel.setLocationFromCoordinates(
        location.latitude,
        location.longitude,
      );
    }

    // Get address for the new location
    _getAddressForLocation(location);
  }

  void _moveMapToCurrentLocation(GeneralSettingsViewModel viewModel) {
    if (viewModel.currentPosition != null) {
      final currentLocation = LatLng(
        viewModel.currentPosition!.latitude,
        viewModel.currentPosition!.longitude,
      );

      setState(() {
        _selectedLocation = currentLocation;
      });

      _mapController.move(currentLocation, 13.5);

      // Update address from viewModel (already fetched in getCurrentLocation)
      if (viewModel.address.isNotEmpty) {
        _addressController.text = viewModel.address;
      } else {
        // Get address for the current location if not already available
        _getAddressForLocation(currentLocation);
      }
    }
  }

  Future<void> _saveSettings() async {
    // Use stored viewModel reference instead of Provider.of to avoid context issues
    final viewModel = _viewModel;
    if (viewModel == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Settings not initialized',
              style: AppTextStyles.body(color: Colors.white),
            ),
            backgroundColor: AppTheme.personDetailsDeleteText,
            duration: const Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    // Update all values from UI before saving
    // 1. Update home name from text field - ALWAYS use what's in the controller
    // Get the value directly from controller to ensure we have the latest user input
    final homeName = _homeNameController.text.trim();

    // Temporarily remove listener to prevent it from interfering
    viewModel.removeListener(_onViewModelChanged);

    // Update viewModel with the value from controller
    viewModel.setHomeName(homeName);

    // Re-add listener after update
    viewModel.addListener(_onViewModelChanged);

    // 2. Update location in viewModel if map location was changed
    // This ensures the location from the map is saved
    if (_selectedLocation != null) {
      viewModel.setLocationFromCoordinates(
        _selectedLocation!.latitude,
        _selectedLocation!.longitude,
      );
    }

    // 3. Save all settings together (home name, temperature unit, location)
    final success = await viewModel.saveSettings();

    if (mounted) {
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Settings saved successfully',
              style: AppTextStyles.body(color: Colors.white),
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
        Navigator.of(context).pop();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              viewModel.errorMessage ?? 'Failed to save settings',
              style: AppTextStyles.body(color: Colors.white),
            ),
            backgroundColor: AppTheme.personDetailsDeleteText,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => GeneralSettingsViewModel(),
      child: Builder(
        builder: (context) {
          // Initialize viewModel after Provider is available
          final viewModel = Provider.of<GeneralSettingsViewModel>(
            context,
            listen: false,
          );
          _initializeViewModel(viewModel);

          return ValueListenableBuilder<bool>(
            valueListenable: AppTheme.themeNotifier,
            builder: (context, isDarkMode, child) {
              return Scaffold(
                backgroundColor: AppTheme.peopleBackground,
                body: SafeArea(
                  child: Column(
                    children: [
                      // Header
                      _buildHeader(context),

                      // Content
                      Expanded(child: _buildContent(context)),

                      // Bottom Navigation
                      const BottomNavigationWidget(currentIndex: 3),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s20,
        ),
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Row(
        children: [
          // Back Button
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Icon(
                Icons.arrow_back,
                size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                color: AppTheme.peopleTextColor,
              ),
            ),
          ),
          SizedBox(
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          // Title
          Text(
            'General',
            style: AppTextStyles.h4(color: AppTheme.peopleTextColor).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 24),
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          // Save Button
          Consumer<GeneralSettingsViewModel>(
            builder: (context, viewModel, child) {
              return TextButton(
                onPressed: viewModel.isLoading ? null : _saveSettings,
                child: Text(
                  AppConstants.save,
                  style: AppTextStyles.body(
                    color: viewModel.isLoading
                        ? AppTheme.peopleTextColor.withOpacity(0.5)
                        : AppTheme.peopleTextColor,
                  ).copyWith(fontWeight: FontWeight.bold),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    return Consumer<GeneralSettingsViewModel>(
      builder: (context, viewModel, child) {
        // Only update fields during initial load, not during user interaction
        // This prevents overwriting user input
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !viewModel.isLoading) {
            // Only update home name if controller is empty (initial load)
            if (viewModel.homeName.isNotEmpty &&
                _homeNameController.text.isEmpty) {
              _homeNameController.text = viewModel.homeName;
            }

            // Only update address if controller is empty (initial load)
            if (viewModel.address.isNotEmpty &&
                _addressController.text.isEmpty) {
              _addressController.text = viewModel.address;
            }

            // Update map location (this is safe as it doesn't affect text input)
            if (viewModel.currentPosition != null) {
              final newLocation = LatLng(
                viewModel.currentPosition!.latitude,
                viewModel.currentPosition!.longitude,
              );
              if (_selectedLocation == null ||
                  (_selectedLocation!.latitude != newLocation.latitude ||
                      _selectedLocation!.longitude != newLocation.longitude)) {
                setState(() {
                  _selectedLocation = newLocation;
                });
                Future.delayed(const Duration(milliseconds: 300), () {
                  if (mounted && _selectedLocation != null) {
                    _mapController.move(_selectedLocation!, 13.5);
                  }
                });
              }
            }
          }
        });

        if (viewModel.isLoading && _homeNameController.text.isEmpty) {
          return Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(
                AppTheme.peopleTextColor,
              ),
            ),
          );
        }

        return SingleChildScrollView(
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Home Name Section
              _buildHomeNameSection(context),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s24,
                ),
              ),

              // Temperature Unit System Section
              _buildTemperatureUnitSection(context, viewModel),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s24,
                ),
              ),

              // Location Section
              _buildLocationSection(context, viewModel),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHomeNameSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Home Name',
          style: AppTextStyles.body(color: AppTheme.peopleTextColor).copyWith(
            fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
        ),
        TextField(
          controller: _homeNameController,
          style: AppTextStyles.body(color: AppTheme.peopleTextColor),
          decoration: InputDecoration(
            hintText: 'Home',
            hintStyle: AppTextStyles.body(
              color: AppTheme.peopleTextColor.withOpacity(0.5),
            ),
            filled: true,
            fillColor: AppTheme.profileCardBackground,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
              ),
              borderSide: BorderSide(
                color: AppTheme.peopleListItemBorderColor,
                width: 1,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
              ),
              borderSide: BorderSide(
                color: AppTheme.peopleListItemBorderColor,
                width: 1,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
              ),
              borderSide: BorderSide(
                color: AppTheme.peopleListItemBorderColor,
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
          ),
        ),
      ],
    );
  }

  Widget _buildTemperatureUnitSection(
    BuildContext context,
    GeneralSettingsViewModel viewModel,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Temperature Unit System',
          style: AppTextStyles.body(color: AppTheme.peopleTextColor).copyWith(
            fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.profileCardBackground,
            borderRadius: BorderRadius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
            ),
            border: Border.all(
              color: AppTheme.peopleListItemBorderColor,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildTemperatureUnitButton(
                  context,
                  'Fahrenheit (°F)',
                  'imperial',
                  viewModel.isFahrenheit,
                  () => viewModel.setTemperatureUnit('imperial'),
                ),
              ),
              Expanded(
                child: _buildTemperatureUnitButton(
                  context,
                  'Celsius (°C)',
                  'metric',
                  viewModel.isCelsius,
                  () => viewModel.setTemperatureUnit('metric'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTemperatureUnitButton(
    BuildContext context,
    String label,
    String unit,
    bool isSelected,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          vertical: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s12,
          ),
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.serverIconBackground
              : AppTheme.profileCardBackground,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
          ),
        ),
        child: Center(
          child: Text(
            label,
            style:
                AppTextStyles.body(
                  color: isSelected
                      ? AppTheme.serverIconColor
                      : AppTheme.peopleTextColor,
                ).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 14),
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
          ),
        ),
      ),
    );
  }

  Widget _buildLocationSection(
    BuildContext context,
    GeneralSettingsViewModel viewModel,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Location',
          style: AppTextStyles.body(color: AppTheme.peopleTextColor).copyWith(
            fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        Container(
          padding: EdgeInsets.all(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
          decoration: BoxDecoration(
            color: AppTheme.profileCardBackground,
            borderRadius: BorderRadius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
            ),
            border: Border.all(
              color: AppTheme.peopleListItemBorderColor,
              width: 1,
            ),
          ),
          child: Column(
            children: [
              // Address input field
              _buildAddressInputField(context, viewModel),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),

              // Map display
              _buildMapDisplay(context, viewModel),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAddressInputField(
    BuildContext context,
    GeneralSettingsViewModel viewModel,
  ) {
    return TextField(
      controller: _addressController,
      style: AppTextStyles.body(color: AppTheme.peopleTextColor),
      decoration: InputDecoration(
        hintText: 'Address',
        hintStyle: AppTextStyles.body(
          color: AppTheme.peopleTextColor.withOpacity(0.5),
        ),
        filled: true,
        fillColor: AppTheme.peopleBackground,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
          ),
          borderSide: BorderSide(
            color: AppTheme.peopleListItemBorderColor,
            width: 1,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
          ),
          borderSide: BorderSide(
            color: AppTheme.peopleListItemBorderColor,
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
          ),
          borderSide: BorderSide(
            color: AppTheme.peopleListItemBorderColor,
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
          Icons.search,
          color: AppTheme.peopleTextColor.withOpacity(0.7),
          size: ResponsiveUtils.getResponsiveIconSize(context, 20),
        ),
        suffixIcon: IconButton(
          onPressed: viewModel.isLoading
              ? null
              : () async {
                  if (!viewModel.hasLocationPermission) {
                    final granted = await viewModel.requestLocationPermission();
                    if (!granted) {
                      return;
                    }
                  }
                  await viewModel.getCurrentLocation();
                  if (viewModel.currentPosition != null && mounted) {
                    _moveMapToCurrentLocation(viewModel);
                  }
                },
          icon: Icon(
            Icons.my_location,
            color: AppTheme.peopleTextColor.withOpacity(0.7),
            size: ResponsiveUtils.getResponsiveIconSize(context, 20),
          ),
        ),
      ),
    );
  }

  Widget _buildMapDisplay(
    BuildContext context,
    GeneralSettingsViewModel viewModel,
  ) {
    final defaultLocation = const LatLng(0.0, 0.0);
    final currentLocation = viewModel.currentPosition != null
        ? LatLng(
            viewModel.currentPosition!.latitude,
            viewModel.currentPosition!.longitude,
          )
        : (_selectedLocation ?? defaultLocation);

    return Container(
      height: ResponsiveUtils.getResponsiveSpacing(context, 400),
      decoration: BoxDecoration(
        color: AppTheme.profileCardBackground,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
        ),
        border: Border.all(color: AppTheme.peopleListItemBorderColor, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
        ),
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
                // OpenStreetMap tiles (using HTTP)
                TileLayer(
                  urlTemplate: 'http://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.young.home.young_home',
                  maxZoom: 18,
                ),

                // Location marker
                if (_selectedLocation != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _selectedLocation!,
                        width: ResponsiveUtils.getResponsiveIconSize(
                          context,
                          40,
                        ),
                        height: ResponsiveUtils.getResponsiveIconSize(
                          context,
                          40,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppTheme.serverIconColor,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.home,
                            color: Colors.white,
                            size: ResponsiveUtils.getResponsiveIconSize(
                              context,
                              20,
                            ),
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
                color: Colors.black.withOpacity(0.3),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

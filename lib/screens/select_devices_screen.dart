import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/automate_viewmodel.dart';
import '../viewmodels/select_devices_viewmodel.dart';
import 'select_states_screen.dart';

class SelectDevicesScreen extends StatelessWidget {
  final bool isAutomationFlow;
  final String? titleOverride;
  final String? subtitleOverride;
  final bool isEditMode;
  final String? editSceneId;
  final String? editAutomationId;
  final String? initialSceneName;
  final String? initialAutomationName;
  final AutomateViewModel? automateViewModel;

  const SelectDevicesScreen({
    super.key,
    this.isAutomationFlow = false,
    this.titleOverride,
    this.subtitleOverride,
    this.isEditMode = false,
    this.editSceneId,
    this.editAutomationId,
    this.initialSceneName,
    this.initialAutomationName,
    this.automateViewModel,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => SelectDevicesViewModel(
        isEditMode: isEditMode,
        editSceneId: editSceneId,
        editAutomationId: editAutomationId,
        automateViewModel: automateViewModel,
      ),
      child: _SelectDevicesScreenContent(
        isAutomationFlow: isAutomationFlow,
        titleOverride: titleOverride,
        subtitleOverride: subtitleOverride,
        isEditMode: isEditMode,
        editSceneId: editSceneId,
        editAutomationId: editAutomationId,
        initialSceneName: initialSceneName,
        initialAutomationName: initialAutomationName,
        automateViewModel: automateViewModel,
      ),
    );
  }
}

class _SelectDevicesScreenContent extends StatefulWidget {
  final bool isAutomationFlow;
  final String? titleOverride;
  final String? subtitleOverride;
  final bool isEditMode;
  final String? editSceneId;
  final String? editAutomationId;
  final String? initialSceneName;
  final String? initialAutomationName;
  final AutomateViewModel? automateViewModel;

  const _SelectDevicesScreenContent({
    required this.isAutomationFlow,
    this.titleOverride,
    this.subtitleOverride,
    required this.isEditMode,
    this.editSceneId,
    this.editAutomationId,
    this.initialSceneName,
    this.initialAutomationName,
    this.automateViewModel,
  });

  @override
  State<_SelectDevicesScreenContent> createState() =>
      _SelectDevicesScreenContentState();
}

class _SelectDevicesScreenContentState
    extends State<_SelectDevicesScreenContent> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.updateStatusBarStyle();
      // Always fetch devices when screen loads to ensure fresh data
      final viewModel = Provider.of<SelectDevicesViewModel>(
        context,
        listen: false,
      );
      if (!viewModel.isLoading) {
        viewModel.fetchEntities();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    const isDarkMode = false;

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            _buildHeader(context, screenWidth, isDarkMode),

            // Search Bar
            _buildSearchBar(context, screenWidth, isDarkMode),

            if (widget.isAutomationFlow && widget.subtitleOverride != null)
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.05,
                  vertical: screenHeight * 0.01,
                ),
                child: Text(
                  widget.subtitleOverride!,
                  style: AppTextStyles.bodySmall(
                    color: AppTheme.createProfileHintColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

            SizedBox(height: screenHeight * 0.02),

            // Device List
            Expanded(
              child: _buildDeviceList(
                context,
                screenHeight,
                screenWidth,
                isDarkMode,
              ),
            ),

            // Bottom Navigation
            _buildBottomNavigation(
              context,
              screenWidth,
              screenHeight,
              isDarkMode,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
        vertical: AppSpacing.s16,
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(
              Icons.close,
              color: AppTheme.createProfileTitleColor,
              size: screenWidth * 0.06,
            ),
          ),
          Expanded(
            child: Text(
              widget.titleOverride ??
                  (widget.isAutomationFlow
                      ? 'Device Trigger(s)'
                      : 'Select Device(s)'),
              textAlign: TextAlign.center,
              style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
            ),
          ),
          SizedBox(width: screenWidth * 0.06), // Balance the close button
        ],
      ),
    );
  }

  Widget _buildSearchBar(
    BuildContext context,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
        vertical: AppSpacing.s16,
      ),
      child: Container(
        height: screenWidth * 0.12,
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
              child: Text(
                AppConstants.searchPlaceholder,
                style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
              ),
            ),
            SvgPicture.asset(
              'assets/images/search_trail_light.svg',
              width: screenWidth * 0.05,
              height: screenWidth * 0.05,
              colorFilter: ColorFilter.mode(
                AppTheme.createProfileIconColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(width: screenWidth * 0.04),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceList(
    BuildContext context,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Consumer<SelectDevicesViewModel>(
      builder: (context, viewModel, child) {
        if (viewModel.isLoading) {
          return Center(
            child: CircularProgressIndicator(
              color: AppTheme.splashButtonBackgroundColor,
            ),
          );
        }

        if (viewModel.error != null) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  color: AppTheme.createProfileErrorTextColor,
                  size: screenWidth * 0.15,
                ),
                SizedBox(height: screenHeight * 0.02),
                Text(
                  viewModel.error!,
                  style: AppTextStyles.body(
                    color: AppTheme.createProfileTitleColor,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: screenHeight * 0.02),
                ElevatedButton(
                  onPressed: () => viewModel.fetchEntities(),
                  child: Text('Retry'),
                ),
              ],
            ),
          );
        }

        if (viewModel.devices.isEmpty) {
          return Center(
            child: Text(
              'No devices found',
              style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
            ),
          );
        }

        return Container(
          margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            border: Border.all(
              color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
              width: 1,
            ),
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: viewModel.devices.length,
              itemBuilder: (context, index) {
                final device = viewModel.devices[index];
                return _buildDeviceItem(
                  context,
                  device,
                  viewModel,
                  screenHeight,
                  screenWidth,
                  isDarkMode,
                  index < viewModel.devices.length - 1,
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildDeviceItem(
    BuildContext context,
    DeviceItem device,
    SelectDevicesViewModel viewModel,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
    bool showDivider,
  ) {
    // Check if device has media player entities
    final entities = viewModel.getEntitiesForDevice(device.id);
    final hasMediaPlayer = entities.any((entity) {
      final entityId = entity['ei']?.toString() ?? '';
      return entityId.startsWith('media_player.');
    });
    
    return Column(
      children: [
        GestureDetector(
          onTap: () => viewModel.toggleDeviceSelection(device.id),
          child: Container(
            padding: EdgeInsets.symmetric(
              vertical: screenHeight * 0.02,
              horizontal: screenWidth * 0.04,
            ),
            child: Row(
              children: [
                // Checkbox
                Container(
                  width: screenWidth * 0.06,
                  height: screenWidth * 0.06,
                  decoration: BoxDecoration(
                    color: device.isSelected
                        ? AppTheme.splashButtonBackgroundColor
                        : Colors.transparent,
                    border: Border.all(
                      color: device.isSelected
                          ? AppTheme.splashButtonBackgroundColor
                          : AppTheme.createProfileHintColor,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(screenWidth * 0.01),
                  ),
                  child: device.isSelected
                      ? Icon(
                          Icons.check,
                          color: AppTheme.textWhite,
                          size: screenWidth * 0.04,
                        )
                      : null,
                ),
                SizedBox(width: screenWidth * 0.04),
                // Device Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              device.name,
                              style: AppTextStyles.body(
                                color: AppTheme.createProfileTitleColor,
                              ).copyWith(fontWeight: FontWeight.w500),
                            ),
                          ),
                          if (hasMediaPlayer)
                            Icon(
                              Icons.tv,
                              color: AppTheme.createProfileIconColor,
                              size: screenWidth * 0.05,
                            ),
                        ],
                      ),
                      SizedBox(height: screenHeight * 0.005),
                      Text(
                        device.location,
                        style: AppTextStyles.bodySmall(
                          color: AppTheme.createProfileHintColor,
                        ),
                      ),
                    ],
                  ),
                ),
                // Arrow Icon
                // Icon(
                //   Icons.arrow_right,
                //   color: AppTheme.selectScreenTextColor,
                //   size: screenWidth * 0.05,
                // ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Container(
            height: 1,
            margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
          ),
      ],
    );
  }

  Widget _buildBottomNavigation(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    final buttonHeight = ResponsiveUtils.getResponsiveButtonHeight(context);
    return Consumer<SelectDevicesViewModel>(
      builder: (context, viewModel, child) {
        return Container(
          padding: EdgeInsets.all(screenWidth * 0.05),
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            border: Border(
              top: BorderSide(
                color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
          ),
          child: widget.isAutomationFlow
              ? Row(
                  children: [
                    // Back Button
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          height: buttonHeight,
                          decoration: BoxDecoration(
                            color: AppTheme.splashButtonBackgroundColor,
                            borderRadius: BorderRadius.circular(screenWidth * 0.03),
                            boxShadow: const [
                              BoxShadow(
                                color: AppTheme.shadowColor,
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.arrow_back,
                                color: AppTheme.textWhite,
                                size: screenWidth * 0.05,
                              ),
                              SizedBox(width: screenWidth * 0.02),
                              Text(
                                'Back',
                                style: AppTextStyles.body(
                                  color: AppTheme.textWhite,
                                ).copyWith(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.03),
                    // Next Button
                    Expanded(
          child: GestureDetector(
            onTap: () {
              if (viewModel.selectedDevices.isNotEmpty) {
                // Get AutomateViewModel from widget or context
                AutomateViewModel? automateVm = widget.automateViewModel;
                if (automateVm == null) {
                  try {
                                automateVm = Provider.of<AutomateViewModel>(
                                  context,
                                  listen: false,
                                );
                              } catch (e) {
                                // Not available
                              }
                            }
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => SelectStatesScreen(
                                  selectedDevices: viewModel.selectedDevices,
                                  isAutomationFlow: widget.isAutomationFlow,
                                  isEditMode: widget.isEditMode,
                                  editSceneId: widget.editSceneId,
                                  editAutomationId: widget.editAutomationId,
                                  initialSceneName: widget.initialSceneName,
                                  initialAutomationName: widget.initialAutomationName,
                                  automateViewModel: automateVm,
                                ),
                              ),
                            );
                          }
                        },
                        child: Container(
                          height: buttonHeight,
                          decoration: BoxDecoration(
                            color: AppTheme.splashButtonBackgroundColor,
                            borderRadius: BorderRadius.circular(screenWidth * 0.03),
                            boxShadow: const [
                              BoxShadow(
                                color: AppTheme.shadowColor,
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Next',
                                style: AppTextStyles.body(
                                  color: AppTheme.textWhite,
                                ).copyWith(fontWeight: FontWeight.bold),
                              ),
                              SizedBox(width: screenWidth * 0.02),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: AppTheme.textWhite,
                                size: screenWidth * 0.05,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : GestureDetector(
                  onTap: () {
                    if (viewModel.selectedDevices.isNotEmpty) {
                      // Get AutomateViewModel from widget or context
                      AutomateViewModel? automateVm = widget.automateViewModel;
                      if (automateVm == null) {
                        try {
                          automateVm = Provider.of<AutomateViewModel>(
                            context,
                            listen: false,
                          );
                  } catch (e) {
                    // Not available
                  }
                }
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => SelectStatesScreen(
                      selectedDevices: viewModel.selectedDevices,
                      isAutomationFlow: widget.isAutomationFlow,
                      isEditMode: widget.isEditMode,
                      editSceneId: widget.editSceneId,
                      editAutomationId: widget.editAutomationId,
                      initialSceneName: widget.initialSceneName,
                      initialAutomationName: widget.initialAutomationName,
                      automateViewModel: automateVm,
                    ),
                  ),
                );
              }
            },
            child: Container(
              width: double.infinity,
                    height: buttonHeight,
              decoration: BoxDecoration(
                color: AppTheme.splashButtonBackgroundColor,
                borderRadius: BorderRadius.circular(screenWidth * 0.03),
                boxShadow: const [
                  BoxShadow(
                    color: AppTheme.shadowColor,
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Next',
                    style: AppTextStyles.body(
                      color: AppTheme.textWhite,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(width: screenWidth * 0.02),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: AppTheme.textWhite,
                    size: screenWidth * 0.05,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

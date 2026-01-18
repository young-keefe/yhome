import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/login_viewmodel.dart';
import '../viewmodels/wiz_devices_viewmodel.dart';
import '../widgets/wiz_device_onboarding_dialog.dart';
import '../widgets/app_bottom_sheet.dart';

class AvailableWizDevicesScreen extends StatelessWidget {
  const AvailableWizDevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) {
        final viewModel = WizDevicesViewModel();
        // Get access token and start scanning
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          final loginViewModel = Provider.of<LoginViewModel>(
            context,
            listen: false,
          );
          final tokenData = await loginViewModel.getStoredTokenData();
          if (tokenData != null) {
            final accessToken = tokenData['access_token'] as String;
            await viewModel.startScanning(accessToken);
          }
        });
        return viewModel;
      },
      child: const _AvailableWizDevicesScreenContent(),
    );
  }
}

class _AvailableWizDevicesScreenContent extends StatelessWidget {
  const _AvailableWizDevicesScreenContent();

  @override
  Widget build(BuildContext context) {
    final isDarkMode = AppTheme.isDarkMode;

    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s20,
            ),
            vertical: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s24,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Close button
              Consumer<WizDevicesViewModel>(
                builder: (context, viewModel, child) {
                  return GestureDetector(
                    onTap: () {
                      // Stop scanning before closing
                      viewModel.stopScanning();
                      Navigator.of(context).pop();
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Icon(
                        Icons.close,
                        color: AppTheme.textColor,
                        size: ResponsiveUtils.getResponsiveIconSize(
                          context,
                          AppSpacing.s24,
                        ),
                      ),
                    ),
                  );
                },
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s32,
                ),
              ),

              // Title
              Center(
                child: Text(
                  'Available WiZ Devices',
                  style: AppTextStyles.h2(color: AppTheme.textColor),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.visible,
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
              ),

              // Instructional text
              Center(
                child: Text(
                  'Discovered WiZ devices will appear here.\nYou can also add a device manually.',
                  style: AppTextStyles.body(
                    color: AppTheme.textColor.withOpacity(0.7),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s32,
                ),
              ),

              // Add device manually button
              Consumer<WizDevicesViewModel>(
                builder: (context, viewModel, child) {
                  return SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () async {
                        final loginViewModel = Provider.of<LoginViewModel>(
                          context,
                          listen: false,
                        );
                        final tokenData = await loginViewModel.getStoredTokenData();
                        if (tokenData != null) {
                          final accessToken = tokenData['access_token'] as String;
                          await viewModel.initializeManualFlow(accessToken);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.popupButtonColor,
                        padding: EdgeInsets.symmetric(
                          vertical: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s16,
                          ),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s12,
                            ),
                          ),
                        ),
                      ),
                      child: Text(
                        'Add Device Manually',
                        style: AppTextStyles.body(
                          color: Colors.white,
                        ).copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  );
                },
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s24,
                ),
              ),

              // Device list container
              Expanded(
                child: Consumer<WizDevicesViewModel>(
                  builder: (context, viewModel, child) {
                    if (viewModel.isScanning && viewModel.devices.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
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
                              'Scanning for devices...',
                              style: AppTextStyles.body(
                                color: AppTheme.textColor.withOpacity(0.7),
                              ),
                            ),
                          ],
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
                              color: Colors.red,
                              size: ResponsiveUtils.getResponsiveIconSize(
                                context,
                                AppSpacing.s48,
                              ),
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s16,
                              ),
                            ),
                            Text(
                              viewModel.error!,
                              style: AppTextStyles.body(
                                color: Colors.red,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }

                    if (viewModel.devices.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.lightbulb_outline,
                              color: AppTheme.textColor.withOpacity(0.5),
                              size: ResponsiveUtils.getResponsiveIconSize(
                                context,
                                AppSpacing.s64,
                              ),
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s16,
                              ),
                            ),
                            Text(
                              'No WiZ devices found',
                              style: AppTextStyles.body(
                                color: AppTheme.textColor.withOpacity(0.7),
                              ),
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s8,
                              ),
                            ),
                            Text(
                              'Click "Add Device Manually" to add a device by IP address',
                              style: AppTextStyles.bodySmall(
                                color: AppTheme.textColor.withOpacity(0.5),
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.separated(
                      itemCount: viewModel.devices.length,
                      separatorBuilder: (context, index) => SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s12,
                        ),
                      ),
                      itemBuilder: (context, index) {
                        final device = viewModel.devices[index];
                        return _buildDeviceCard(context, device, isDarkMode);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceCard(
    BuildContext context,
    WizDevice device,
    bool isDarkMode,
  ) {
    final deviceName = device.deviceName ?? 'WiZ Device';
    final deviceHost = device.deviceHost ?? 'Unknown IP';

    return GestureDetector(
      onTap: () => _showDeviceOnboardingDialog(context, device),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        decoration: BoxDecoration(
          color: isDarkMode
              ? AppTheme.darkFormCardBackground
              : AppTheme.lightFormCardBackground,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
          ),
          border: Border.all(
            color: AppTheme.selectDeviceTypeBorderColor,
            width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s1),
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
                    deviceName,
                    style: AppTextStyles.body(
                      color: AppTheme.textColor,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s4,
                    ),
                  ),
                  Text(
                    deviceHost,
                    style: AppTextStyles.bodySmall(
                      color: AppTheme.textColor.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
            ),
            // Arrow right icon
            Icon(
              Icons.arrow_right,
              color: isDarkMode
                  ? AppTheme.textColor.withOpacity(0.4)
                  : AppTheme.textColor.withOpacity(0.5),
              size: ResponsiveUtils.getResponsiveIconSize(
                context,
                AppSpacing.s24,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showDeviceOnboardingDialog(
    BuildContext context,
    WizDevice device,
  ) async {
    // Get access token for API calls
    final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
    final tokenData = await loginViewModel.getStoredTokenData();

    if (tokenData == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('No authentication token available'),
          backgroundColor: AppTheme.createProfileErrorTextColor,
        ),
      );
      return;
    }

    final accessToken = tokenData['access_token'] as String;

    final result = await showAppBottomSheet<dynamic>(
      context,
      builder: (sheetContext) {
        return WizDeviceOnboardingDialog(
          device: device,
          accessToken: accessToken,
          asBottomSheet: true,
        );
      },
    );

    if (result == true || result == 'success') {
      // Device onboarded successfully - refresh devices
      final viewModel = Provider.of<WizDevicesViewModel>(
        context,
        listen: false,
      );
      await viewModel.startScanning(accessToken);
    }
  }
}


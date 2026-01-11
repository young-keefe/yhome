import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import 'available_homekit_devices_screen.dart';
import 'available_wiz_devices_screen.dart';
import 'available_zigbee_devices_screen.dart';
import 'discovered_devices_list_screen.dart';

class SelectDeviceTypeScreen extends StatelessWidget {
  const SelectDeviceTypeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDarkMode = AppTheme.isDarkMode;

    return Scaffold(
      backgroundColor: AppTheme.selectDeviceTypeBackground,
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
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Icon(
                    Icons.close,
                    color: AppTheme.selectDeviceTypeTextColor,
                    size: ResponsiveUtils.getResponsiveIconSize(
                      context,
                      AppSpacing.s24,
                    ),
                  ),
                ),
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
                  'Select Device Type',
                  style: AppTextStyles.h2(
                    color: AppTheme.selectDeviceTypeTextColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s12,
                ),
              ),

              // Subtitle
              Center(
                child: Text(
                  'Select the type of device you are connecting.',
                  style: AppTextStyles.body(
                    color: AppTheme.selectDeviceTypeTextColor.withValues(
                      alpha: 0.7,
                    ),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s48,
                ),
              ),

              // Device Type Cards
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _buildDeviceTypeCard(
                        context,
                        'Zigbee',
                        'Add a Zigbee device',
                        isDarkMode,
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),
                      _buildDeviceTypeCard(
                        context,
                        'Z-Wave',
                        'Add a Z-Wave device',
                        isDarkMode,
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),
                      _buildDeviceTypeCard(
                        context,
                        'HomeKit',
                        'Add a HomeKit device',
                        isDarkMode,
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),
                      _buildDeviceTypeCard(
                        context,
                        'Matter',
                        'Add a Matter device',
                        isDarkMode,
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),
                      _buildDeviceTypeCard(
                        context,
                        'WiZ',
                        'Add a WiZ device',
                        isDarkMode,
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s16,
                        ),
                      ),
                      _buildDeviceTypeCard(
                        context,
                        'Discovered Devices',
                        'View and add discovered devices',
                        isDarkMode,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceTypeCard(
    BuildContext context,
    String deviceName,
    String subhead,
    bool isDarkMode,
  ) {
    final cardHeight = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s70,
    );

    return GestureDetector(
      onTap: () {
        // Handle device type selection
        if (deviceName == 'Zigbee') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const AvailableZigbeeDevicesScreen(),
            ),
          );
        } else if (deviceName == 'WiZ') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const AvailableWizDevicesScreen(),
            ),
          );
        } else if (deviceName == 'HomeKit') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const AvailableHomeKitDevicesScreen(),
            ),
          );
        } else if (deviceName == 'Discovered Devices') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const DiscoveredDevicesListScreen(),
            ),
          );
        } else {
          // For other device types, just pop with the selected type
          Navigator.of(context).pop(deviceName);
        }
      },
      child: Container(
        width: double.infinity,
        height: cardHeight,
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
          boxShadow: [
            BoxShadow(
              color: isDarkMode
                  ? Colors.black.withValues(alpha: 0.3)
                  : Colors.black.withValues(alpha: 0.05),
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
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left side - Text content (80% of width)
              Expanded(
                flex: 4,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s20,
                    ),
                    vertical: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s8,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        deviceName,
                        style: AppTextStyles.body(
                          color: AppTheme.selectDeviceTypeTextColor,
                        ).copyWith(fontWeight: FontWeight.bold),
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s4,
                        ),
                      ),
                      Text(
                        subhead,
                        style: AppTextStyles.bodySmall(
                          color: AppTheme.selectDeviceTypeTextColor.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Right side - Icon with white background (20% of width)
              Expanded(
                flex: 1,
                child: Container(
                  color: Colors.white,
                  alignment: Alignment.center,
                  child: _buildDeviceIcon(context, deviceName),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeviceIcon(BuildContext context, String deviceName) {
    final iconSize = ResponsiveUtils.getResponsiveIconSize(
      context,
      AppSpacing.s60,
    );

    String svgPath;
    Color svgColor;

    switch (deviceName) {
      case 'Zigbee':
        svgPath = 'assets/images/zigbee.svg';
        const zigbeeRed = Color(0xFFCC0000);
        svgColor = zigbeeRed;
        break;
      case 'Z-Wave':
        svgPath = 'assets/images/zwave.svg';
        const zwaveBlue = Color(0xFF1B365D);
        svgColor = zwaveBlue;
        break;
      case 'HomeKit':
        svgPath = 'assets/images/homekit.svg';
        const homeKitOrange = Color(0xFFFF9500);
        svgColor = homeKitOrange;
        break;
      case 'Matter':
        svgPath = 'assets/images/matter.svg';
        svgColor = Colors.black;
        break;
      case 'WiZ':
        svgPath = 'assets/images/wiz.svg';
        svgColor = Colors.black;
        break;
      case 'Discovered Devices':
        // Use a device discovery icon - fallback to a simple icon
        return Icon(Icons.search, size: iconSize, color: AppTheme.textColor);
      default:
        return SizedBox(width: iconSize, height: iconSize);
    }

    return SizedBox(
      width: iconSize,
      height: iconSize,
      child: Padding(
        padding: EdgeInsets.all(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
        ),
        child: SvgPicture.asset(
          svgPath,
          colorFilter: ColorFilter.mode(svgColor, BlendMode.srcIn),
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/app_theme.dart';
import '../screens/automate_screen.dart';
import '../screens/devices_screen.dart';
import '../screens/new_dashboard_screen.dart';
import '../screens/profile_screen.dart';

class BottomNavigationWidget extends StatelessWidget {
  final int currentIndex;
  final Function(int)? onTap;

  const BottomNavigationWidget({
    super.key,
    required this.currentIndex,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppTheme.themeNotifier,
      builder: (context, isDarkMode, child) {
        return Container(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.s8),
          decoration: BoxDecoration(
            color: isDarkMode 
                ? const Color(0xFF2C2C2C) 
                : const Color(0xFFEAEFE9),
            border: Border(
              top: BorderSide(
                color: isDarkMode 
                    ? const Color(0xFF404040) 
                    : const Color(0xFFE0E0E0), 
                width: 1,
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildBottomNavItem(context, 0, 'assets/images/home_dark.svg', 'assets/images/home_light.svg', 'Home', isDarkMode),
              _buildBottomNavItem(context, 1, 'assets/images/devices_dark.svg', 'assets/images/devices_light.svg', 'Devices', isDarkMode),
              _buildBottomNavItem(context, 2, 'assets/images/automate_dark.svg', 'assets/images/automate_light.svg', 'Automate', isDarkMode),
              _buildBottomNavItem(context, 3, 'assets/images/profile_dark.svg', 'assets/images/profile_light.svg', 'Profile', isDarkMode),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBottomNavItem(BuildContext context, int index, String darkIconPath, String lightIconPath, String label, bool isDarkMode) {
    final isSelected = currentIndex == index;
    
    return GestureDetector(
      onTap: () {
        // Don't navigate if the same tab is already selected
        if (isSelected) {
          return;
        }
        
        if (onTap != null) {
          onTap!(index);
        } else {
          _navigateToScreen(context, index);
        }
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.s12, vertical: AppSpacing.s8),
        decoration: BoxDecoration(
          color: isSelected 
              ? (isDarkMode ? const Color(0xFF256A49) : const Color(0xFFACF2C8))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(AppSpacing.s12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              isDarkMode ? darkIconPath : lightIconPath,
              width: AppSpacing.s20,
              height: AppSpacing.s20,
              colorFilter: ColorFilter.mode(
                isSelected 
                    ? (isDarkMode ? const Color(0xFFACF2C8) : const Color(0xFF256A49))
                    : (isDarkMode ? const Color(0xFF6F7971) : const Color(0xFF3F4943)),
                BlendMode.srcIn,
              ),
            ),
            SizedBox(height: AppSpacing.s4),
            Text(
              label,
              style: AppTextStyles.bodySmall(
                color: isSelected 
                    ? (isDarkMode ? const Color(0xFFACF2C8) : const Color(0xFF256A49))
                    : (isDarkMode ? const Color(0xFF6F7971) : const Color(0xFF3F4943)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToScreen(BuildContext context, int index) {
    Widget? screen;
    
    switch (index) {
      case 0:
        screen = const NewDashboardScreen();
        break;
      case 1:
        screen = const DevicesScreen();
        break;
      case 2:
        screen = const AutomateScreen();
        break;
      case 3:
        screen = const ProfileScreen();
        break;
    }
    
    if (screen != null) {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => screen!,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    }
  }
}
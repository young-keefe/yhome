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
    final barRadius = BorderRadius.circular(AppSpacing.s32);

    return SafeArea(
      top: false,
      child: Container(
        margin: EdgeInsets.fromLTRB(
          AppSpacing.s20,
          0,
          AppSpacing.s20,
          AppSpacing.s16,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s12,
        ),
        decoration: BoxDecoration(
          color: AppTheme.backgroundWhite,
          borderRadius: barRadius,
          border: Border.all(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.25),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildBottomNavItem(
              context,
              0,
              'assets/images/home_light.svg',
              'Home',
            ),
            _buildBottomNavItem(
              context,
              1,
              'assets/images/devices_light.svg',
              'Devices',
            ),
            _buildBottomNavItem(
              context,
              2,
              'assets/images/automate_light.svg',
              'Automate',
            ),
            _buildBottomNavItem(
              context,
              3,
              'assets/images/profile_light.svg',
              'Profile',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavItem(
    BuildContext context,
    int index,
    String iconPath,
    String label,
  ) {
    final isSelected = currentIndex == index;

    final itemRadius = BorderRadius.circular(AppSpacing.s12);
    final iconColor = isSelected
        ? AppTheme.splashButtonBackgroundColor
        : AppTheme.createProfileHintColor;
    final labelColor = isSelected
        ? AppTheme.splashButtonBackgroundColor
        : AppTheme.createProfileHintColor;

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
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.s12,
          vertical: AppSpacing.s8,
        ),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.createProfileInputBgColor : Colors.transparent,
          borderRadius: itemRadius,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              iconPath,
              width: AppSpacing.s20,
              height: AppSpacing.s20,
              colorFilter: ColorFilter.mode(
                iconColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(height: AppSpacing.s4),
            Text(
              label,
              style: AppTextStyles.bodySmall(
                color: labelColor,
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
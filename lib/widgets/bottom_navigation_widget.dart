import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../screens/automate_screen.dart';
import '../screens/devices_screen.dart';
import '../screens/new_dashboard_screen.dart';
import '../screens/profile_screen.dart';
import '../theme/app_theme.dart';

class BottomNavigationWidget extends StatelessWidget {
  final int currentIndex;
  final Function(int)? onTap;

  static const _tabs = <_BottomTab>[
    _BottomTab(
      index: 0,
      iconAsset: 'assets/images/new_home_off.svg',
      label: 'Home',
    ),
    _BottomTab(
      index: 1,
      iconAsset: 'assets/images/new_devices_off.svg',
      label: 'Devices',
    ),
    _BottomTab(
      index: 2,
      iconAsset: 'assets/images/new_automation_off.svg',
      label: 'Automate',
    ),
    _BottomTab(
      index: 3,
      iconAsset: 'assets/images/new_profile_off.svg',
      label: 'Profile',
    ),
  ];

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
          AppSpacing.s12,
          AppSpacing.s4,
          AppSpacing.s12,
          AppSpacing.s12,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.s4,
          vertical: AppSpacing.s4,
        ),
        decoration: BoxDecoration(
          color: AppTheme.backgroundWhite,
          borderRadius: barRadius,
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
          children: _tabs
              .map(
                (tab) => _buildBottomNavItem(
                  context,
                  index: tab.index,
                  iconAsset: tab.iconAsset,
                  label: tab.label,
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Widget _buildBottomNavItem(
    BuildContext context, {
    required int index,
    required String iconAsset,
    required String label,
  }) {
    final isSelected = currentIndex == index;

    final iconColor = isSelected
        ? AppTheme.splashButtonBackgroundColor
        : AppTheme.createProfileHintColor;
    final labelColor = isSelected
        ? AppTheme.splashButtonBackgroundColor
        : AppTheme.createProfileHintColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.s32),
        onTap: () {
          // Don't navigate if the same tab is already selected
          if (isSelected) return;

          if (onTap != null) {
            onTap!(index);
          } else {
            _navigateToScreen(context, index);
          }
        },
        child: SizedBox(
          width: AppSpacing.s64,
          height: AppSpacing.s64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset(
                iconAsset,
                width: AppSpacing.s24,
                height: AppSpacing.s24,
                colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
              ),
              SizedBox(height: AppSpacing.s4),
              Text(
                label,
                style: AppTextStyles.bodySmall(
                  color: labelColor,
                ).copyWith(fontSize: 10, fontWeight: FontWeight.w600),
              ),
            ],
          ),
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

class _BottomTab {
  final int index;
  final String iconAsset;
  final String label;

  const _BottomTab({
    required this.index,
    required this.iconAsset,
    required this.label,
  });
}

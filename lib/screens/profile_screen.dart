import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/about_viewmodel.dart';
import '../viewmodels/login_viewmodel.dart';
import '../viewmodels/people_viewmodel.dart';
import '../viewmodels/profile_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';
import 'about_screen.dart';
import 'coming_soon_screen.dart';
import 'general_settings_screen.dart';
import 'people_screen.dart';
import 'server_discovery_screen.dart';
import 'user_details_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ProfileViewModel(),
      child: const _ProfileScreenContent(),
    );
  }
}

class _ProfileScreenContent extends StatefulWidget {
  const _ProfileScreenContent();

  @override
  State<_ProfileScreenContent> createState() => _ProfileScreenContentState();
}

class _ProfileScreenContentState extends State<_ProfileScreenContent> {
  late ProfileViewModel viewModel;
  @override
  void initState() {
    super.initState();
    AppTheme.updateStatusBarStyle();
    // Load current user info when screen initializes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      viewModel = Provider.of<ProfileViewModel>(context, listen: false);
      viewModel.loadCurrentUserInfo();
    });
  }

  Future<bool?> _showConfirmationBottomSheet(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmText,
    Color? confirmColor,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final height = MediaQuery.of(sheetContext).size.height * 0.4;
        final radius = BorderRadius.vertical(
          top: Radius.circular(
            ResponsiveUtils.getResponsiveSpacing(sheetContext, AppSpacing.s16),
          ),
        );

        return SafeArea(
          top: false,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: AppTheme.backgroundWhite,
              borderRadius: radius,
              border: Border.all(
                color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(sheetContext, AppSpacing.s20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: ResponsiveUtils.getResponsiveSpacing(
                      sheetContext,
                      AppSpacing.s48,
                    ),
                    height: ResponsiveUtils.getResponsiveSpacing(
                      sheetContext,
                      AppSpacing.s4,
                    ),
                    decoration: BoxDecoration(
                      color:
                          AppTheme.createProfileHintColor.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(
                        ResponsiveUtils.getResponsiveSpacing(
                          sheetContext,
                          AppSpacing.s12,
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    sheetContext,
                    AppSpacing.s16,
                  ),
                ),
                Text(
                  title,
                  style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    sheetContext,
                    AppSpacing.s12,
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: Text(
                      message,
                      style: AppTextStyles.body(
                        color: AppTheme.createProfileTitleColor,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    sheetContext,
                    AppSpacing.s16,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetContext, false),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: AppTheme.createProfileHintColor
                                .withValues(alpha: 0.3),
                            width: 1,
                          ),
                          padding: EdgeInsets.symmetric(
                            vertical: ResponsiveUtils.getResponsiveSpacing(
                              sheetContext,
                              AppSpacing.s12,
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
                        ),
                        child: Text(
                          AppConstants.cancel,
                          style: AppTextStyles.body(
                            color: AppTheme.createProfileTitleColor,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: ResponsiveUtils.getResponsiveSpacing(
                        sheetContext,
                        AppSpacing.s12,
                      ),
                    ),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(sheetContext, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.splashButtonBackgroundColor,
                          padding: EdgeInsets.symmetric(
                            vertical: ResponsiveUtils.getResponsiveSpacing(
                              sheetContext,
                              AppSpacing.s12,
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
                          confirmText,
                          style: AppTextStyles.body(
                            color: confirmColor ?? AppTheme.textWhite,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Main Content Area
            Expanded(
              child: RefreshIndicator(
                color: AppTheme.splashButtonBackgroundColor,
                onRefresh: () async {
                  // Refresh people, about data, and current user info
                  final profileViewModel = Provider.of<ProfileViewModel>(
                    context,
                    listen: false,
                  );
                  final peopleViewModel = PeopleViewModel();
                  final aboutViewModel = AboutViewModel();
                  await Future.wait([
                    profileViewModel.loadCurrentUserInfo(),
                    peopleViewModel.loadUsers(),
                    aboutViewModel.loadAboutInfo(),
                  ]);
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: ResponsiveUtils.getResponsiveHorizontalPadding(
                    context,
                  ).copyWith(
                    top: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s20,
                    ),
                    bottom: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s20,
                    ),
                  ),
                  child: Column(
                    children: [
                      // User Profile Card
                      _buildUserProfileCard(context),

                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s20,
                        ),
                      ),

                      // Settings Sections
                      _buildSettingsSections(context),

                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s20,
                        ),
                      ),

                      // System Controls
                      _buildSystemControls(context),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom Navigation
            const BottomNavigationWidget(currentIndex: 3),
          ],
        ),
      ),
    );
  }

  Widget _buildUserProfileCard(BuildContext context) {
    return Consumer<ProfileViewModel>(
      builder: (context, viewModel, child) {
        final userName = viewModel.currentUserName.isNotEmpty
            ? viewModel.currentUserName
            : AppConstants.username;
        final userRole = viewModel.currentUserRole.isNotEmpty
            ? viewModel.currentUserRole
            : AppConstants.role;

        return InkWell(
          onTap: () {
            // Navigate to User Details screen when user profile card is tapped
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const UserDetailsScreen(),
              ),
            );
          },
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
          ),
          child: Container(
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
            ),
            decoration: BoxDecoration(
              color: AppTheme.serverCardBackgroundColor,
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
              ),
              border: Border.all(
                color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                // User Avatar
                Container(
                  width: ResponsiveUtils.getResponsiveIconSize(context, 60),
                  height: ResponsiveUtils.getResponsiveIconSize(context, 60),
                  decoration: BoxDecoration(
                    color: AppTheme.createProfileInputBgColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.createProfileIconColor,
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: SvgPicture.asset(
                      'assets/images/people_icon.svg',
                      width: ResponsiveUtils.getResponsiveIconSize(context, 30),
                      height: ResponsiveUtils.getResponsiveIconSize(
                        context,
                        30,
                      ),
                      colorFilter: ColorFilter.mode(
                        AppTheme.createProfileIconColor,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                ),

                SizedBox(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),

                // User Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style:
                            AppTextStyles.body(
                              color: AppTheme.createProfileTitleColor,
                            ).copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                18,
                              ),
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s4,
                        ),
                      ),
                      Text(
                        userRole,
                        style:
                            AppTextStyles.bodySmall(
                              color: AppTheme.createProfileHintColor,
                            ).copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                14,
                              ),
                            ),
                      ),
                    ],
                  ),
                ),

                // Arrow Icon - Using Material Icons filled rounded right arrow
                Icon(
                  Icons.arrow_right,
                  size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                  color: AppTheme.createProfileIconColor,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSettingsSections(BuildContext context) {
    final itemGap =
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12);

    return Column(
      children: [
        _buildSettingsItem(
          context,
          AppConstants.people,
          AppConstants.peopleSubtitle,
          'assets/images/people_icon.svg',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const PeopleScreen()),
            );
          },
        ),
        SizedBox(height: itemGap),
        _buildSettingsItem(
          context,
          AppConstants.remoteAccess,
          AppConstants.remoteAccessSubtitle,
          'assets/images/cloud_icon.svg',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ComingSoonScreen(),
              ),
            );
          },
        ),
        SizedBox(height: itemGap),
        _buildSettingsItem(
          context,
          AppConstants.system,
          AppConstants.systemSubtitle,
          'assets/images/settings_icon.svg',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const GeneralSettingsScreen(),
              ),
            );
          },
        ),
        SizedBox(height: itemGap),
        _buildSettingsItem(
          context,
          AppConstants.about,
          AppConstants.aboutSubtitle,
          'assets/images/info_icon.svg',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AboutScreen()),
            );
          },
        ),
      ],
    );
  }

  Widget _buildSettingsItem(
    BuildContext context,
    String title,
    String subtitle,
    String iconPath, {
    VoidCallback? onTap,
  }) {
    final radius =
        BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12));

    return InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.serverCardBackgroundColor,
          borderRadius: radius,
          border: Border.all(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        padding: EdgeInsets.symmetric(
          horizontal:
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
          vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        child: Row(
          children: [
            // Icon
            SvgPicture.asset(
              iconPath,
              width: ResponsiveUtils.getResponsiveIconSize(context, 24),
              height: ResponsiveUtils.getResponsiveIconSize(context, 24),
              colorFilter: ColorFilter.mode(
                AppTheme.createProfileIconColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            // Title and Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.body(
                      color: AppTheme.createProfileTitleColor,
                    )
                        .copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            16,
                          ),
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s4,
                      ),
                    ),
                    Text(
                      subtitle,
                      style:
                          AppTextStyles.bodySmall(
                            color: AppTheme.createProfileHintColor,
                          ).copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              14,
                            ),
                          ),
                    ),
                  ],
                ],
              ),
            ),
            // Arrow Icon
            Icon(
              Icons.arrow_right,
              size: ResponsiveUtils.getResponsiveIconSize(context, 24),
              color: AppTheme.createProfileIconColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Container(
      height: 1,
      color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
      margin: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s20,
        ),
      ),
    );
  }

  Widget _buildSystemControls(BuildContext context) {
    final itemGap =
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12);

    return Column(
      children: [
        _buildChangeInstanceItem(context),
        SizedBox(height: itemGap),
        _buildSystemControlItem(
          context,
          AppConstants.restart,
          'assets/images/refresh_icon.svg',
        ),
        SizedBox(height: itemGap),
        _buildSystemControlItem(
          context,
          AppConstants.shutdown,
          'assets/images/shutdown_icon.svg',
          isShutdown: true,
        ),
      ],
    );
  }

  Widget _buildSystemControlItem(
    BuildContext context,
    String title,
    String iconPath, {
    bool isShutdown = false,
  }) {
    return Consumer<ProfileViewModel>(
      builder: (context, viewModel, child) {
        final isLoading = isShutdown
            ? viewModel.isShuttingDown
            : viewModel.isRestarting;
        const shutdownBg = Color(0xFFF1E7E7);
        const shutdownFg = Color(0xFFFF393C);
        final bgColor =
            isShutdown ? shutdownBg : AppTheme.serverCardBackgroundColor;
        final fgColor =
            isShutdown ? shutdownFg : AppTheme.createProfileIconColor;
        final textColor =
            isShutdown ? shutdownFg : AppTheme.createProfileTitleColor;
        final radius =
            BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12));

        return InkWell(
          onTap: isLoading
              ? null
              : () => _handleSystemAction(context, viewModel, isShutdown),
          borderRadius: radius,
          child: Container(
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: radius,
              border: Border.all(
                color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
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
            child: Row(
              children: [
                // Icon
                if (isLoading)
                  SizedBox(
                    width: ResponsiveUtils.getResponsiveIconSize(context, 24),
                    height: ResponsiveUtils.getResponsiveIconSize(context, 24),
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isShutdown ? shutdownFg : AppTheme.splashButtonBackgroundColor,
                      ),
                    ),
                  )
                else
                  SvgPicture.asset(
                    iconPath,
                    width: ResponsiveUtils.getResponsiveIconSize(context, 24),
                    height: ResponsiveUtils.getResponsiveIconSize(context, 24),
                    colorFilter: ColorFilter.mode(
                      fgColor,
                      BlendMode.srcIn,
                    ),
                  ),
                SizedBox(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                // Title
                Expanded(
                  child: Text(
                    title,
                    style:
                        AppTextStyles.body(
                          color: textColor,
                        ).copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            16,
                          ),
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
                Icon(
                  Icons.arrow_right,
                  size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                  color: fgColor,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChangeInstanceItem(BuildContext context) {
    final radius =
        BorderRadius.circular(ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12));

    return InkWell(
      onTap: () => _handleChangeInstance(context),
      borderRadius: radius,
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.serverCardBackgroundColor,
          borderRadius: radius,
          border: Border.all(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        padding: EdgeInsets.symmetric(
          horizontal:
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
          vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        child: Row(
          children: [
            // Icon
            SvgPicture.asset(
              'assets/images/server_icon.svg',
              width: ResponsiveUtils.getResponsiveIconSize(context, 24),
              height: ResponsiveUtils.getResponsiveIconSize(context, 24),
              colorFilter: ColorFilter.mode(
                AppTheme.createProfileIconColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            // Title
            Expanded(
              child: Text(
                AppConstants.changeInstance,
                style: AppTextStyles.body(
                  color: AppTheme.createProfileTitleColor,
                )
                    .copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
            Icon(
              Icons.arrow_right,
              size: ResponsiveUtils.getResponsiveIconSize(context, 24),
              color: AppTheme.createProfileIconColor,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleChangeInstance(BuildContext context) async {
    final confirmed = await _showConfirmationBottomSheet(
      context,
      title: AppConstants.changeInstance,
      message:
          'Are you sure you want to change instance? This will clear your current session and redirect you to server discovery.',
      confirmText: AppConstants.changeInstance,
      confirmColor: AppTheme.textWhite,
    );

    if (confirmed != true) {
      return;
    }

    // Clear token and user details
    final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
    await loginViewModel.clearStoredTokenData();

    // Navigate to server discovery screen
    if (context.mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => ServerDiscoveryScreen(prefs: viewModel.prefs),
        ),
      );
    }
  }

  Future<void> _handleSystemAction(
    BuildContext context,
    ProfileViewModel viewModel,
    bool isShutdown,
  ) async {
    final confirmed = await _showConfirmationBottomSheet(
      context,
      title: isShutdown ? AppConstants.shutdown : AppConstants.restart,
      message: isShutdown
          ? 'Are you sure you want to shutdown Home Assistant?'
          : 'Are you sure you want to restart Home Assistant?',
      confirmText: isShutdown ? AppConstants.shutdown : AppConstants.restart,
      confirmColor: AppTheme.textWhite,
    );

    if (confirmed != true) {
      return;
    }

    // Execute the action
    bool success;
    if (isShutdown) {
      success = await viewModel.shutdownHomeAssistant();
    } else {
      success = await viewModel.restartHomeAssistant();
    }

    // Show result
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? (isShutdown
                      ? 'Home Assistant shutdown initiated'
                      : 'Home Assistant restart initiated')
                : (viewModel.errorMessage ??
                      'Failed to ${isShutdown ? 'shutdown' : 'restart'} Home Assistant'),
          ),
          backgroundColor: success
              ? Colors.green
              : AppTheme.createProfileErrorTextColor,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }
}

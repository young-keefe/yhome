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
    // Load current user info when screen initializes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      viewModel = Provider.of<ProfileViewModel>(context, listen: false);
      viewModel.loadCurrentUserInfo();
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppTheme.themeNotifier,
      builder: (context, isDarkMode, child) {
        return Scaffold(
          backgroundColor: AppTheme.profileBackground,
          body: SafeArea(
            child: Column(
              children: [
                // Main Content Area
                Expanded(
                  child: RefreshIndicator(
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
                      padding:
                          ResponsiveUtils.getResponsiveHorizontalPadding(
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
      },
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
            margin: ResponsiveUtils.getResponsiveHorizontalPadding(context),
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
            ),
            decoration: BoxDecoration(
              color: AppTheme.profileCardBackground,
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
              ),
              border: Border.all(color: AppTheme.profileBorderColor, width: 1),
            ),
            child: Row(
              children: [
                // User Avatar
                Container(
                  width: ResponsiveUtils.getResponsiveIconSize(context, 60),
                  height: ResponsiveUtils.getResponsiveIconSize(context, 60),
                  decoration: BoxDecoration(
                    color: const Color(0xFFACF2C8),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF025134),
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
                      colorFilter: const ColorFilter.mode(
                        Color(0xFF025134),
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
                              color: AppTheme.profileTextColor,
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
                              color: AppTheme.profileTextColor.withOpacity(0.8),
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
                  color: AppTheme.profileIconColor,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSettingsSections(BuildContext context) {
    return Container(
      margin: ResponsiveUtils.getResponsiveHorizontalPadding(context),
      decoration: BoxDecoration(
        color: AppTheme.profileCardBackground,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        border: Border.all(color: AppTheme.profileBorderColor, width: 1),
      ),
      child: Column(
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
          _buildDivider(context),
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
          _buildDivider(context),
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
          _buildDivider(context),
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
      ),
    );
  }

  Widget _buildSettingsItem(
    BuildContext context,
    String title,
    String subtitle,
    String iconPath, {
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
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
            SvgPicture.asset(
              iconPath,
              width: ResponsiveUtils.getResponsiveIconSize(context, 24),
              height: ResponsiveUtils.getResponsiveIconSize(context, 24),
              colorFilter: ColorFilter.mode(
                AppTheme.profileIconColor,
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
                    style: AppTextStyles.body(color: AppTheme.profileTextColor)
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
                            color: AppTheme.profileTextColor.withOpacity(0.8),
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
              color: AppTheme.profileIconColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Container(
      height: 1,
      color: AppTheme.profileBorderColor,
      margin: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s20,
        ),
      ),
    );
  }

  Widget _buildSystemControls(BuildContext context) {
    return Container(
      margin: ResponsiveUtils.getResponsiveHorizontalPadding(context),
      decoration: BoxDecoration(
        color: AppTheme.profileCardBackground,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        border: Border.all(color: AppTheme.profileBorderColor, width: 1),
      ),
      child: Column(
        children: [
          _buildChangeInstanceItem(context),
          _buildDivider(context),
          _buildSystemControlItem(
            context,
            AppConstants.restart,
            'assets/images/refresh_icon.svg',
          ),
          _buildDivider(context),
          _buildSystemControlItem(
            context,
            AppConstants.shutdown,
            'assets/images/shutdown_icon.svg',
            isShutdown: true,
          ),
        ],
      ),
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

        return InkWell(
          onTap: isLoading
              ? null
              : () => _handleSystemAction(context, viewModel, isShutdown),
          child: Padding(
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
                        isShutdown
                            ? AppTheme.profileShutdownTextColor
                            : AppTheme.profileTextColor,
                      ),
                    ),
                  )
                else
                  SvgPicture.asset(
                    iconPath,
                    width: ResponsiveUtils.getResponsiveIconSize(context, 24),
                    height: ResponsiveUtils.getResponsiveIconSize(context, 24),
                    colorFilter: ColorFilter.mode(
                      AppTheme.profileIconColor,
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
                          color: isShutdown
                              ? AppTheme.profileShutdownTextColor
                              : AppTheme.profileTextColor,
                        ).copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            16,
                          ),
                          fontWeight: FontWeight.w500,
                        ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChangeInstanceItem(BuildContext context) {
    return InkWell(
      onTap: () => _handleChangeInstance(context),
      child: Padding(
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
            SvgPicture.asset(
              'assets/images/server_icon.svg',
              width: ResponsiveUtils.getResponsiveIconSize(context, 24),
              height: ResponsiveUtils.getResponsiveIconSize(context, 24),
              colorFilter: ColorFilter.mode(
                AppTheme.profileIconColor,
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
                style: AppTextStyles.body(color: AppTheme.profileTextColor)
                    .copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleChangeInstance(BuildContext context) async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.personDetailsBackground,
        title: Text(
          AppConstants.changeInstance,
          style: AppTextStyles.h4(color: AppTheme.personDetailsTextColor),
        ),
        content: Text(
          'Are you sure you want to change instance? This will clear your current session and redirect you to server discovery.',
          style: AppTextStyles.body(color: AppTheme.personDetailsTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              AppConstants.cancel,
              style: AppTextStyles.body(color: AppTheme.personDetailsTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              AppConstants.changeInstance,
              style: AppTextStyles.body(
                color: AppTheme.createUserCloseText,
              ).copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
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
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.personDetailsBackground,
        title: Text(
          isShutdown ? AppConstants.shutdown : AppConstants.restart,
          style: AppTextStyles.h4(color: AppTheme.personDetailsTextColor),
        ),
        content: Text(
          isShutdown
              ? 'Are you sure you want to shutdown Home Assistant?'
              : 'Are you sure you want to restart Home Assistant?',
          style: AppTextStyles.body(color: AppTheme.personDetailsTextColor),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              AppConstants.cancel,
              style: AppTextStyles.body(color: AppTheme.personDetailsTextColor),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              isShutdown ? AppConstants.shutdown : AppConstants.restart,
              style: AppTextStyles.body(
                color: isShutdown
                    ? AppTheme.personDetailsDeleteText
                    : AppTheme.createUserCloseText,
              ).copyWith(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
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
              : AppTheme.personDetailsDeleteText,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }
}

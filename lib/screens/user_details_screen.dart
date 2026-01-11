import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/profile_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';

class UserDetailsScreen extends StatelessWidget {
  const UserDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ProfileViewModel()..loadCurrentUserInfo(),
      child: const _UserDetailsScreenContent(),
    );
  }
}

class _UserDetailsScreenContent extends StatefulWidget {
  const _UserDetailsScreenContent();

  @override
  State<_UserDetailsScreenContent> createState() =>
      _UserDetailsScreenContentState();
}

class _UserDetailsScreenContentState extends State<_UserDetailsScreenContent> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppTheme.themeNotifier,
      builder: (context, isDarkMode, child) {
        return Scaffold(
          backgroundColor: AppTheme.peopleBackground,
          body: SafeArea(
            child: Column(
              children: [
                // Header with Back Button
                _buildHeader(context),

                // Content
                Expanded(
                  child: Consumer<ProfileViewModel>(
                    builder: (context, viewModel, child) {
                      if (viewModel.isLoadingUserInfo) {
                        return Center(
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppTheme.peopleTextColor,
                            ),
                          ),
                        );
                      }

                      return SingleChildScrollView(
                        padding: EdgeInsets.all(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s20,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // User Avatar and Name
                            _buildUserHeader(context, viewModel),

                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s24,
                              ),
                            ),

                            // User Details Card
                            _buildUserDetailsCard(context, viewModel),

                            // Owner Message if applicable
                            if (viewModel.isOwner) ...[
                              SizedBox(
                                height: ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s16,
                                ),
                              ),
                              _buildOwnerMessage(context),
                            ],
                          ],
                        ),
                      );
                    },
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
            onTap: () => Navigator.pop(context),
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
            'User Details',
            style: AppTextStyles.h4(color: AppTheme.peopleTextColor).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 24),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserHeader(BuildContext context, ProfileViewModel viewModel) {
    final userName = viewModel.currentUserName.isNotEmpty
        ? viewModel.currentUserName
        : 'User';
    final firstLetter = userName.isNotEmpty ? userName[0].toUpperCase() : 'U';

    return Row(
      children: [
        // Avatar
        Container(
          width: ResponsiveUtils.getResponsiveIconSize(context, 80),
          height: ResponsiveUtils.getResponsiveIconSize(context, 80),
          decoration: BoxDecoration(
            color: AppTheme.peopleAvatarBackground,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              firstLetter,
              style: AppTextStyles.body(color: AppTheme.peopleAvatarTextColor)
                  .copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      32,
                    ),
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
        ),
        SizedBox(
          width: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        // Name
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                userName,
                style: AppTextStyles.h4(color: AppTheme.peopleTextColor)
                    .copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        24,
                      ),
                      fontWeight: FontWeight.bold,
                    ),
              ),
              if (viewModel.currentUserRole.isNotEmpty) ...[
                SizedBox(
                  height: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s4,
                  ),
                ),
                Text(
                  viewModel.currentUserRole,
                  style:
                      AppTextStyles.bodySmall(
                        color: AppTheme.peopleTextColor.withOpacity(0.8),
                      ).copyWith(
                        fontSize: ResponsiveUtils.getResponsiveFontSize(
                          context,
                          16,
                        ),
                      ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUserDetailsCard(
    BuildContext context,
    ProfileViewModel viewModel,
  ) {
    final userDetails = viewModel.currentUserDetails;

    return Container(
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
      ),
      decoration: BoxDecoration(
        color: AppTheme.profileCardBackground,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        border: Border.all(color: AppTheme.peopleListItemBorderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Name Field
          _buildDetailRow(
            context,
            label: 'Name',
            value: viewModel.currentUserName.isNotEmpty
                ? viewModel.currentUserName
                : 'N/A',
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          // Role Field
          _buildDetailRow(
            context,
            label: 'Role',
            value: viewModel.currentUserRole.isNotEmpty
                ? viewModel.currentUserRole
                : 'N/A',
          ),
          if (userDetails != null) ...[
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            // User ID Field
            _buildDetailRow(
              context,
              label: 'User ID',
              value: userDetails['id']?.toString() ?? 'N/A',
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            // Groups Field
            _buildDetailRow(
              context,
              label: 'Groups',
              value:
                  (userDetails['group_ids'] as List<dynamic>?)
                      ?.map((id) => id.toString())
                      .join(', ') ??
                  'N/A',
            ),
            if (userDetails['is_active'] != null) ...[
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
              // Active Status Field
              _buildDetailRow(
                context,
                label: 'Status',
                value: userDetails['is_active'] == true ? 'Active' : 'Inactive',
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style:
              AppTextStyles.bodySmall(
                color: AppTheme.peopleTextColor.withOpacity(0.6),
              ).copyWith(
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 12),
                fontWeight: FontWeight.w500,
              ),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s4),
        ),
        Text(
          value,
          style: AppTextStyles.body(color: AppTheme.peopleTextColor).copyWith(
            fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
          ),
        ),
      ],
    );
  }

  Widget _buildOwnerMessage(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      decoration: BoxDecoration(
        color: AppTheme.profileCardBackground,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        border: Border.all(color: AppTheme.peopleListItemBorderColor, width: 1),
      ),
      child: Row(
        children: [
          Icon(
            Icons.verified_user,
            size: ResponsiveUtils.getResponsiveIconSize(context, 24),
            color: AppTheme.peopleTextColor,
          ),
          SizedBox(
            width: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s12,
            ),
          ),
          Expanded(
            child: Text(
              'You are an owner.',
              style: AppTextStyles.body(color: AppTheme.peopleTextColor)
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
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/about_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AboutViewModel()..loadAboutInfo(),
      child: const _AboutScreenContent(),
    );
  }
}

class _AboutScreenContent extends StatefulWidget {
  const _AboutScreenContent();

  @override
  State<_AboutScreenContent> createState() => _AboutScreenContentState();
}

class _AboutScreenContentState extends State<_AboutScreenContent> {
  bool _isComponentsExpanded = false;

  @override
  Widget build(BuildContext context) {
    AppTheme.updateStatusBarStyle();
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Header with Back Button
            _buildHeader(context, screenWidth),

            // Content
            Expanded(
              child: _buildContent(context, screenWidth, screenHeight),
            ),

            // Bottom Navigation
            const BottomNavigationWidget(currentIndex: 3),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, double screenWidth) {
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
                color: AppTheme.createProfileTitleColor,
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
            AppConstants.about,
            style: AppTextStyles.h4(
              color: AppTheme.createProfileTitleColor,
            ).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 24),
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    double screenWidth,
    double screenHeight,
  ) {
    return Consumer<AboutViewModel>(
      builder: (context, viewModel, child) {
        if (viewModel.isLoading) {
          return Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(
                AppTheme.splashButtonBackgroundColor,
              ),
            ),
          );
        }

        if (viewModel.errorMessage != null) {
          return Center(
            child: Padding(
              padding: EdgeInsets.all(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    viewModel.errorMessage!,
                    style: AppTextStyles.body(
                      color: AppTheme.createProfileTitleColor,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s16,
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () => viewModel.loadAboutInfo(),
                    child: const Text('Retry'),
                  ),
                ],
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
              // Core State Section
              if (viewModel.coreState != null)
                _buildInfoSection(
                  context,
                  'Core State',
                  _buildCoreStateInfo(context, viewModel.coreState!),
                ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),

              // Configuration Section
              if (viewModel.config != null)
                _buildInfoSection(
                  context,
                  'Configuration',
                  _buildConfigInfo(context, viewModel.config!),
                ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),

              // Network Section
              _buildInfoSection(
                context,
                'Network',
                _buildNetworkInfo(context, viewModel),
              ),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),

              // Links Section
              _buildLinksSection(context),

              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),

              // Components Section
              if (viewModel.components != null)
                _buildExpandableComponentsSection(
                  context,
                  viewModel.components!,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildInfoSection(BuildContext context, String title, Widget content) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTextStyles.h4(
              color: AppTheme.createProfileTitleColor,
            ).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(context, 18),
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s12,
            ),
          ),
          content,
        ],
      ),
    );
  }

  Widget _buildExpandableComponentsSection(
    BuildContext context,
    List<String> components,
  ) {
    return Container(
      width: double.infinity,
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
      child: Column(
        children: [
          // Header with expand/collapse button
          GestureDetector(
            onTap: () {
              setState(() {
                _isComponentsExpanded = !_isComponentsExpanded;
              });
            },
            child: Padding(
              padding: EdgeInsets.all(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
              ),
              child: Row(
                children: [
                  Text(
                    'Loaded Components (${components.length})',
                    style: AppTextStyles.h4(
                      color: AppTheme.createProfileTitleColor,
                    )
                        .copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            18,
                          ),
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const Spacer(),
                  AnimatedRotation(
                    turns: _isComponentsExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      color: AppTheme.createProfileIconColor,
                      size: ResponsiveUtils.getResponsiveIconSize(context, 24),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Components list (shown when expanded)
          if (_isComponentsExpanded) ...[
            Container(
              padding: EdgeInsets.only(
                left: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
                right: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
                bottom: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
              child: _buildComponentsInfo(context, components),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCoreStateInfo(
    BuildContext context,
    Map<String, dynamic> coreState,
  ) {
    final state = coreState['state']?.toString().toUpperCase() ?? 'UNKNOWN';
    final recorderState = coreState['recorder_state'] as Map<String, dynamic>?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoRow(context, 'State', state),
        if (recorderState != null) ...[
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
          ),
          _buildInfoRow(
            context,
            'Migration in Progress',
            recorderState['migration_in_progress']?.toString() ?? 'false',
          ),
        ],
      ],
    );
  }

  Widget _buildConfigInfo(BuildContext context, Map<String, dynamic> config) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (config['version'] != null)
          _buildInfoRow(context, 'Version', config['version'].toString()),
        if (config['location_name'] != null) ...[
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
          ),
          _buildInfoRow(
            context,
            'Location',
            config['location_name'].toString(),
          ),
        ],
        if (config['time_zone'] != null) ...[
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
          ),
          _buildInfoRow(context, 'Time Zone', config['time_zone'].toString()),
        ],
        if (config['latitude'] != null && config['longitude'] != null) ...[
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
          ),
          _buildInfoRow(
            context,
            'Coordinates',
            '${config['latitude']}, ${config['longitude']}',
          ),
        ],
        if (config['safe_mode'] != null) ...[
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
          ),
          _buildInfoRow(context, 'Safe Mode', config['safe_mode'].toString()),
        ],
      ],
    );
  }

  Widget _buildComponentsInfo(BuildContext context, List<String> components) {
    return Wrap(
      spacing: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
      runSpacing: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
      children: components.map((component) {
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s12,
            ),
            vertical: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s8,
            ),
          ),
          decoration: BoxDecoration(
            color: AppTheme.peopleAvatarBackground,
            borderRadius: BorderRadius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
            ),
          ),
          child: Text(
            component,
            style: AppTextStyles.bodySmall(
              color: AppTheme.peopleAvatarTextColor,
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildNetworkInfo(BuildContext context, AboutViewModel viewModel) {
    final ipAddress = viewModel.ipAddress ?? AppConstants.unknown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [_buildInfoRow(context, 'IPv4 Address', ipAddress)],
    );
  }

  Widget _buildLinksSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLinkItem(
          context,
          'Licensing',
          () => _openUrl(AppConstants.licensingUrl),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        _buildLinkItem(
          context,
          'Terms of Use',
          () => _openUrl(AppConstants.termsOfUseUrl),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
        ),
        _buildLinkItem(
          context,
          'Open Source Libraries',
          () => _openUrl(AppConstants.openSourceLibrariesUrl),
        ),
      ],
    );
  }

  Widget _buildLinkItem(
    BuildContext context,
    String title,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
            ),
          ),
          Icon(
            Icons.open_in_new,
            size: ResponsiveUtils.getResponsiveIconSize(context, 20),
            color: AppTheme.createProfileIconColor,
          ),
        ],
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    try {
      final Uri uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.platformDefault);
      } else {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to open URL: $url'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Widget _buildInfoRow(BuildContext context, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: AppTextStyles.bodySmall(
              color: AppTheme.createProfileHintColor,
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/people_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';
import 'create_user_screen.dart';

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => PeopleViewModel(),
      child: const _PeopleScreenContent(),
    );
  }
}

class _PeopleScreenContent extends StatefulWidget {
  const _PeopleScreenContent();

  @override
  State<_PeopleScreenContent> createState() => _PeopleScreenContentState();
}

class _PeopleScreenContentState extends State<_PeopleScreenContent> {
  @override
  void initState() {
    super.initState();
    AppTheme.updateStatusBarStyle();
    // Load users when screen is initialized
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final viewModel = Provider.of<PeopleViewModel>(context, listen: false);
      viewModel.loadUsers();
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
        child: Stack(
          children: [
            Column(
              children: [
                // Header with Back Button
                _buildHeader(context, screenWidth),

                // Search Bar
                _buildSearchBar(context, screenWidth, isDarkMode),

                // People List
                Expanded(
                  child: _buildPeopleList(
                    context,
                    screenWidth,
                    screenHeight,
                  ),
                ),

                // Bottom Navigation
                const BottomNavigationWidget(currentIndex: 3),
              ],
            ),

            // Floating Add Button
            Positioned(
              bottom: screenHeight * 0.12,
              right: screenWidth * 0.05,
              child: _buildFloatingAddButton(
                context,
                screenWidth,
                screenHeight,
                isDarkMode,
              ),
            ),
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
            onTap: () => Navigator.pop(context),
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
            AppConstants.people,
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

  Widget _buildSearchBar(
    BuildContext context,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: ResponsiveUtils.getResponsiveSpacing(
          context,
          AppSpacing.s20,
        ),
        vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Container(
        height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s48),
        decoration: BoxDecoration(
          color: AppTheme.createProfileInputBgColor,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            SvgPicture.asset(
              'assets/images/search_light.svg',
              width: ResponsiveUtils.getResponsiveIconSize(context, 20),
              height: ResponsiveUtils.getResponsiveIconSize(context, 20),
              colorFilter: ColorFilter.mode(
                AppTheme.createProfileIconColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
            ),
            Expanded(
              child: Text(
                AppConstants.searchPlaceholder,
                style: AppTextStyles.body(color: AppTheme.createProfileHintColor),
              ),
            ),
            SvgPicture.asset(
              'assets/images/search_trail_light.svg',
              width: ResponsiveUtils.getResponsiveIconSize(context, 20),
              height: ResponsiveUtils.getResponsiveIconSize(context, 20),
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
          ],
        ),
      ),
    );
  }

  Widget _buildPeopleList(
    BuildContext context,
    double screenWidth,
    double screenHeight,
  ) {
    return Consumer<PeopleViewModel>(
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
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  viewModel.errorMessage!,
                  style: AppTextStyles.body(
                    color: AppTheme.createProfileErrorTextColor,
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
                  onPressed: () => viewModel.loadUsers(),
                  child: Text('Retry'),
                ),
              ],
            ),
          );
        }

        if (viewModel.people.isEmpty) {
          return Center(
            child: Text(
              'No people found',
              style: AppTextStyles.body(
                color: AppTheme.createProfileHintColor,
              ),
            ),
          );
        }

        // Single container with all items
        return SingleChildScrollView(
          child: Column(
            children: [
              Container(
                margin: EdgeInsets.symmetric(
                  horizontal: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s20,
                  ),
                ),
                decoration: BoxDecoration(
                  color: AppTheme.serverCardBackgroundColor,
                  borderRadius: BorderRadius.circular(
                    ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s12,
                    ),
                  ),
                  border: Border.all(
                    color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(viewModel.people.length, (index) {
                    final person = viewModel.people[index];
                    final isLast = index == viewModel.people.length - 1;
                    return _buildPersonItem(context, person, isLast);
                  }),
                ),
              ),
              SizedBox(
                height: screenHeight * 0.12,
              ), // Space for floating button
            ],
          ),
        );
      },
    );
  }

  Widget _buildPersonItem(
    BuildContext context,
    PersonItem person,
    bool isLast,
  ) {
    return Column(
      children: [
        InkWell(
          onTap: () => _showPersonDetailsDialog(context, person),
          child: Padding(
            padding: EdgeInsets.all(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
            ),
            child: Row(
              children: [
                // Avatar
                Container(
                  width: ResponsiveUtils.getResponsiveIconSize(context, 48),
                  height: ResponsiveUtils.getResponsiveIconSize(context, 48),
                  decoration: BoxDecoration(
                    color: AppTheme.createProfileInputBgColor,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      person.name.isNotEmpty
                          ? person.name[0].toUpperCase()
                          : 'A',
                      style:
                          AppTextStyles.body(
                            color: AppTheme.createProfileTitleColor,
                          ).copyWith(
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              20,
                            ),
                            fontWeight: FontWeight.bold,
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
                // Name and Role
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        person.name,
                        style:
                            AppTextStyles.body(
                              color: AppTheme.createProfileTitleColor,
                            ).copyWith(
                              fontSize: ResponsiveUtils.getResponsiveFontSize(
                                context,
                                16,
                              ),
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s4,
                        ),
                      ),
                      Text(
                        person.role,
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
                // Arrow Icon
                Icon(
                  Icons.arrow_forward_rounded,
                  size: ResponsiveUtils.getResponsiveIconSize(context, 16),
                  color: AppTheme.createProfileIconColor,
                ),
              ],
            ),
          ),
        ),
        // Divider
        if (!isLast)
          Container(
            height: 1,
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
            margin: EdgeInsets.symmetric(
              horizontal: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
          ),
      ],
    );
  }

  void _showPersonDetailsDialog(BuildContext context, PersonItem person) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _PersonDetailsBottomSheet(
        person: person,
        onEditLogin: () {
          Navigator.pop(sheetContext);
          final viewModel = Provider.of<PeopleViewModel>(
            context,
            listen: false,
          );
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CreateUserScreen(
                editPersonId: person.id,
                initialName: person.name,
                initialRole: person.role,
                peopleViewModel: viewModel,
              ),
            ),
          ).then((result) {
            if (result == true) {
              viewModel.loadUsers();
            }
          });
        },
        onDelete: () async {
          Navigator.pop(sheetContext);
          final viewModel = Provider.of<PeopleViewModel>(
            context,
            listen: false,
          );
          final success = await viewModel.deleteUser(person.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  success
                      ? 'User deleted successfully'
                      : (viewModel.errorMessage ?? 'Failed to delete user'),
                ),
                backgroundColor: success
                    ? Colors.green
                    : AppTheme.createProfileErrorTextColor,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        },
      ),
    );
  }

  Widget _buildFloatingAddButton(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    // Determine if device is tablet based on screen width
    final isTablet = screenWidth > 600;

    // Responsive sizing: 40% for phone, 25% for tablet
    final buttonWidth = isTablet ? screenWidth * 0.25 : screenWidth * 0.4;
    final buttonHeight = screenHeight * 0.06;

    return GestureDetector(
      onTap: () async {
        final viewModel = Provider.of<PeopleViewModel>(context, listen: false);
        final result = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CreateUserScreen(peopleViewModel: viewModel),
          ),
        );

        // Refresh the list if user was created
        if (result == true && context.mounted) {
          viewModel.loadUsers();
        }
      },
      child: Container(
        width: buttonWidth,
        height: buttonHeight,
        decoration: BoxDecoration(
          color: AppTheme.addDeviceBgColor,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add,
              color: AppTheme.addDeviceTextColor,
              size: ResponsiveUtils.getResponsiveIconSize(context, 24),
            ),
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s8,
              ),
            ),
            Text(
              AppConstants.add,
              style: AppTextStyles.body(color: AppTheme.addDeviceTextColor)
                  .copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      16,
                    ),
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class PersonItem {
  final String id;
  final String name;
  final String role;

  PersonItem({required this.id, required this.name, required this.role});
}

class _PersonDetailsBottomSheet extends StatefulWidget {
  final PersonItem person;
  final VoidCallback onEditLogin;
  final VoidCallback onDelete;

  const _PersonDetailsBottomSheet({
    required this.person,
    required this.onEditLogin,
    required this.onDelete,
  });

  @override
  State<_PersonDetailsBottomSheet> createState() =>
      _PersonDetailsBottomSheetState();
}

class _PersonDetailsBottomSheetState extends State<_PersonDetailsBottomSheet> {
  final TextEditingController _displayNameController = TextEditingController();
  String _selectedRole = 'Admin';

  @override
  void initState() {
    super.initState();
    _displayNameController.text = widget.person.name;
    _selectedRole = widget.person.role;
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.4;
    final radius = BorderRadius.vertical(
      top: Radius.circular(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
    );

    return SafeArea(
      top: false,
      child: Container(
        height: height,
        width: double.infinity,
        decoration: BoxDecoration(
          color: AppTheme.backgroundWhite,
          borderRadius: radius,
          border: Border.all(
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        padding: EdgeInsets.all(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s20),
        ),
        child: Column(
          children: [
            Center(
              child: Container(
                width: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s48,
                ),
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.createProfileHintColor.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(
                    ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
            ),
            // Header with title and menu
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.person.name,
                    style: AppTextStyles.h4(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        20,
                      ),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert,
                    color: AppTheme.createProfileIconColor,
                    size: ResponsiveUtils.getResponsiveIconSize(
                      context,
                      24,
                    ),
                  ),
                  onSelected: (value) {
                    if (value == 'edit') {
                      widget.onEditLogin();
                    } else if (value == 'delete') {
                      widget.onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem(
                      value: 'edit',
                      child: Text(
                        AppConstants.editLogin,
                        style: AppTextStyles.body(
                          color: AppTheme.createProfileTitleColor,
                        ),
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        AppConstants.delete,
                        style: AppTextStyles.body(
                          color: AppTheme.createProfileErrorTextColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    // Display Name Field
                    _buildTextField(
                      context,
                      controller: _displayNameController,
                      label: AppConstants.displayName,
                      hintText: AppConstants.namePlaceholder,
                    ),
                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s16,
                      ),
                    ),
                    // Role Dropdown
                    _buildRoleDropdown(context),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
            ),
            // Exit Button
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Text(
                AppConstants.exit,
                style: AppTextStyles.body(
                  color: AppTheme.createProfileIconColor,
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
  }

  Widget _buildTextField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    required String hintText,
  }) {
    return Container(
      padding: EdgeInsets.only(
        top: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Stack(
        children: [
          TextFormField(
            controller: controller,
            enabled: false,
            style: AppTextStyles.body(color: AppTheme.createProfileTitleColor)
                .copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                  fontWeight: FontWeight.bold,
                ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle:
                  AppTextStyles.body(
                    color: AppTheme.createProfileHintColor,
                  ).copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      16,
                    ),
                  ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide.none,
              ),
              disabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide.none,
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
                vertical: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
              filled: true,
              fillColor: AppTheme.createProfileInputBgColor,
            ),
          ),
          Positioned(
            left: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s6),
            top: ResponsiveUtils.getResponsiveSpacing(context, -AppSpacing.s6),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s8,
                ),
                vertical: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s2,
                ),
              ),
              decoration: BoxDecoration(
                color: AppTheme.backgroundWhite,
              ),
              child: Text(
                label,
                style:
                    AppTextStyles.bodySmall(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        12,
                      ),
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleDropdown(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                width: 1,
              ),
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
              ),
            ),
            child: DropdownButtonFormField<String>(
              value: _selectedRole,
              decoration: InputDecoration(
                contentPadding: EdgeInsets.symmetric(
                  horizontal: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                  vertical: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
              ),
              style: AppTextStyles.body(color: AppTheme.createProfileTitleColor)
                  .copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      16,
                    ),
                    fontWeight: FontWeight.bold,
                  ),
              dropdownColor: AppTheme.backgroundWhite,
              icon: Icon(
                Icons.keyboard_arrow_down,
                color: AppTheme.createProfileIconColor,
                size: ResponsiveUtils.getResponsiveIconSize(context, 24),
              ),
              items: ['Admin', 'User', 'Limited'].map((String role) {
                return DropdownMenuItem<String>(value: role, child: Text(role));
              }).toList(),
              onChanged: null,
            ),
          ),
          Positioned(
            left: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s6),
            top: ResponsiveUtils.getResponsiveSpacing(context, -AppSpacing.s6),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s8,
                ),
                vertical: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s2,
                ),
              ),
              decoration: BoxDecoration(
                color: AppTheme.backgroundWhite,
              ),
              child: Text(
                AppConstants.role,
                style:
                    AppTextStyles.bodySmall(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        12,
                      ),
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

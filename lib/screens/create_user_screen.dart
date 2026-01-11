import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/create_user_viewmodel.dart';
import '../viewmodels/people_viewmodel.dart';

class CreateUserScreen extends StatelessWidget {
  final String? editPersonId;
  final String? initialName;
  final String? initialRole;
  final PeopleViewModel? peopleViewModel;

  const CreateUserScreen({
    super.key,
    this.editPersonId,
    this.initialName,
    this.initialRole,
    this.peopleViewModel,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CreateUserViewModel(),
      child: _CreateUserScreenContent(
        editPersonId: editPersonId,
        initialName: initialName,
        initialRole: initialRole,
        peopleViewModel: peopleViewModel,
      ),
    );
  }
}

class _CreateUserScreenContent extends StatefulWidget {
  final String? editPersonId;
  final String? initialName;
  final String? initialRole;
  final PeopleViewModel? peopleViewModel;

  const _CreateUserScreenContent({
    this.editPersonId,
    this.initialName,
    this.initialRole,
    this.peopleViewModel,
  });

  @override
  State<_CreateUserScreenContent> createState() =>
      _CreateUserScreenContentState();
}

class _CreateUserScreenContentState extends State<_CreateUserScreenContent> {
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _showSuccessPopup = false;
  bool _hasConfirmPasswordError = false;
  bool get _isEditMode => widget.editPersonId != null;
  CreateUserViewModel? _viewModel;

  @override
  void initState() {
    super.initState();
    // Pre-fill fields if in edit mode
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _viewModel = Provider.of<CreateUserViewModel>(context, listen: false);

      if (_isEditMode) {
        if (widget.initialName != null) {
          _viewModel!.nameController.text = widget.initialName!;
        }
        if (widget.initialRole != null) {
          _viewModel!.setRole(widget.initialRole!);
        }
      }

      // Add listeners for password validation
      _viewModel!.passwordController.addListener(_validatePasswords);
      _viewModel!.confirmPasswordController.addListener(_validatePasswords);
    });
  }

  @override
  void dispose() {
    // Remove listeners
    if (_viewModel != null) {
      _viewModel!.passwordController.removeListener(_validatePasswords);
      _viewModel!.confirmPasswordController.removeListener(_validatePasswords);
    }
    super.dispose();
  }

  void _validatePasswords() {
    if (!mounted || _viewModel == null) return;

    setState(() {
      // Only check if passwords match, no length restrictions
      _hasConfirmPasswordError =
          _viewModel!.confirmPasswordController.text.isNotEmpty &&
          _viewModel!.confirmPasswordController.text !=
              _viewModel!.passwordController.text;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppTheme.themeNotifier,
      builder: (context, isDarkMode, child) {
        return Scaffold(
          backgroundColor: AppTheme.createUserBackground,
          body: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    // Header
                    _buildHeader(context),

                    // Form Content
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s20,
                          ),
                        ),
                        child: Consumer<CreateUserViewModel>(
                          builder: (context, viewModel, child) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  height: ResponsiveUtils.getResponsiveSpacing(
                                    context,
                                    AppSpacing.s24,
                                  ),
                                ),

                                // Username Field
                                _buildTextField(
                                  context,
                                  controller: viewModel.usernameController,
                                  label: AppConstants.username,
                                  hintText: AppConstants.username,
                                ),

                                // Password Field
                                _buildPasswordField(
                                  context,
                                  controller: viewModel.passwordController,
                                  label: AppConstants.password,
                                  hintText: AppConstants.password,
                                  obscureText: _obscurePassword,
                                  onToggleVisibility: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                  onChanged: _validatePasswords,
                                ),

                                // Confirm Password Field
                                _buildPasswordField(
                                  context,
                                  controller:
                                      viewModel.confirmPasswordController,
                                  label: AppConstants.confirmPassword,
                                  hintText: AppConstants.confirmPassword,
                                  obscureText: _obscureConfirmPassword,
                                  onToggleVisibility: () {
                                    setState(() {
                                      _obscureConfirmPassword =
                                          !_obscureConfirmPassword;
                                    });
                                  },
                                  hasError: _hasConfirmPasswordError,
                                  errorText: _hasConfirmPasswordError
                                      ? 'Passwords do not match'
                                      : null,
                                  onChanged: _validatePasswords,
                                ),

                                // Display Name Field
                                _buildTextField(
                                  context,
                                  controller: viewModel.nameController,
                                  label: AppConstants.displayName,
                                  hintText: AppConstants.namePlaceholder,
                                ),

                                // Role Dropdown
                                _buildRoleDropdown(context, viewModel),

                                SizedBox(
                                  height: ResponsiveUtils.getResponsiveSpacing(
                                    context,
                                    AppSpacing.s32,
                                  ),
                                ),

                                // Create Button
                                _buildCreateButton(context, viewModel),

                                SizedBox(
                                  height: ResponsiveUtils.getResponsiveSpacing(
                                    context,
                                    AppSpacing.s32,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),

                // Success Popup
                if (_showSuccessPopup) _buildSuccessPopup(context),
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
          // Close Button (X)
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(
              Icons.close,
              color: AppTheme.createUserTextColor,
              size: ResponsiveUtils.getResponsiveIconSize(context, 24),
            ),
          ),
          Expanded(
            child: Text(
              _isEditMode
                  ? widget.initialName ?? AppConstants.addNewUser
                  : AppConstants.addNewUser,
              textAlign: TextAlign.center,
              style: AppTextStyles.h4(color: AppTheme.createUserTextColor)
                  .copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      20,
                    ),
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          // Spacer to balance the close button
          SizedBox(width: ResponsiveUtils.getResponsiveIconSize(context, 24)),
        ],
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
            style: AppTextStyles.body(color: AppTheme.createUserTextColor)
                .copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle:
                  AppTextStyles.body(
                    color: AppTheme.createUserTextColor.withOpacity(0.5),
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
                borderSide: BorderSide(
                  color: AppTheme.textFieldBorderColor,
                  width: 1,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide(
                  color: AppTheme.textFieldBorderColor,
                  width: 1,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                ),
                borderSide: BorderSide(
                  color: AppTheme.textFieldBorderColor,
                  width: 2,
                ),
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
              decoration: BoxDecoration(color: AppTheme.createUserBackground),
              child: Text(
                label,
                style:
                    AppTextStyles.bodySmall(
                      color: AppTheme.createUserTextColor,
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

  Widget _buildPasswordField(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    required String hintText,
    required bool obscureText,
    required VoidCallback onToggleVisibility,
    bool hasError = false,
    String? errorText,
    VoidCallback? onChanged,
  }) {
    final errorColor = AppTheme.errorColor;
    final borderColor = hasError ? errorColor : AppTheme.textFieldBorderColor;

    return Container(
      padding: EdgeInsets.only(
        top: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              TextFormField(
                controller: controller,
                obscureText: obscureText,
                onChanged: onChanged != null ? (value) => onChanged() : null,
                style: AppTextStyles.body(color: AppTheme.createUserTextColor)
                    .copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                    ),
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle:
                      AppTextStyles.body(
                        color: AppTheme.createUserTextColor.withOpacity(0.5),
                      ).copyWith(
                        fontSize: ResponsiveUtils.getResponsiveFontSize(
                          context,
                          16,
                        ),
                      ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s8,
                      ),
                    ),
                    borderSide: BorderSide(
                      color: borderColor,
                      width: hasError ? 2 : 1,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s8,
                      ),
                    ),
                    borderSide: BorderSide(
                      color: borderColor,
                      width: hasError ? 2 : 1,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s8,
                      ),
                    ),
                    borderSide: BorderSide(
                      color: borderColor,
                      width: hasError ? 2 : 2,
                    ),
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
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscureText ? Icons.visibility : Icons.visibility_off,
                      color: borderColor,
                      size: ResponsiveUtils.getResponsiveIconSize(context, 20),
                    ),
                    onPressed: onToggleVisibility,
                  ),
                ),
              ),
              Positioned(
                left: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s6,
                ),
                top: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  -AppSpacing.s6,
                ),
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
                    color: AppTheme.createUserBackground,
                  ),
                  child: Text(
                    label,
                    style:
                        AppTextStyles.bodySmall(
                          color: AppTheme.createUserTextColor,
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
          // Error text
          if (hasError && errorText != null)
            Padding(
              padding: EdgeInsets.only(
                top: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s4,
                ),
                left: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
              child: Text(
                errorText,
                style: AppTextStyles.bodySmall(color: errorColor).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRoleDropdown(
    BuildContext context,
    CreateUserViewModel viewModel,
  ) {
    return Container(
      padding: EdgeInsets.only(
        top: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: AppTheme.textFieldBorderColor,
                width: 1,
              ),
              borderRadius: BorderRadius.circular(
                ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
              ),
            ),
            child: DropdownButtonFormField<String>(
              value: viewModel.selectedRole,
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
                focusedBorder: InputBorder.none,
              ),
              style: AppTextStyles.body(color: AppTheme.createUserTextColor)
                  .copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      16,
                    ),
                  ),
              dropdownColor: AppTheme.createUserBackground,
              icon: Icon(
                Icons.keyboard_arrow_down,
                color: AppTheme.createUserTextColor,
                size: ResponsiveUtils.getResponsiveIconSize(context, 24),
              ),
              items: ['Admin', 'User', 'Limited'].map((String role) {
                return DropdownMenuItem<String>(value: role, child: Text(role));
              }).toList(),
              onChanged: (String? newValue) {
                if (newValue != null) {
                  viewModel.setRole(newValue);
                }
              },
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
              decoration: BoxDecoration(color: AppTheme.createUserBackground),
              child: Text(
                AppConstants.role,
                style:
                    AppTextStyles.bodySmall(
                      color: AppTheme.createUserTextColor,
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

  Widget _buildCreateButton(
    BuildContext context,
    CreateUserViewModel viewModel,
  ) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: () async {
          if (_isEditMode) {
            // Update user
            if (widget.peopleViewModel == null) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('PeopleViewModel not available'),
                    backgroundColor: AppTheme.personDetailsDeleteText,
                    duration: const Duration(seconds: 3),
                  ),
                );
              }
              return;
            }

            final success = await widget.peopleViewModel!.updateUser(
              userId: widget.editPersonId!,
              name: viewModel.nameController.text,
              role: viewModel.selectedRole,
            );

            if (success) {
              // Show success popup
              setState(() {
                _showSuccessPopup = true;
              });
            } else {
              // Show error
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      widget.peopleViewModel!.errorMessage ??
                          'Failed to update user',
                    ),
                    backgroundColor: AppTheme.personDetailsDeleteText,
                    duration: const Duration(seconds: 3),
                  ),
                );
              }
            }
          } else {
            // Create user
            // Validate fields
            if (viewModel.nameController.text.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Please enter a display name'),
                  backgroundColor: AppTheme.personDetailsDeleteText,
                  duration: const Duration(seconds: 2),
                ),
              );
              return;
            }

            if (viewModel.usernameController.text.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Please enter a username'),
                  backgroundColor: AppTheme.personDetailsDeleteText,
                  duration: const Duration(seconds: 2),
                ),
              );
              return;
            }

            if (viewModel.passwordController.text.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Please enter a password'),
                  backgroundColor: AppTheme.personDetailsDeleteText,
                  duration: const Duration(seconds: 2),
                ),
              );
              return;
            }

            // Check if passwords match (validation is also done in real-time)
            if (viewModel.passwordController.text !=
                viewModel.confirmPasswordController.text) {
              setState(() {
                _hasConfirmPasswordError = true;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Passwords do not match'),
                  backgroundColor: AppTheme.personDetailsDeleteText,
                  duration: const Duration(seconds: 2),
                ),
              );
              return;
            }

            // Clear error if passwords match
            setState(() {
              _hasConfirmPasswordError = false;
            });

            // Try to get PeopleViewModel from context or use passed instance
            PeopleViewModel? peopleViewModel = widget.peopleViewModel;
            if (peopleViewModel == null) {
              try {
                peopleViewModel = Provider.of<PeopleViewModel>(
                  context,
                  listen: false,
                );
              } catch (e) {
                // Provider not available
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('PeopleViewModel not available'),
                      backgroundColor: AppTheme.personDetailsDeleteText,
                      duration: const Duration(seconds: 3),
                    ),
                  );
                }
                return;
              }
            }

            final result = await peopleViewModel.createUser(
              name: viewModel.nameController.text,
              username: viewModel.usernameController.text,
              password: viewModel.passwordController.text,
              role: viewModel.selectedRole,
            );

            if (result != null && result['success'] == true) {
              // Show success popup
              setState(() {
                _showSuccessPopup = true;
              });
            } else {
              // Show error
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      peopleViewModel.errorMessage ?? 'Failed to create user',
                    ),
                    backgroundColor: AppTheme.personDetailsDeleteText,
                    duration: const Duration(seconds: 3),
                  ),
                );
              }
            }
          }
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.createUserButtonBg,
          padding: EdgeInsets.symmetric(
            vertical: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s16,
            ),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
            ),
          ),
        ),
        child: Text(
          _isEditMode ? AppConstants.update : AppConstants.create,
          style: AppTextStyles.body(color: AppTheme.createUserButtonText)
              .copyWith(
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                fontWeight: FontWeight.bold,
              ),
        ),
      ),
    );
  }

  Widget _buildSuccessPopup(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      color: Colors.black.withOpacity(0.5),
      child: Center(
        child: Container(
          width: screenWidth * 0.7,
          height: screenHeight * 0.3,
          padding: EdgeInsets.all(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
          ),
          decoration: BoxDecoration(
            color: AppTheme.createUserSuccessBg,
            borderRadius: BorderRadius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                AppConstants.success,
                style: AppTextStyles.h4(color: AppTheme.createUserSuccessText)
                    .copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        20,
                      ),
                      fontWeight: FontWeight.bold,
                    ),
              ),
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s24,
                ),
              ),
              GestureDetector(
                onTap: () {
                  // Close the popup
                  setState(() {
                    _showSuccessPopup = false;
                  });

                  // Close the screen and return to people screen
                  // The PeopleScreen will handle refreshing the list when it receives true
                  Navigator.pop(context, true);
                },
                child: Text(
                  AppConstants.close,
                  style: AppTextStyles.body(color: AppTheme.createUserCloseText)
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
      ),
    );
  }
}

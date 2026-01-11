import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:young_home/screens/login_screen.dart';

import '../services/server_manager.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/create_profile_viewmodel.dart';
import 'set_location_screen.dart';

class CreateProfileScreen extends StatefulWidget {
  const CreateProfileScreen({super.key});

  @override
  State<CreateProfileScreen> createState() => _CreateProfileScreenState();
}

class _CreateProfileScreenState extends State<CreateProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _displayNameController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _hasConfirmPasswordError = false;
  bool _hasUsernameError = false;

  @override
  void initState() {
    super.initState();
    // Set status bar style
    AppTheme.updateStatusBarStyle();

    // Add listeners to text fields for real-time validation
    _passwordController.addListener(_validatePasswords);
    _confirmPasswordController.addListener(_validatePasswords);

    // Check onboarding status when screen loads
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkOnboardingStatus();
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _displayNameController.dispose();
    super.dispose();
  }

  void _validatePasswords() {
    setState(() {
      // Only check if passwords match, no length restrictions
      _hasConfirmPasswordError =
          _confirmPasswordController.text.isNotEmpty &&
          _confirmPasswordController.text != _passwordController.text;
    });
  }

  void _createProfile() async {
    if (_formKey.currentState!.validate()) {
      // Check if passwords match
      if (_passwordController.text == _confirmPasswordController.text) {
        setState(() {
          _hasUsernameError = false;
          _hasConfirmPasswordError = false;
        });

        final viewModel = Provider.of<CreateProfileViewModel>(
          context,
          listen: false,
        );

        final success = await viewModel.createProfile(
          username: _usernameController.text.trim(),
          name: _displayNameController.text,
          password: _passwordController.text,
        );

        if (success) {
          // Store user data
          await viewModel.storeUserData();

          // Navigate to set location screen
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => const SetLocationScreen(),
              ),
            );
          }
        } else {
          // Check if user step is already done (admin exists)
          if (viewModel.userStepDone) {
            // Show snackbar that user creation is done
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'User creation is alreadydone\nplease login to continue',
                    style: AppTextStyles.body(color: Colors.white).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                    ),
                  ),
                  backgroundColor: AppTheme.welcomeStartButtonBg,
                  duration: const Duration(seconds: 3),
                ),
              );

              // Navigate to login screen
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
              );
            }
          } else {
            // Show error message from ViewModel
            if (viewModel.errorMessage != null && mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    viewModel.errorMessage!,
                    style: AppTextStyles.body(color: Colors.white).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                    ),
                  ),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        }
      } else {
        setState(() {
          _hasConfirmPasswordError = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
      body: SafeArea(
        child: Consumer<CreateProfileViewModel>(
          builder: (context, viewModel, child) {
            return SingleChildScrollView(
              padding: ResponsiveUtils.getResponsiveHorizontalPadding(context),
              child: Column(
                children: [
                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s48,
                    ),
                  ),

                  // Page indicator
                  _buildPageIndicator(),

                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    ),
                  ),

                  // Title
                  Text(
                    'Create User Profile',
                    style:
                        AppTextStyles.h2(
                          color: AppTheme.onboardingTitleColor,
                        ).copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            36,
                          ),
                        ),
                  ),

                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    ),
                  ),

                  // Form Card (only text fields)
                  Container(
                    padding: EdgeInsets.all(
                      ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s16,
                      ),
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.formCardBackground,
                      borderRadius: BorderRadius.circular(
                        ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s12,
                        ),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.shadowColor,
                          blurRadius: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s8,
                          ),
                          offset: Offset(
                            0,
                            ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          _buildTextField(
                            controller: _usernameController,
                            label: 'Username',
                            hintText: 'Username',
                            hasError: _hasUsernameError,
                            isEnabled: !viewModel.isLoading,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter a username';
                              }
                              // Check for lowercase requirement
                              if (value != value.toLowerCase()) {
                                return 'Username must be lowercase';
                              }
                              // Check for no spaces
                              if (value.contains(' ')) {
                                return 'Username cannot contain spaces';
                              }
                              return null;
                            },
                          ),

                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s16,
                            ),
                          ),

                          _buildPasswordField(
                            controller: _passwordController,
                            label: 'Password',
                            hintText: 'Password',
                            obscureText: _obscurePassword,
                            onToggleVisibility: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                            hasError: false, // No password length validation
                            isEnabled: !viewModel.isLoading,
                            onChanged: (value) => _validatePasswords(),
                          ),

                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s16,
                            ),
                          ),

                          _buildPasswordField(
                            controller: _confirmPasswordController,
                            label: 'Confirm Password',
                            hintText: 'Confirm Password',
                            obscureText: _obscureConfirmPassword,
                            onToggleVisibility: () {
                              setState(() {
                                _obscureConfirmPassword =
                                    !_obscureConfirmPassword;
                              });
                            },
                            hasError: _hasConfirmPasswordError,
                            isEnabled: !viewModel.isLoading,
                            onChanged: (value) => _validatePasswords(),
                            errorText: _hasConfirmPasswordError
                                ? 'Does not match password'
                                : null,
                          ),

                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s16,
                            ),
                          ),

                          _buildTextField(
                            controller: _displayNameController,
                            label: 'Display Name',
                            hintText: 'Name',
                            isEnabled: !viewModel.isLoading,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter a display name';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s48,
                    ),
                  ),

                  // Create Profile Button
                  Container(
                    width: ResponsiveUtils.isMobile(context)
                        ? MediaQuery.of(context).size.width *
                              0.6 // 60% width for mobile
                        : ResponsiveUtils.getResponsiveButtonWidth(context),
                    height: ResponsiveUtils.getResponsiveButtonHeight(context),
                    decoration: BoxDecoration(
                      color: AppTheme.welcomeStartButtonBg,
                      borderRadius: BorderRadius.circular(
                        ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s12,
                        ),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.shadowColor,
                          blurRadius: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s8,
                          ),
                          offset: Offset(
                            0,
                            ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: viewModel.isLoading ? null : _createProfile,
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s12,
                          ),
                        ),
                        child: Center(
                          child: viewModel.isLoading
                              ? SizedBox(
                                  width: ResponsiveUtils.getResponsiveIconSize(
                                    context,
                                    20,
                                  ),
                                  height: ResponsiveUtils.getResponsiveIconSize(
                                    context,
                                    20,
                                  ),
                                  child: CircularProgressIndicator(
                                    strokeWidth:
                                        ResponsiveUtils.isMobile(context)
                                        ? 2
                                        : 3,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white,
                                    ),
                                  ),
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      color: AppTheme.welcomeStartButtonText,
                                      size:
                                          ResponsiveUtils.getResponsiveIconSize(
                                            context,
                                            ResponsiveUtils.isMobile(context)
                                                ? 18
                                                : 20,
                                          ),
                                    ),
                                    SizedBox(
                                      width:
                                          ResponsiveUtils.getResponsiveSpacing(
                                            context,
                                            AppSpacing.s8,
                                          ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        'Create Profile',
                                        style:
                                            AppTextStyles.button(
                                              color: AppTheme
                                                  .welcomeStartButtonText,
                                            ).copyWith(
                                              fontSize:
                                                  ResponsiveUtils.getResponsiveFontSize(
                                                    context,
                                                    ResponsiveUtils.isMobile(
                                                          context,
                                                        )
                                                        ? 14
                                                        : 16,
                                                  ),
                                            ),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 1,
                                      ),
                                    ),
                                  ],
                                ),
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
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPageIndicator() {
    final dotSize = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s8,
    );
    final dotSpacing = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s8,
    );
    final activeDotWidth = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s16,
    );
    final inactiveDotWidth = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s36,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: inactiveDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarInactive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: activeDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarActive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: inactiveDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarInactive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: inactiveDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.welcomeTabBarInactive,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    bool hasError = false,
    bool isEnabled = true,
    String? Function(String?)? validator,
  }) {
    return Container(
      padding: EdgeInsets.only(
        top: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Stack(
        children: [
          TextFormField(
            controller: controller,
            enabled: isEnabled,
            validator: validator,
            style:
                AppTextStyles.body(
                  color: isEnabled
                      ? AppTheme.onboardingTitleColor
                      : AppTheme.hintsColor,
                ).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: AppTextStyles.body(color: AppTheme.hintsColor)
                  .copyWith(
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
              decoration: BoxDecoration(color: AppTheme.formCardBackground),
              child: Text(
                label,
                style:
                    AppTextStyles.bodySmall(
                      color: AppTheme.textFieldHeaderColor,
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

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    required bool obscureText,
    required VoidCallback onToggleVisibility,
    required bool hasError,
    required Function(String) onChanged,
    bool isEnabled = true,
    String? errorText,
  }) {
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
                enabled: isEnabled,
                obscureText: obscureText,
                onChanged: onChanged,
                style:
                    AppTextStyles.body(
                      color: isEnabled
                          ? AppTheme.onboardingTitleColor
                          : AppTheme.hintsColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        16,
                      ),
                    ),
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: AppTextStyles.body(color: AppTheme.hintsColor)
                      .copyWith(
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
                      color: hasError
                          ? AppTheme.errorColor
                          : AppTheme.textFieldBorderColor,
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
                      color: hasError
                          ? AppTheme.errorColor
                          : AppTheme.textFieldBorderColor,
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
                      color: hasError
                          ? AppTheme.errorColor
                          : AppTheme.textFieldBorderColor,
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
                  suffixIcon: hasError
                      ? Container(
                          margin: EdgeInsets.all(
                            ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s8,
                            ),
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.errorColor,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.error_outline,
                            color: Colors.white,
                            size: ResponsiveUtils.getResponsiveIconSize(
                              context,
                              16,
                            ),
                          ),
                        )
                      : IconButton(
                          icon: Icon(
                            obscureText
                                ? Icons.visibility
                                : Icons.visibility_off,
                            color: AppTheme.textFieldBorderColor,
                            size: ResponsiveUtils.getResponsiveIconSize(
                              context,
                              20,
                            ),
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
                  decoration: BoxDecoration(color: AppTheme.formCardBackground),
                  child: Text(
                    label,
                    style:
                        AppTextStyles.bodySmall(
                          color: hasError
                              ? AppTheme.errorColor
                              : AppTheme.textFieldHeaderColor,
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
          if (errorText != null) ...[
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s4,
              ),
            ),
            Text(
              errorText,
              style: AppTextStyles.bodySmall(color: AppTheme.errorColor)
                  .copyWith(
                    fontSize: ResponsiveUtils.getResponsiveFontSize(
                      context,
                      12,
                    ),
                  ),
            ),
          ],
        ],
      ),
    );
  }

  /// Check onboarding status to determine if user step is already done
  Future<void> _checkOnboardingStatus() async {
    try {
      // === CHECKING ONBOARDING STATUS ===');

      final serverManager = ServerManager();
      final baseUrl = serverManager.getApiBaseUrl();
      final onboardingUrl = '$baseUrl/api/onboarding';

      // 🔍 Making onboarding status request to: $onboardingUrl');

      final response = await http
          .get(
            Uri.parse(onboardingUrl),
            headers: {'accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));

      // 🔍 Onboarding status response: ${response.statusCode}');
      // 🔍 Onboarding status response body: ${response.body}');

      if (response.statusCode == 200) {
        try {
          final List<dynamic> onboardingData = jsonDecode(response.body);

          // Find the user step in the response
          final userStep = onboardingData.firstWhere(
            (step) => step['step'] == 'user',
            orElse: () => null,
          );

          if (userStep != null) {
            final isUserStepDone = userStep['done'] == true;
            // 🔍 User step status: done = $isUserStepDone');

            if (isUserStepDone) {
              if (mounted) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                );
              }
            }
          } else {
            // ❌ User step not found in onboarding response');
          }
        } catch (e) {
          // ❌ Error parsing onboarding response: $e');
        }
      } else {
        if (response.statusCode == 404) {
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const LoginScreen()),
            );
          }
        } else {}
      }
    } catch (e) {
      // 💥 Error during onboarding status check: $e');
    }
  }
}

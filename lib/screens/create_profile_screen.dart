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
      backgroundColor: AppTheme.backgroundWhite,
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
                    'Create User\nProfile',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.h2(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        AppTextStyles.h2().fontSize ?? 36,
                      ),
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    ),
                  ),

                  // Form fields
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        _buildTextField(
                          controller: _usernameController,
                          label: 'Username',
                          hintText: 'Username',
                          prefixIcon: Icons.alternate_email,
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
                          hintText: 'Display Name',
                          prefixIcon: Icons.home,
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

                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s48,
                    ),
                  ),

                  // Create Profile Button
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final bool isMobile = ResponsiveUtils.isMobile(context);
                      final double buttonWidth = isMobile
                          ? MediaQuery.of(context).size.width * 0.6
                          : MediaQuery.of(context).size.width * 0.42;
                      final double borderRadius =
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s12,
                          );

                      return Center(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: buttonWidth),
                          child: Container(
                            width: double.infinity,
                            height: ResponsiveUtils.getResponsiveButtonHeight(
                              context,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.splashButtonBackgroundColor,
                              borderRadius: BorderRadius.circular(borderRadius),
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
                              borderRadius: BorderRadius.circular(borderRadius),
                              child: InkWell(
                                onTap: viewModel.isLoading ? null : _createProfile,
                                borderRadius: BorderRadius.circular(borderRadius),
                                child: Center(
                                  child: viewModel.isLoading
                                      ? SizedBox(
                                          width: ResponsiveUtils.getResponsiveIconSize(
                                            context,
                                            AppSpacing.s20,
                                          ),
                                          height: ResponsiveUtils.getResponsiveIconSize(
                                            context,
                                            AppSpacing.s20,
                                          ),
                                          child: CircularProgressIndicator(
                                            strokeWidth:
                                                ResponsiveUtils.isMobile(context)
                                                    ? 2
                                                    : 3,
                                            valueColor: AlwaysStoppedAnimation<Color>(
                                              AppTheme.textWhite,
                                            ),
                                          ),
                                        )
                                      : Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              Icons.arrow_forward,
                                              color: AppTheme.textWhite,
                                              size: ResponsiveUtils.getResponsiveIconSize(
                                                context,
                                                AppSpacing.s20,
                                              ),
                                            ),
                                            SizedBox(
                                              width: ResponsiveUtils.getResponsiveSpacing(
                                                context,
                                                AppSpacing.s8,
                                              ),
                                            ),
                                            Text(
                                              'Create Profile',
                                              style: AppTextStyles.button(
                                                color: AppTheme.textWhite,
                                              ).copyWith(
                                                fontSize: ResponsiveUtils.getResponsiveFontSize(
                                                  context,
                                                  AppTextStyles.button().fontSize ?? 16,
                                                ),
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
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
      AppSpacing.s4,
    );
    final dotSpacing = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s8,
    );
    final dotWidth = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s24,
    );

    final activeDotWidth = ResponsiveUtils.getResponsiveSpacing(
      context,
      AppSpacing.s12,
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: dotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorUnhighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: activeDotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorHighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: dotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorUnhighlighted,
            borderRadius: BorderRadius.circular(dotSize / 2),
          ),
        ),
        SizedBox(width: dotSpacing),
        Container(
          width: dotWidth,
          height: dotSize,
          decoration: BoxDecoration(
            color: AppTheme.progressIndicatorUnhighlighted,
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
    IconData? prefixIcon,
    bool hasError = false,
    bool isEnabled = true,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.createProfileInputBgColor,
        borderRadius: BorderRadius.circular(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
        ),
      ),
      child: TextFormField(
        controller: controller,
        enabled: isEnabled,
        validator: validator,
        style: AppTextStyles.body(
          color: AppTheme.createProfileTitleColor,
        ).copyWith(
          fontSize: ResponsiveUtils.getResponsiveFontSize(
            context,
            AppTextStyles.body().fontSize ?? 16,
          ),
          fontWeight: FontWeight.bold,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: AppTextStyles.body(
            color: AppTheme.createProfileHintColor,
          ).copyWith(
            fontSize: ResponsiveUtils.getResponsiveFontSize(
              context,
              AppTextStyles.body().fontSize ?? 16,
            ),
          ),
          prefixIcon: prefixIcon != null
              ? Icon(
                  prefixIcon,
                  color: AppTheme.createProfileIconColor,
                  size: ResponsiveUtils.getResponsiveIconSize(
                    context,
                    AppSpacing.s20,
                  ),
                )
              : null,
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
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
            ),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: AppTheme.createProfileInputBgColor,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppTheme.createProfileInputBgColor,
            borderRadius: BorderRadius.circular(
              ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
            ),
          ),
          child: TextFormField(
            controller: controller,
            enabled: isEnabled,
            obscureText: obscureText,
            onChanged: onChanged,
            style: AppTextStyles.body(
              color: AppTheme.createProfileTitleColor,
            ).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(
                context,
                AppTextStyles.body().fontSize ?? 16,
              ),
              fontWeight: FontWeight.bold,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: AppTextStyles.body(
                color: AppTheme.createProfileHintColor,
              ).copyWith(
                fontSize: ResponsiveUtils.getResponsiveFontSize(
                  context,
                  AppTextStyles.body().fontSize ?? 16,
                ),
              ),
              prefixIcon: Icon(
                Icons.lock,
                color: AppTheme.createProfileIconColor,
                size: ResponsiveUtils.getResponsiveIconSize(
                  context,
                  AppSpacing.s20,
                ),
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  obscureText ? Icons.visibility : Icons.visibility_off,
                  color: AppTheme.createProfileIconColor,
                  size: ResponsiveUtils.getResponsiveIconSize(
                    context,
                    AppSpacing.s20,
                  ),
                ),
                onPressed: onToggleVisibility,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s8,
                  ),
                ),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s8,
                  ),
                ),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s8,
                  ),
                ),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: AppTheme.createProfileInputBgColor,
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
            style: AppTextStyles.bodySmall(
              color: AppTheme.createProfileErrorTextColor,
            ).copyWith(
              fontSize: ResponsiveUtils.getResponsiveFontSize(
                context,
                12,
              ),
            ),
          ),
        ],
      ],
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

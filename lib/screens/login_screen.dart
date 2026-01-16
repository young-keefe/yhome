import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:young_home/screens/new_dashboard_screen.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/login_viewmodel.dart';
import '../widgets/forgot_password_dialog.dart';
import 'server_discovery_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _hasUsernameError = false;
  bool _hasPasswordError = false;
  String _errorMessage = '';
  late SharedPreferences prefs;

  @override
  void initState() {
    super.initState();
    // Set status bar style
    AppTheme.updateStatusBarStyle();

    // Add listeners to clear errors when user starts typing
    _usernameController.addListener(_clearErrors);
    _passwordController.addListener(_clearErrors);

    // Initialize login flow after the build is complete
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeLoginFlow();
    });
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _clearErrors() {
    if (_errorMessage.isNotEmpty || _hasUsernameError || _hasPasswordError) {
      setState(() {
        _errorMessage = '';
        _hasUsernameError = false;
        _hasPasswordError = false;
      });
    }
  }

  void _initializeLoginFlow() async {
    final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);
    prefs = await SharedPreferences.getInstance();
    // First get providers
    final providersSuccess = await loginViewModel.getProviders();
    if (!providersSuccess) {
      if (mounted) {
        setState(() {
          _errorMessage =
              loginViewModel.errorMessage ??
              'Failed to get authentication providers';
        });
      }
      return;
    }

    // Then initialize login flow
    final flowSuccess = await loginViewModel.initializeLoginFlow();
    if (!flowSuccess) {
      if (mounted) {
        setState(() {
          _errorMessage =
              loginViewModel.errorMessage ?? 'Failed to initialize login flow';
        });
      }
    }
  }

  void _login() async {
    // Reset error states
    setState(() {
      _hasUsernameError = false;
      _hasPasswordError = false;
      _errorMessage = '';
    });

    // Validate individual fields
    bool hasErrors = false;

    if (_usernameController.text.isEmpty) {
      setState(() {
        _hasUsernameError = true;
        hasErrors = true;
      });
    }

    if (_passwordController.text.isEmpty) {
      setState(() {
        _hasPasswordError = true;
        hasErrors = true;
      });
    }

    if (hasErrors) {
      setState(() {
        _errorMessage = 'Please fill in all required fields';
      });
      return;
    }

    // Use LoginViewModel to perform login
    final loginViewModel = Provider.of<LoginViewModel>(context, listen: false);

    // Check if login flow is initialized
    if (loginViewModel.flowId == null) {
      setState(() {
        _errorMessage = 'Login flow not initialized. Please try again.';
      });
      return;
    }

    final success = await loginViewModel.login(
      username: _usernameController.text,
      password: _passwordController.text,
    );

    if (success) {
      // Navigate to DashboardScreen on success
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => NewDashboardScreen()),
        );
      }
    } else {
      // Show error message from LoginViewModel
      if (loginViewModel.errorMessage != null && mounted) {
        setState(() {
          _errorMessage = loginViewModel.errorMessage!;
        });
      }
    }
  }

  void _showForgotPasswordDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return const ForgotPasswordDialog();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Consumer<LoginViewModel>(
          builder: (context, loginViewModel, child) {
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

                  // Login Title
                  Text(
                    'Login',
                    style: AppTextStyles.h2(
                      color: AppTheme.createProfileTitleColor,
                    ).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        AppTextStyles.h2().fontSize ?? 32,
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

                  // Login Form
                  Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        // Error Message
                        if (_errorMessage.isNotEmpty) ...[
                          Container(
                            padding: EdgeInsets.all(
                              ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s12,
                              ),
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.createProfileErrorTextColor
                                  .withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s8,
                                ),
                              ),
                              border: Border.all(
                                color: AppTheme.createProfileErrorTextColor
                                    .withValues(
                                  alpha: 0.3,
                                ),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  color: AppTheme.createProfileErrorTextColor,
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
                                Expanded(
                                  child: Text(
                                    _errorMessage,
                                    style: AppTextStyles.bodySmall(
                                      color: AppTheme.createProfileErrorTextColor,
                                    ).copyWith(
                                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                                        context,
                                        AppTextStyles.bodySmall().fontSize ?? 14,
                                      ),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s16,
                            ),
                          ),
                        ],

                        // Username Field
                        _buildTextField(
                          controller: _usernameController,
                          label: 'Username',
                          hintText: 'Username',
                          hasError: _hasUsernameError,
                          isEnabled: !loginViewModel.isLoading,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Please enter a username';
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

                        // Password Field
                        _buildPasswordField(
                            controller: _passwordController,
                            label: 'Password',
                            hintText: 'Password',
                            obscureText: _obscurePassword,
                            hasError: _hasPasswordError,
                            isEnabled: !loginViewModel.isLoading,
                            onToggleVisibility: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter a password';
                              }
                              return null;
                            },
                          ),

                          SizedBox(
                            height: ResponsiveUtils.getResponsiveSpacing(
                              context,
                              AppSpacing.s12,
                            ),
                          ),

                        // Forgot Password Link
                        Align(
                          alignment: Alignment.centerLeft,
                          child: GestureDetector(
                            onTap: _showForgotPasswordDialog,
                            child: Text(
                              'Forgot Password?',
                              style: AppTextStyles.bodySmall(
                                color: AppTheme.createProfileIconColor,
                              ).copyWith(
                                fontSize: ResponsiveUtils.getResponsiveFontSize(
                                  context,
                                  AppTextStyles.bodySmall().fontSize ?? 14,
                                ),
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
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

                  // Login Button
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final bool isMobile =
                          ResponsiveUtils.isMobile(context);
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
                                onTap: loginViewModel.isLoading ? null : _login,
                                borderRadius: BorderRadius.circular(borderRadius),
                                child: Center(
                                  child: loginViewModel.isLoading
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
                                              'Login',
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
                      AppSpacing.s16,
                    ),
                  ),

                  // Change Instance Button
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final bool isMobile =
                          ResponsiveUtils.isMobile(context);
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
                                onTap: () {
                                  Navigator.pushReplacement(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          ServerDiscoveryScreen(prefs: prefs),
                                    ),
                                  );
                                },
                                borderRadius: BorderRadius.circular(borderRadius),
                                child: Center(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SvgPicture.asset(
                                        'assets/images/server_icon.svg',
                                        width: ResponsiveUtils.getResponsiveIconSize(
                                          context,
                                          AppSpacing.s20,
                                        ),
                                        height: ResponsiveUtils.getResponsiveIconSize(
                                          context,
                                          AppSpacing.s20,
                                        ),
                                        colorFilter: ColorFilter.mode(
                                          AppTheme.textWhite,
                                          BlendMode.srcIn,
                                        ),
                                      ),
                                      SizedBox(
                                        width: ResponsiveUtils.getResponsiveSpacing(
                                          context,
                                          AppSpacing.s8,
                                        ),
                                      ),
                                      Text(
                                        'Change Instance',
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

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    required bool hasError,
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
          prefixIcon: Icon(
            Icons.alternate_email,
            color: AppTheme.createProfileIconColor,
            size: ResponsiveUtils.getResponsiveIconSize(
              context,
              AppSpacing.s20,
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
          suffixIcon: hasError
              ? Container(
                  margin: EdgeInsets.all(
                    ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s8,
                    ),
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.createProfileErrorTextColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.error_outline,
                    color: AppTheme.textWhite,
                    size: ResponsiveUtils.getResponsiveIconSize(
                      context,
                      AppSpacing.s16,
                    ),
                  ),
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    required bool obscureText,
    required bool hasError,
    required VoidCallback onToggleVisibility,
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
        obscureText: obscureText,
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
          prefixIcon: Icon(
            Icons.lock,
            color: AppTheme.createProfileIconColor,
            size: ResponsiveUtils.getResponsiveIconSize(
              context,
              AppSpacing.s20,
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
                    color: AppTheme.createProfileErrorTextColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.error_outline,
                    color: AppTheme.textWhite,
                    size: ResponsiveUtils.getResponsiveIconSize(
                      context,
                      AppSpacing.s16,
                    ),
                  ),
                )
              : IconButton(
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
}

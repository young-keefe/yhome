import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:young_home/screens/dashboard_screen.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/login_viewmodel.dart';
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
          MaterialPageRoute(builder: (context) => DashboardScreen()),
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
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: AppTheme.discoveryPopupBackground,
          child: Container(
            margin: EdgeInsets.symmetric(
              horizontal: MediaQuery.of(context).size.width * 0.05,
            ),
            padding: EdgeInsets.all(MediaQuery.of(context).size.height * 0.024),
            decoration: BoxDecoration(
              color: AppTheme.discoveryPopupBackground,
              borderRadius: BorderRadius.circular(
                MediaQuery.of(context).size.height * 0.02,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Forgot your password?',
                  style: TextStyle(
                    fontSize: MediaQuery.of(context).size.height * 0.02,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textColor,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: MediaQuery.of(context).size.height * 0.02),
                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: MediaQuery.of(context).size.height * 0.016,
                      color: AppTheme.textColor,
                    ),
                    children: [
                      const TextSpan(text: 'Please contact\n'),
                      TextSpan(
                        text: '000-000-0000',
                        style: TextStyle(
                          color: AppTheme.popupButtonColor,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      const TextSpan(text: '\nor\n'),
                      TextSpan(
                        text: 'email@email.com',
                        style: TextStyle(
                          color: AppTheme.popupButtonColor,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      const TextSpan(text: '\nfor assistance'),
                    ],
                  ),
                ),
                SizedBox(height: MediaQuery.of(context).size.height * 0.024),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: Text(
                    'Close',
                    style: TextStyle(
                      fontSize: MediaQuery.of(context).size.height * 0.016,
                      color: AppTheme.popupButtonColor,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundColor,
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
                    style:
                        AppTextStyles.h2(
                          color: AppTheme.onboardingTitleColor,
                        ).copyWith(
                          fontSize: ResponsiveUtils.getResponsiveFontSize(
                            context,
                            32,
                          ),
                        ),
                  ),

                  SizedBox(
                    height: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s32,
                    ),
                  ),

                  // Login Form Card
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
                                color: AppTheme.errorColor.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(
                                  ResponsiveUtils.getResponsiveSpacing(
                                    context,
                                    AppSpacing.s8,
                                  ),
                                ),
                                border: Border.all(
                                  color: AppTheme.errorColor.withValues(
                                    alpha: 0.3,
                                  ),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.error_outline,
                                    color: AppTheme.errorColor,
                                    size: ResponsiveUtils.getResponsiveIconSize(
                                      context,
                                      20,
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
                                      style:
                                          AppTextStyles.bodySmall(
                                            color: AppTheme.errorColor,
                                          ).copyWith(
                                            fontSize:
                                                ResponsiveUtils.getResponsiveFontSize(
                                                  context,
                                                  14,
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
                              AppSpacing.s24,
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
                                style:
                                    AppTextStyles.bodySmall(
                                      color: AppTheme.textColor,
                                    ).copyWith(
                                      fontSize:
                                          ResponsiveUtils.getResponsiveFontSize(
                                            context,
                                            14,
                                          ),
                                      decoration: TextDecoration.underline,
                                    ),
                              ),
                            ),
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

                  // Login Button
                  Container(
                    width: ResponsiveUtils.isMobile(context)
                        ? MediaQuery.of(context).size.width *
                              0.6 // 60% width for mobile
                        : MediaQuery.of(context).size.width *
                              0.4, // 40% width for tablet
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
                        onTap: loginViewModel.isLoading ? null : _login,
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s12,
                          ),
                        ),
                        child: Center(
                          child: loginViewModel.isLoading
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
                                            20,
                                          ),
                                    ),
                                    SizedBox(
                                      width:
                                          ResponsiveUtils.getResponsiveSpacing(
                                            context,
                                            AppSpacing.s8,
                                          ),
                                    ),
                                    Text(
                                      'Login',
                                      style:
                                          AppTextStyles.button(
                                            color:
                                                AppTheme.welcomeStartButtonText,
                                          ).copyWith(
                                            fontSize:
                                                ResponsiveUtils.getResponsiveFontSize(
                                                  context,
                                                  16,
                                                ),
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
                      AppSpacing.s16,
                    ),
                  ),

                  // Change Instance Button
                  Container(
                    width: ResponsiveUtils.isMobile(context)
                        ? MediaQuery.of(context).size.width *
                              0.6 // 60% width for mobile
                        : MediaQuery.of(context).size.width *
                              0.4, // 40% width for tablet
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
                        onTap: () {
                          Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  ServerDiscoveryScreen(prefs: prefs),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(
                          ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s12,
                          ),
                        ),
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SvgPicture.asset(
                                'assets/images/server_icon.svg',
                                width: ResponsiveUtils.getResponsiveIconSize(
                                  context,
                                  20,
                                ),
                                height: ResponsiveUtils.getResponsiveIconSize(
                                  context,
                                  20,
                                ),
                                colorFilter: ColorFilter.mode(
                                  AppTheme.welcomeStartButtonText,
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
                                style:
                                    AppTextStyles.button(
                                      color: AppTheme.welcomeStartButtonText,
                                    ).copyWith(
                                      fontSize:
                                          ResponsiveUtils.getResponsiveFontSize(
                                            context,
                                            16,
                                          ),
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

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hintText,
    required bool hasError,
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
                  color: hasError
                      ? AppTheme.errorColor
                      : AppTheme.textFieldBorderColor,
                  width: hasError ? 2 : 1,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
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
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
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
                  : null,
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
      padding: EdgeInsets.only(
        top: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
      ),
      child: Stack(
        children: [
          TextFormField(
            controller: controller,
            enabled: isEnabled,
            obscureText: obscureText,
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
                  color: hasError
                      ? AppTheme.errorColor
                      : AppTheme.textFieldBorderColor,
                  width: hasError ? 2 : 1,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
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
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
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
                        obscureText ? Icons.visibility : Icons.visibility_off,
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
    );
  }
}

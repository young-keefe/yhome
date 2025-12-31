import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../viewmodels/create_profile_viewmodel.dart';
import '../theme/app_theme.dart';
import 'detected_devices_screen.dart';

class CreateProfileScreen extends StatelessWidget {
  const CreateProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CreateProfileViewModel(),
      child: const _CreateProfileScreenContent(),
    );
  }
}

class _CreateProfileScreenContent extends StatelessWidget {
  const _CreateProfileScreenContent();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              const SizedBox(height: 40),
              
              // Page indicator dots
              _buildPageIndicator(),
              
              const SizedBox(height: 40),
              
              // Title
              const Text(
                'Create User Profile',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              
              const SizedBox(height: 30),
              
              // Form container
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundGray,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.shadowColor,
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Consumer<CreateProfileViewModel>(
                    builder: (context, viewModel, child) {
                      return SingleChildScrollView(
                        child: Column(
                          children: [
                            // Error message
                            if (viewModel.errorMessage != null) ...[
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                margin: const EdgeInsets.only(bottom: 20),
                                decoration: BoxDecoration(
                                  color: Colors.red.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                                ),
                                child: Text(
                                  viewModel.errorMessage!,
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                            
                            // Username field
                            _buildInputField(
                              label: 'Username:',
                              controller: TextEditingController(text: viewModel.username),
                              onChanged: viewModel.setUsername,
                              errorBorder: viewModel.errorMessage != null && 
                                  viewModel.errorMessage!.contains('Username'),
                            ),
                            
                            const SizedBox(height: 16),
                            
                            // Password field
                            _buildPasswordField(
                              label: 'Pass:',
                              controller: TextEditingController(text: viewModel.password),
                              onChanged: viewModel.setPassword,
                              isVisible: viewModel.isPasswordVisible,
                              onToggleVisibility: viewModel.togglePasswordVisibility,
                              errorBorder: viewModel.errorMessage != null && 
                                  (viewModel.errorMessage!.contains('Password') || 
                                   viewModel.errorMessage!.contains('match')),
                            ),
                            
                            const SizedBox(height: 16),
                            
                            // Confirm Password field
                            _buildPasswordField(
                              label: 'Confirm Pass:',
                              controller: TextEditingController(text: viewModel.confirmPassword),
                              onChanged: viewModel.setConfirmPassword,
                              isVisible: viewModel.isConfirmPasswordVisible,
                              onToggleVisibility: viewModel.toggleConfirmPasswordVisibility,
                              errorBorder: viewModel.errorMessage != null && 
                                  (viewModel.errorMessage!.contains('Password') || 
                                   viewModel.errorMessage!.contains('match')),
                            ),
                            
                            const SizedBox(height: 16),
                            
                            // Display Name field
                            _buildInputField(
                              label: 'Display Name:',
                              controller: TextEditingController(text: viewModel.displayName),
                              onChanged: viewModel.setDisplayName,
                              errorBorder: viewModel.errorMessage != null && 
                                  viewModel.errorMessage!.contains('Display name'),
                            ),
                            
                            const SizedBox(height: 30),
                            
                            // Create Profile button
                            Container(
                              width: double.infinity,
                              height: 50,
                              decoration: BoxDecoration(
                                color: AppTheme.primaryGray,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.shadowColor,
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTap: viewModel.isLoading ? null : () async {
                                    // Always navigate to DetectedDevicesScreen regardless of validation
                                    if (context.mounted) {
                                      Navigator.pushReplacement(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) => const DetectedDevicesScreen(),
                                        ),
                                      );
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(12),
                                  child: Center(
                                    child: viewModel.isLoading
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(
                                                AppTheme.textWhite,
                                              ),
                                            ),
                                          )
                                        : const Text(
                                            'Create Profile',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.textWhite,
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ),
                            
                            const SizedBox(height: 20),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPageIndicator() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: AppTheme.secondaryLightGray,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 8,
          height: 8,
          decoration: const BoxDecoration(
            color: AppTheme.primaryGray,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: AppTheme.secondaryLightGray,
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }

  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required Function(String) onChanged,
    bool errorBorder = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: errorBorder ? Colors.red : AppTheme.secondaryLightGray,
              width: errorBorder ? 2 : 1,
            ),
          ),
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            decoration: const InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField({
    required String label,
    required TextEditingController controller,
    required Function(String) onChanged,
    required bool isVisible,
    required VoidCallback onToggleVisibility,
    bool errorBorder = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: errorBorder ? Colors.red : AppTheme.secondaryLightGray,
              width: errorBorder ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  obscureText: !isVisible,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(horizontal: 16),
                  ),
                ),
              ),
              GestureDetector(
                onTap: onToggleVisibility,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  child: Icon(
                    isVisible ? Icons.visibility_off : Icons.visibility,
                    color: AppTheme.textSecondary,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

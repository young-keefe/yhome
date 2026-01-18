import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../viewmodels/user_creation_success_viewmodel.dart';
import '../theme/app_theme.dart';
import 'people_screen.dart';
import '../widgets/bottom_navigation_widget.dart';

class UserCreationSuccessScreen extends StatelessWidget {
  const UserCreationSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => UserCreationSuccessViewModel(),
      child: const _UserCreationSuccessScreenContent(),
    );
  }
}

class _UserCreationSuccessScreenContent extends StatelessWidget {
  const _UserCreationSuccessScreenContent();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Stack(
          children: [
            // Background Devices Screen
            _buildBackgroundDevicesScreen(context),
            
            // Success Popup
            Consumer<UserCreationSuccessViewModel>(
              builder: (context, viewModel, child) {
                if (!viewModel.isVisible) {
                  return const SizedBox.shrink();
                }
                return _buildSuccessPopup(context, viewModel);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBackgroundDevicesScreen(BuildContext context) {
    return Column(
      children: [
        // Header
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              const Text(
                'Devices',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.createProfileTitleColor,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(8),
                child: const Icon(
                  Icons.add,
                  color: AppTheme.createProfileIconColor,
                  size: 24,
                ),
              ),
            ],
          ),
        ),
        
        // Device Cards
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                _buildDeviceCard('Bedroom', Icons.bed),
                const SizedBox(height: 12),
                _buildDeviceCard('Kitchen', Icons.restaurant),
                const SizedBox(height: 12),
                _buildDeviceCard('Garage', Icons.directions_car),
                const SizedBox(height: 12),
                _buildDeviceCard('Name', Icons.person, subtitle: 'Doey Doe'),
              ],
            ),
          ),
        ),
        
        // Media Player
        _buildMediaPlayer(context),
        
        // Bottom Navigation
        const BottomNavigationWidget(currentIndex: 1),
      ],
    );
  }

  Widget _buildDeviceCard(String name, IconData icon, {String? subtitle}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.serverCardBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: AppTheme.createProfileIconColor,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.createProfileTitleColor,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.createProfileHintColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_rounded,
            color: AppTheme.createProfileIconColor,
            size: 16,
          ),
        ],
      ),
    );
  }

  Widget _buildMediaPlayer(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.serverCardBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppTheme.createProfileInputBgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.image,
                  color: AppTheme.textWhite,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'RANDOM MEDIA TITLES...',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.createProfileTitleColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    child: const Icon(
                      Icons.skip_previous,
                      color: AppTheme.createProfileIconColor,
                      size: 20,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    child: const Icon(
                      Icons.pause,
                      color: AppTheme.createProfileIconColor,
                      size: 20,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    child: const Icon(
                      Icons.skip_next,
                      color: AppTheme.createProfileIconColor,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppTheme.splashButtonBackgroundColor,
              inactiveTrackColor:
                  AppTheme.createProfileHintColor.withValues(alpha: 0.3),
              thumbColor: AppTheme.splashButtonBackgroundColor,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
              trackHeight: 3,
            ),
            child: const Slider(
              value: 0.3,
              onChanged: null,
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildSuccessPopup(BuildContext context, UserCreationSuccessViewModel viewModel) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      color: Colors.black.withOpacity(0.3), // Semi-transparent overlay
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          height: screenHeight * 0.4,
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            border: Border.all(
              color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Column(
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.createProfileHintColor.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Success',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.createProfileTitleColor,
                ),
                textAlign: TextAlign.center,
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    viewModel.hidePopup();
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const PeopleScreen(),
                      ),
                      (route) => false,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.splashButtonBackgroundColor,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Finish',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textWhite,
                    ),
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

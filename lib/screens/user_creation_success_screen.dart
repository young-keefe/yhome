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
                  color: AppTheme.textPrimary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(8),
                child: const Icon(
                  Icons.add,
                  color: AppTheme.textPrimary,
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
        const BottomNavigationWidget(currentIndex: 4),
      ],
    );
  }

  Widget _buildDeviceCard(String name, IconData icon, {String? subtitle}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.backgroundGray,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: AppTheme.textPrimary,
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
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_rounded,
            color: AppTheme.textSecondary,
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
        color: AppTheme.backgroundGray,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppTheme.primaryGray,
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
                    color: AppTheme.textPrimary,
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
                      color: AppTheme.textPrimary,
                      size: 20,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    child: const Icon(
                      Icons.pause,
                      color: AppTheme.textPrimary,
                      size: 20,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(6),
                    child: const Icon(
                      Icons.skip_next,
                      color: AppTheme.textPrimary,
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
              activeTrackColor: AppTheme.primaryGray,
              inactiveTrackColor: AppTheme.secondaryLightGray,
              thumbColor: AppTheme.textWhite,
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
    return Container(
      color: Colors.black.withOpacity(0.3), // Semi-transparent overlay
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 40, vertical: 100),
          decoration: BoxDecoration(
            color: AppTheme.backgroundGray,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Icon(
                        Icons.remove,
                        color: AppTheme.textPrimary,
                        size: 20,
                      ),
                    ),
                    const Spacer(),
                    const SizedBox(width: 20), // Balance the minimize button
                  ],
                ),
              ),
              
              // Success Message
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Success',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              
              const SizedBox(height: 30),
              
              // Finish Button
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GestureDetector(
                  onTap: () {
                    // Navigate to People screen with updated users
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const PeopleScreen(),
                      ),
                      (route) => false,
                    );
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundWhite,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Finish',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

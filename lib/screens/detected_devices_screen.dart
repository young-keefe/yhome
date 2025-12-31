import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../viewmodels/detected_devices_viewmodel.dart';
import '../theme/app_theme.dart';

class DetectedDevicesScreen extends StatelessWidget {
  const DetectedDevicesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => DetectedDevicesViewModel(),
      child: const _DetectedDevicesScreenContent(),
    );
  }
}

class _DetectedDevicesScreenContent extends StatelessWidget {
  const _DetectedDevicesScreenContent();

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
                'Detected Devices',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimary,
                ),
              ),
              
              const SizedBox(height: 30),
              
              // Device grid
              Expanded(
                child: Consumer<DetectedDevicesViewModel>(
                  builder: (context, viewModel, child) {
                    if (viewModel.isLoading) {
                      return const Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppTheme.primaryGray,
                          ),
                        ),
                      );
                    }
                    
                    if (viewModel.errorMessage != null) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 64,
                              color: Colors.red,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              viewModel.errorMessage!,
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.red,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      );
                    }
                    
                    return _buildDeviceGrid(viewModel.devices);
                  },
                ),
              ),
              
              const SizedBox(height: 30),
              
              // Finish button
              Consumer<DetectedDevicesViewModel>(
                builder: (context, viewModel, child) {
                  return Container(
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
                          final success = await viewModel.finishSetup();
                          if (success && context.mounted) {
                            // Navigate back to main screen or show success message
                            Navigator.of(context).popUntil((route) => route.isFirst);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Setup completed successfully!'),
                                duration: Duration(seconds: 3),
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
                                  'Finish',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.textWhite,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  );
                },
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
      ],
    );
  }

  Widget _buildDeviceGrid(List<DetectedDevice> devices) {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.0,
      ),
      itemCount: devices.length,
      itemBuilder: (context, index) {
        final device = devices[index];
        return _buildDeviceCard(device);
      },
    );
  }

  Widget _buildDeviceCard(DetectedDevice device) {
    return Consumer<DetectedDevicesViewModel>(
      builder: (context, viewModel, child) {
        return Container(
          decoration: BoxDecoration(
            color: AppTheme.backgroundGray,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: device.isConnected 
                  ? AppTheme.primaryGray 
                  : AppTheme.secondaryLightGray,
              width: device.isConnected ? 2 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.shadowColor,
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => viewModel.toggleDeviceConnection(device.id),
              borderRadius: BorderRadius.circular(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Device icon
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: device.isConnected 
                          ? AppTheme.primaryGray 
                          : AppTheme.secondaryLightGray,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _getDeviceIcon(device.type),
                      color: device.isConnected 
                          ? AppTheme.textWhite 
                          : AppTheme.textSecondary,
                      size: 20,
                    ),
                  ),
                  
                  const SizedBox(height: 8),
                  
                  // Device name
                  Text(
                    device.name,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: device.isConnected 
                          ? AppTheme.textPrimary 
                          : AppTheme.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  
                  const SizedBox(height: 4),
                  
                  // Connection status
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: device.isConnected 
                          ? Colors.green.withValues(alpha: 0.2)
                          : Colors.grey.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      device.isConnected ? 'Connected' : 'Available',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                        color: device.isConnected 
                            ? Colors.green 
                            : Colors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  IconData _getDeviceIcon(String type) {
    switch (type.toLowerCase()) {
      case 'light':
        return Icons.lightbulb_outline;
      case 'switch':
        return Icons.toggle_on_outlined;
      case 'sensor':
        return Icons.sensors_outlined;
      case 'camera':
        return Icons.videocam_outlined;
      case 'thermostat':
        return Icons.thermostat_outlined;
      default:
        return Icons.device_hub_outlined;
    }
  }
}

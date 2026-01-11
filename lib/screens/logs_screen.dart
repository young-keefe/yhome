import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../viewmodels/logs_viewmodel.dart';
import '../theme/app_theme.dart';
import '../widgets/bottom_navigation_widget.dart';

class LogsScreen extends StatelessWidget {
  const LogsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => LogsViewModel(),
      child: const _LogsScreenContent(),
    );
  }
}

class _LogsScreenContent extends StatelessWidget {
  const _LogsScreenContent();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Header Section
            _buildHeader(context),
            
            const SizedBox(height: 20),
            
            // Main Content Area
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Consumer<LogsViewModel>(
                  builder: (context, viewModel, child) {
                    return Column(
                      children: [
                        // Logs List
                        _buildLogsList(viewModel),
                        const SizedBox(height: 20),
                      ],
                    );
                  },
                ),
              ),
            ),
            
            // Media Player
            _buildMediaPlayer(context),
            
            // Bottom Navigation
            const BottomNavigationWidget(currentIndex: 3),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          const Text(
            'Logs',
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
              Icons.filter_list,
              color: AppTheme.textPrimary,
              size: 24,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogsList(LogsViewModel viewModel) {
    return Column(
      children: [
        // Filter Options
        _buildFilterOptions(viewModel),
        
        const SizedBox(height: 16),
        
        // Logs List
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: viewModel.filteredLogs.length,
          itemBuilder: (context, index) {
            final log = viewModel.filteredLogs[index];
            return _buildLogItem(log);
          },
        ),
      ],
    );
  }

  Widget _buildFilterOptions(LogsViewModel viewModel) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.backgroundGray,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildFilterChip('All', viewModel.selectedFilter == 'All', () {
              viewModel.setFilter('All');
            }),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildFilterChip('Errors', viewModel.selectedFilter == 'Errors', () {
              viewModel.setFilter('Errors');
            }),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildFilterChip('Warnings', viewModel.selectedFilter == 'Warnings', () {
              viewModel.setFilter('Warnings');
            }),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _buildFilterChip('Info', viewModel.selectedFilter == 'Info', () {
              viewModel.setFilter('Info');
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryGray : AppTheme.backgroundWhite,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: isSelected ? AppTheme.textWhite : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildLogItem(LogItem log) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.backgroundGray,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildLogTypeIcon(log.type),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  log.message,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Text(
                log.time,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
          if (log.details != null) ...[
            const SizedBox(height: 8),
            Text(
              log.details!,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLogTypeIcon(String type) {
    IconData icon;
    Color color;
    
    switch (type.toLowerCase()) {
      case 'error':
        icon = Icons.error;
        color = Colors.red;
        break;
      case 'warning':
        icon = Icons.warning;
        color = Colors.orange;
        break;
      case 'info':
        icon = Icons.info;
        color = Colors.blue;
        break;
      default:
        icon = Icons.info;
        color = AppTheme.textSecondary;
    }
    
    return Icon(
      icon,
      size: 16,
      color: color,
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
                  Icons.music_note,
                  color: AppTheme.textWhite,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Now Playing',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const Text(
                      'Song Title - Artist',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.play_arrow,
                color: AppTheme.textPrimary,
                size: 24,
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
}

// Log Item Model
class LogItem {
  final String type;
  final String message;
  final String time;
  final String? details;

  LogItem({
    required this.type,
    required this.message,
    required this.time,
    this.details,
  });
}

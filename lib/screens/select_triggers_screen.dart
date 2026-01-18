import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../viewmodels/select_triggers_viewmodel.dart';
import '../viewmodels/automate_viewmodel.dart';
import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import 'schedule_trigger_screen.dart';
import 'select_devices_screen.dart';

class TriggerItem {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  bool isSelected;

  TriggerItem({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    this.isSelected = false,
  });
}

class SelectTriggersScreen extends StatelessWidget {
  final bool isAutomationFlow;
  final bool isEditMode;
  final String? editAutomationId;
  final String? initialAutomationName;
  final AutomateViewModel? automateViewModel; // Pass from parent

  const SelectTriggersScreen({
    super.key,
    this.isAutomationFlow = false,
    this.isEditMode = false,
    this.editAutomationId,
    this.initialAutomationName,
    this.automateViewModel,
  });

  @override
  Widget build(BuildContext context) {
    // Use AutomateViewModel from widget parameter or try to get from context
    AutomateViewModel? automateViewModel = this.automateViewModel;
    if (automateViewModel == null) {
      try {
        automateViewModel = Provider.of<AutomateViewModel>(context, listen: false);
      } catch (e) {
        // Not available
      }
    }
    
    return ChangeNotifierProvider(
      create: (context) => SelectTriggersViewModel(
        isEditMode: isEditMode,
        editAutomationId: editAutomationId,
        automateViewModel: automateViewModel,
      ),
      child: automateViewModel != null
          ? ChangeNotifierProvider.value(
              value: automateViewModel,
              child: _SelectTriggersScreenContent(
                isAutomationFlow: isAutomationFlow,
                isEditMode: isEditMode,
                editAutomationId: editAutomationId,
                initialAutomationName: initialAutomationName,
                automateViewModel: automateViewModel,
              ),
            )
          : _SelectTriggersScreenContent(
              isAutomationFlow: isAutomationFlow,
              isEditMode: isEditMode,
              editAutomationId: editAutomationId,
              initialAutomationName: initialAutomationName,
              automateViewModel: null,
      ),
    );
  }
}

class _SelectTriggersScreenContent extends StatefulWidget {
  final bool isAutomationFlow;
  final bool isEditMode;
  final String? editAutomationId;
  final String? initialAutomationName;
  final AutomateViewModel? automateViewModel;

  const _SelectTriggersScreenContent({
    required this.isAutomationFlow,
    required this.isEditMode,
    this.editAutomationId,
    this.initialAutomationName,
    this.automateViewModel,
  });

  @override
  State<_SelectTriggersScreenContent> createState() =>
      _SelectTriggersScreenContentState();
}

class _SelectTriggersScreenContentState
    extends State<_SelectTriggersScreenContent> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.updateStatusBarStyle();
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    const isDarkMode = false;

    return Scaffold(
      backgroundColor: AppTheme.backgroundWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            _buildHeader(context, screenWidth, isDarkMode),

            SizedBox(height: screenHeight * 0.02),

            // Subtitle
            Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
              child: Text(
                'Selecting more than 1 trigger means ALL selected conditions must be true.',
                style: AppTextStyles.bodySmall(
                  color: AppTheme.createProfileHintColor,
                ),
                textAlign: TextAlign.center,
              ),
            ),

            SizedBox(height: screenHeight * 0.03),

            // Trigger List
            Expanded(
              child: _buildTriggerList(
                context,
                screenHeight,
                screenWidth,
                isDarkMode,
              ),
            ),

            // Bottom Navigation
            _buildBottomNavigation(
              context,
              screenWidth,
              screenHeight,
              isDarkMode,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, double screenWidth, bool isDarkMode) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
        vertical: AppSpacing.s16,
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(
              Icons.close,
              color: AppTheme.createProfileTitleColor,
              size: screenWidth * 0.06,
            ),
          ),
          Expanded(
            child: Text(
              'Select Trigger(s)',
              textAlign: TextAlign.center,
              style: AppTextStyles.h4(
                color: AppTheme.createProfileTitleColor,
              ),
            ),
          ),
          SizedBox(width: screenWidth * 0.06), // Balance the close button
        ],
      ),
    );
  }

  Widget _buildTriggerList(
    BuildContext context,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Consumer<SelectTriggersViewModel>(
      builder: (context, viewModel, child) {
        return Container(
          margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            border: Border.all(
              color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
              width: 1,
            ),
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(screenWidth * 0.03),
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: viewModel.triggers.length,
              itemBuilder: (context, index) {
                final trigger = viewModel.triggers[index];
                return _buildTriggerItem(
                  context,
                  trigger,
                  viewModel,
                  screenHeight,
                  screenWidth,
                  isDarkMode,
                  index < viewModel.triggers.length - 1,
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildTriggerItem(
    BuildContext context,
    TriggerItem trigger,
    SelectTriggersViewModel viewModel,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
    bool showDivider,
  ) {
    return Column(
      children: [
        GestureDetector(
          onTap: () => viewModel.toggleTriggerSelection(trigger.id),
          child: Container(
            padding: EdgeInsets.symmetric(
              vertical: screenHeight * 0.02,
              horizontal: screenWidth * 0.04,
            ),
            child: Row(
              children: [
                // Checkbox
                Container(
                  width: screenWidth * 0.06,
                  height: screenWidth * 0.06,
                  decoration: BoxDecoration(
                    color: trigger.isSelected
                        ? AppTheme.splashButtonBackgroundColor
                        : Colors.transparent,
                    border: Border.all(
                      color: trigger.isSelected
                          ? AppTheme.splashButtonBackgroundColor
                          : AppTheme.createProfileHintColor,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(screenWidth * 0.01),
                  ),
                  child: trigger.isSelected
                      ? Icon(
                          Icons.check,
                          color: AppTheme.textWhite,
                          size: screenWidth * 0.04,
                        )
                      : null,
                ),
                SizedBox(width: screenWidth * 0.04),
                // Trigger Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trigger.name,
                        style: AppTextStyles.body(
                          color: AppTheme.createProfileTitleColor,
                        ).copyWith(fontWeight: FontWeight.w500),
                      ),
                      SizedBox(height: screenHeight * 0.005),
                      Text(
                        trigger.description,
                        style: AppTextStyles.bodySmall(
                          color: AppTheme.createProfileHintColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Container(
            height: 1,
            margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.04),
            color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
          ),
      ],
    );
  }

  Widget _buildBottomNavigation(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    final buttonHeight = ResponsiveUtils.getResponsiveButtonHeight(context);
    return Consumer<SelectTriggersViewModel>(
      builder: (context, viewModel, child) {
        return Container(
          padding: EdgeInsets.all(screenWidth * 0.05),
          decoration: BoxDecoration(
            color: AppTheme.backgroundWhite,
            border: Border(
              top: BorderSide(
                color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
          ),
          child: widget.isAutomationFlow
              ? Row(
                  children: [
                    // Back Button
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          height: buttonHeight,
                          decoration: BoxDecoration(
                            color: AppTheme.splashButtonBackgroundColor,
                            borderRadius: BorderRadius.circular(screenWidth * 0.03),
                            boxShadow: const [
                              BoxShadow(
                                color: AppTheme.shadowColor,
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.arrow_back,
                                color: AppTheme.textWhite,
                                size: screenWidth * 0.05,
                              ),
                              SizedBox(width: screenWidth * 0.02),
                              Text(
                                'Back',
                                style: AppTextStyles.body(
                                  color: AppTheme.textWhite,
                                ).copyWith(fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: screenWidth * 0.03),
                    // Next Button
                    Expanded(
          child: GestureDetector(
            onTap: () {
              if (viewModel.selectedTriggers.isNotEmpty) {
                // Navigate based on selected triggers
                final selectedTriggerIds = viewModel.selectedTriggers.map((t) => t.id).toList();
                            
                            // Use AutomateViewModel from widget parameter
                            final automateViewModel = widget.automateViewModel;
                
                // If Schedule is selected (or both), go to Schedule Trigger screen first
                if (selectedTriggerIds.contains('schedule')) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ScheduleTriggerScreen(
                        selectedTriggers: viewModel.selectedTriggers,
                        isEditMode: widget.isEditMode,
                        editAutomationId: widget.editAutomationId,
                        initialAutomationName: widget.initialAutomationName,
                                    automateViewModel: automateViewModel,
                      ),
                    ),
                  );
                } 
                // If only Device is selected, go to Device Triggers screen
                else if (selectedTriggerIds.contains('device')) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SelectDevicesScreen(
                        isAutomationFlow: true,
                        titleOverride: 'Device Trigger(s)',
                        subtitleOverride: 'Select devices to check the condition of',
                        isEditMode: widget.isEditMode,
                        editAutomationId: widget.editAutomationId,
                        initialAutomationName: widget.initialAutomationName,
                                    automateViewModel: automateViewModel,
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        child: Container(
                          height: buttonHeight,
                          decoration: BoxDecoration(
                            color: AppTheme.splashButtonBackgroundColor,
                            borderRadius: BorderRadius.circular(screenWidth * 0.03),
                            boxShadow: const [
                              BoxShadow(
                                color: AppTheme.shadowColor,
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Next',
                                style: AppTextStyles.body(
                                  color: AppTheme.textWhite,
                                ).copyWith(fontWeight: FontWeight.bold),
                              ),
                              SizedBox(width: screenWidth * 0.02),
                              Icon(
                                Icons.arrow_forward_rounded,
                                color: AppTheme.textWhite,
                                size: screenWidth * 0.05,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : GestureDetector(
                  onTap: () {
                    if (viewModel.selectedTriggers.isNotEmpty) {
                      // Navigate based on selected triggers
                      final selectedTriggerIds = viewModel.selectedTriggers.map((t) => t.id).toList();
                      
                      // Use AutomateViewModel from widget parameter
                      final automateViewModel = widget.automateViewModel;
                      
                      // If Schedule is selected (or both), go to Schedule Trigger screen first
                      if (selectedTriggerIds.contains('schedule')) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ScheduleTriggerScreen(
                              selectedTriggers: viewModel.selectedTriggers,
                              isEditMode: widget.isEditMode,
                              editAutomationId: widget.editAutomationId,
                              initialAutomationName: widget.initialAutomationName,
                              automateViewModel: automateViewModel,
                            ),
                          ),
                        );
                      } 
                      // If only Device is selected, go to Device Triggers screen
                      else if (selectedTriggerIds.contains('device')) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => SelectDevicesScreen(
                              isAutomationFlow: true,
                              titleOverride: 'Device Trigger(s)',
                              subtitleOverride: 'Select devices to check the condition of',
                              isEditMode: widget.isEditMode,
                              editAutomationId: widget.editAutomationId,
                              initialAutomationName: widget.initialAutomationName,
                              automateViewModel: automateViewModel,
                      ),
                    ),
                  );
                }
              }
            },
            child: Container(
              width: double.infinity,
                    height: buttonHeight,
              decoration: BoxDecoration(
                color: AppTheme.splashButtonBackgroundColor,
                borderRadius: BorderRadius.circular(screenWidth * 0.03),
                boxShadow: const [
                  BoxShadow(
                    color: AppTheme.shadowColor,
                    blurRadius: 8,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Next',
                    style: AppTextStyles.body(
                      color: AppTheme.textWhite,
                    ).copyWith(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(width: screenWidth * 0.02),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: AppTheme.textWhite,
                    size: screenWidth * 0.05,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

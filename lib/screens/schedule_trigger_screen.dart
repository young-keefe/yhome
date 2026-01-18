import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/automate_viewmodel.dart';
import '../viewmodels/schedule_trigger_viewmodel.dart';
import 'actions_screen.dart';
import 'select_devices_screen.dart';
import 'select_triggers_screen.dart';

class ScheduleTriggerScreen extends StatelessWidget {
  final List<TriggerItem> selectedTriggers;
  final bool isEditMode;
  final String? editAutomationId;
  final String? initialAutomationName;
  final AutomateViewModel? automateViewModel; // Pass from parent

  const ScheduleTriggerScreen({
    super.key,
    required this.selectedTriggers,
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
        automateViewModel = Provider.of<AutomateViewModel>(
          context,
          listen: false,
        );
      } catch (e) {
        // Not available
      }
    }

    return ChangeNotifierProvider(
      create: (context) => ScheduleTriggerViewModel(
        isEditMode: isEditMode,
        editAutomationId: editAutomationId,
        automateViewModel: automateViewModel,
      ),
      child: automateViewModel != null
          ? ChangeNotifierProvider.value(
              value: automateViewModel,
      child: _ScheduleTriggerScreenContent(
        selectedTriggers: selectedTriggers,
        isEditMode: isEditMode,
        editAutomationId: editAutomationId,
        initialAutomationName: initialAutomationName,
                automateViewModel: automateViewModel,
              ),
            )
          : _ScheduleTriggerScreenContent(
              selectedTriggers: selectedTriggers,
              isEditMode: isEditMode,
              editAutomationId: editAutomationId,
              initialAutomationName: initialAutomationName,
              automateViewModel: null,
      ),
    );
  }
}

class _ScheduleTriggerScreenContent extends StatefulWidget {
  final List<TriggerItem> selectedTriggers;
  final bool isEditMode;
  final String? editAutomationId;
  final String? initialAutomationName;
  final AutomateViewModel? automateViewModel;

  const _ScheduleTriggerScreenContent({
    required this.selectedTriggers,
    required this.isEditMode,
    this.editAutomationId,
    this.initialAutomationName,
    this.automateViewModel,
  });

  @override
  State<_ScheduleTriggerScreenContent> createState() =>
      _ScheduleTriggerScreenContentState();
}

class _ScheduleTriggerScreenContentState
    extends State<_ScheduleTriggerScreenContent> {
  int _repeatEveryValue = 1;
  String _repeatEveryUnit = 'Week';
  TimeOfDay _selectedTime = const TimeOfDay(hour: 7, minute: 0);
  bool _isAm = true;
  String _endsOption = 'Never';
  DateTime _endsOnDate = DateTime.now().add(const Duration(days: 365));
  int _endsAfterOccurrences = 10;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.updateStatusBarStyle();

      // Load pre-filled data from automation if in edit mode
      if (widget.isEditMode && widget.editAutomationId != null) {
        _loadAutomationScheduleData();
      }
    });
  }

  /// Load schedule trigger data from automation config
  Future<void> _loadAutomationScheduleData() async {
    try {
      final automateViewModel = Provider.of<AutomateViewModel>(
        context,
        listen: false,
      );

      final result = await automateViewModel.getAutomationFromServer(
        widget.editAutomationId!,
      );
      if (result == null || result.containsKey('error')) {
        return;
      }

      // Support both 'trigger' (singular) and 'triggers' (plural) for backward compatibility
      final triggers =
          result['triggers'] as List<dynamic>? ??
          result['trigger'] as List<dynamic>? ??
          [];

      // Find time/time_pattern triggers
      for (var trigger in triggers) {
        if (trigger is Map<String, dynamic>) {
          // Support both 'platform' (old) and 'trigger' (new) format
          final platform =
              trigger['platform']?.toString() ?? trigger['trigger']?.toString();

          if (platform == 'time' || platform == 'time_pattern') {
            // Parse time trigger
            if (platform == 'time') {
              final at = trigger['at']?.toString();
              if (at != null) {
                // Parse time (format: "HH:MM:SS" or "HH:MM")
                final timeParts = at.split(':');
                if (timeParts.length >= 2) {
                  final hour = int.tryParse(timeParts[0]) ?? 7;
                  final minute = int.tryParse(timeParts[1]) ?? 0;

                  setState(() {
                    // TimeOfDay expects 24-hour format (0-23), so use hour directly
                    _selectedTime = TimeOfDay(hour: hour, minute: minute);
                    _isAm = hour < 12; // Set AM/PM for display purposes
                  });
                }
              }

              // Parse days of week if available
              final weekdays = trigger['weekday'] as List<dynamic>?;
              if (weekdays != null && weekdays.isNotEmpty) {
                final viewModel = Provider.of<ScheduleTriggerViewModel>(
                  context,
                  listen: false,
                );
                // Clear existing days first
                for (var day in List<String>.from(viewModel.selectedDays)) {
                  viewModel.toggleDay(day); // Toggle to remove
                }
                // Map Home Assistant weekday format (lowercase abbreviations) to our two-letter codes
                final dayMap = {
                  'mon': 'Mo',
                  'tue': 'Tu',
                  'wed': 'We',
                  'thu': 'Th',
                  'fri': 'Fr',
                  'sat': 'Sa',
                  'sun': 'Su',
                };
                for (var day in weekdays) {
                  final dayStr = day.toString().toLowerCase();
                  if (dayMap.containsKey(dayStr)) {
                    final dayCode = dayMap[dayStr]!;
                    if (!viewModel.selectedDays.contains(dayCode)) {
                      viewModel.toggleDay(dayCode);
                    }
                  }
                }
              }
            }
          }
        }
      }
    } catch (e) {
      // Error loading automation schedule data
    }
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

            // Content Card
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
                child: Consumer<ScheduleTriggerViewModel>(
                  builder: (context, viewModel, child) {
                    return Container(
                      padding: EdgeInsets.all(screenWidth * 0.05),
                      decoration: BoxDecoration(
                        color: AppTheme.createProfileInputBgColor,
                        borderRadius: BorderRadius.circular(screenWidth * 0.04),
                        border: Border.all(
                          color: AppTheme.createProfileHintColor.withValues(
                            alpha: 0.3,
                          ),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Repeat every
                          _buildRepeatEverySection(
                            context,
                            screenHeight,
                            screenWidth,
                            isDarkMode,
                          ),
                          // Repeat on - always show week days
                          SizedBox(height: screenHeight * 0.03),
                          _buildRepeatOnSection(
                            context,
                            viewModel,
                            screenHeight,
                            screenWidth,
                            isDarkMode,
                          ),
                          SizedBox(height: screenHeight * 0.03),
                          // At time
                          _buildTimeSection(
                            context,
                            viewModel,
                            screenHeight,
                            screenWidth,
                            isDarkMode,
                          ),
                          SizedBox(height: screenHeight * 0.03),
                          // Ends
                          _buildEndsSection(
                            context,
                            viewModel,
                            screenHeight,
                            screenWidth,
                            isDarkMode,
                          ),
                        ],
                      ),
                    );
                  },
                ),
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

  Widget _buildHeader(
    BuildContext context,
    double screenWidth,
    bool isDarkMode,
  ) {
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
              'Schedule Trigger',
              textAlign: TextAlign.center,
              style: AppTextStyles.h4(color: AppTheme.createProfileTitleColor),
            ),
          ),
          SizedBox(width: screenWidth * 0.06),
        ],
      ),
    );
  }

  Widget _buildRepeatEverySection(
    BuildContext context,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // Number input with arrows
        Text(
          'Repeat every',
          style: AppTextStyles.body(
            color: AppTheme.createProfileTitleColor,
          ).copyWith(fontWeight: FontWeight.w500),
        ),
            SizedBox(width: screenWidth * 0.02),
            Container(
              width: screenWidth * 0.2,
              padding: EdgeInsets.symmetric(
                horizontal: screenWidth * 0.03,
                vertical: screenHeight * 0.01,
              ),
              decoration: BoxDecoration(
                color: AppTheme.createProfileInputBgColor,
                border: Border.all(
                  color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                  width: 1,
                ),
                borderRadius: BorderRadius.circular(screenWidth * 0.02),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$_repeatEveryValue',
                    style: AppTextStyles.body(
                      color: AppTheme.createProfileTitleColor,
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            if (_repeatEveryValue > 1) {
                              _repeatEveryValue--;
                            }
                          });
                        },
                        child: Icon(
                          Icons.keyboard_arrow_up,
                          size: screenWidth * 0.04,
                          color: AppTheme.createProfileIconColor,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _repeatEveryValue++;
                          });
                        },
                        child: Icon(
                          Icons.keyboard_arrow_down,
                          size: screenWidth * 0.04,
                          color: AppTheme.createProfileIconColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(width: screenWidth * 0.01),
            // Week label (fixed, no dropdown)
            Expanded(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenHeight * 0.015,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.createProfileInputBgColor,
                  border: Border.all(
                    color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(screenWidth * 0.02),
                ),
                child: Text(
                  'Week${_repeatEveryValue > 1 ? 's' : ''}',
                      style: AppTextStyles.body(
                        color: AppTheme.createProfileTitleColor,
                      ),
                    ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRepeatOnSection(
    BuildContext context,
    ScheduleTriggerViewModel viewModel,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    // Always show days of the week
    // Use unique two-letter codes to avoid duplicates (S for Sunday/Saturday, T for Tuesday/Thursday)
    final dayData = [
      {'code': 'Su', 'display': 'S'}, // Sunday
      {'code': 'Mo', 'display': 'M'}, // Monday
      {'code': 'Tu', 'display': 'T'}, // Tuesday
      {'code': 'We', 'display': 'W'}, // Wednesday
      {'code': 'Th', 'display': 'T'}, // Thursday
      {'code': 'Fr', 'display': 'F'}, // Friday
      {'code': 'Sa', 'display': 'S'}, // Saturday
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Repeat on',
          style: AppTextStyles.body(
            color: AppTheme.createProfileTitleColor,
          ).copyWith(fontWeight: FontWeight.w500),
        ),
        SizedBox(height: screenHeight * 0.01),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: dayData.map((dayInfo) {
            final dayCode = dayInfo['code'] as String;
            final dayDisplay = dayInfo['display'] as String;
            final isSelected = viewModel.selectedDays.contains(dayCode);
            return GestureDetector(
              onTap: () => viewModel.toggleDay(dayCode),
              child: Container(
                width: screenWidth * 0.1,
                height: screenWidth * 0.1,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.splashButtonBackgroundColor
                      : AppTheme.createProfileInputBgColor,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    dayDisplay,
                    style: AppTextStyles.body(
                      color: isSelected
                          ? AppTheme.textWhite
                          : AppTheme.createProfileTitleColor,
                    ).copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildTimeSection(
    BuildContext context,
    ScheduleTriggerViewModel viewModel,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    // Convert 24-hour format to 12-hour format for display
    // 0 -> 12 (midnight), 1-11 -> 1-11, 12 -> 12 (noon), 13-23 -> 1-11
    final hour24 = _selectedTime.hour;
    final hour = hour24 == 0
        ? 12 // Midnight (00:xx) -> 12:xx AM
        : (hour24 > 12
              ? hour24 -
                    12 // 13-23 -> 1-11 PM
              : hour24); // 1-12 -> 1-12 (1-11 AM, 12 noon)
    final minute = _selectedTime.minute;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'At',
          style: AppTextStyles.body(
            color: AppTheme.createProfileTitleColor,
          ).copyWith(fontWeight: FontWeight.w500),
        ),
        SizedBox(height: screenHeight * 0.01),
        // Time display with AM/PM on the right
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Hour - light grey box
            GestureDetector(
              onTap: () async {
                final time = await showTimePicker(
                  context: context,
                  initialTime: _selectedTime,
                );
                if (time != null) {
                  setState(() {
                    _selectedTime = time;
                    // Update AM/PM based on 24-hour format
                    // 0-11 = AM, 12-23 = PM
                    _isAm = time.hour < 12;
                    // Also update view model's AM/PM state
                    final viewModel = Provider.of<ScheduleTriggerViewModel>(
                      context,
                      listen: false,
                    );
                    viewModel.setAmPm(_isAm);
                  });
                }
              },
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenHeight * 0.02,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.createProfileInputBgColor,
                  borderRadius: BorderRadius.circular(screenWidth * 0.02),
                ),
                child: Text(
                  hour.toString().padLeft(2, '0'),
                  style:
                      AppTextStyles.body(
                        color: AppTheme.createProfileTitleColor,
                  ).copyWith(
                        fontSize: ResponsiveUtils.getResponsiveFontSize(
                          context,
                          20,
                        ),
                        fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: screenWidth * 0.015),
              child: Text(
                ':',
                style: AppTextStyles.body(
                  color: AppTheme.createProfileTitleColor,
                )
                    .copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(
                        context,
                        20,
                      ),
                      fontWeight: FontWeight.w600,
                ),
              ),
            ),
            // Minute - light grey box
            GestureDetector(
              onTap: () async {
                final time = await showTimePicker(
                  context: context,
                  initialTime: _selectedTime,
                );
                if (time != null) {
                  setState(() {
                    _selectedTime = time;
                    // Update AM/PM based on 24-hour format
                    // 0-11 = AM, 12-23 = PM
                    _isAm = time.hour < 12;
                    // Also update view model's AM/PM state
                    final viewModel = Provider.of<ScheduleTriggerViewModel>(
                      context,
                      listen: false,
                    );
                    viewModel.setAmPm(_isAm);
                  });
                }
              },
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenHeight * 0.02,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.createProfileInputBgColor,
                  borderRadius: BorderRadius.circular(screenWidth * 0.02),
                ),
                child: Text(
                  minute.toString().padLeft(2, '0'),
                  style:
                      AppTextStyles.body(
                    color: AppTheme.createProfileTitleColor,
                  ).copyWith(
                        fontSize: ResponsiveUtils.getResponsiveFontSize(
                          context,
                          20,
                  ),
                        fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ),
            SizedBox(width: screenWidth * 0.02),
            // AM/PM buttons - vertical stack on the right
            Column(
              mainAxisSize: MainAxisSize.min,
          children: [
                // AM button
                GestureDetector(
                onTap: () {
                  setState(() {
                    _isAm = true;
                    viewModel.setAmPm(true);
                  });
                },
                child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: screenWidth * 0.02,
                      vertical: screenHeight * 0.008,
                    ),
                  decoration: BoxDecoration(
                    color: _isAm
                          ? AppTheme.splashButtonBackgroundColor
                          : AppTheme.createProfileInputBgColor,
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(screenWidth * 0.02),
                        topRight: Radius.circular(screenWidth * 0.02),
                  ),
                      border: Border.all(
                        color: AppTheme.createProfileHintColor.withValues(
                          alpha: 0.3,
                        ),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      'AM',
                      style:
                          AppTextStyles.body(
                        color: _isAm
                                ? AppTheme.textWhite
                                : AppTheme.createProfileTitleColor,
                          ).copyWith(
                            fontWeight: FontWeight.w500,
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              12,
                    ),
                  ),
                ),
              ),
                ), // PM button
                GestureDetector(
                onTap: () {
                  setState(() {
                    _isAm = false;
                    viewModel.setAmPm(false);
                  });
                },
                child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: screenWidth * 0.02,
                      vertical: screenHeight * 0.008,
                    ),
                  decoration: BoxDecoration(
                    color: !_isAm
                          ? AppTheme.splashButtonBackgroundColor
                          : AppTheme.createProfileInputBgColor,
                      borderRadius: BorderRadius.only(
                        bottomLeft: Radius.circular(screenWidth * 0.02),
                        bottomRight: Radius.circular(screenWidth * 0.02),
                  ),
                      border: Border.all(
                        color: AppTheme.createProfileHintColor.withValues(
                          alpha: 0.3,
                        ),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      'PM',
                      style:
                          AppTextStyles.body(
                        color: !_isAm
                                ? AppTheme.textWhite
                                : AppTheme.createProfileTitleColor,
                          ).copyWith(
                            fontWeight: FontWeight.w500,
                            fontSize: ResponsiveUtils.getResponsiveFontSize(
                              context,
                              12,
                    ),
                  ),
                ),
              ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEndsSection(
    BuildContext context,
    ScheduleTriggerViewModel viewModel,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ends',
          style: AppTextStyles.body(
            color: AppTheme.createProfileTitleColor,
          ).copyWith(fontWeight: FontWeight.w500),
        ),
        SizedBox(height: screenHeight * 0.01),
        // Never option
        Row(
          children: [
            GestureDetector(
              onTap: () {
                setState(() {
                  _endsOption = 'Never';
                  viewModel.setEndsType('never');
                });
              },
              child: Container(
                width: screenWidth * 0.05,
                height: screenWidth * 0.05,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _endsOption == 'Never'
                        ? AppTheme.splashButtonBackgroundColor
                        : AppTheme.createProfileHintColor,
                    width: 2,
                  ),
                ),
                child: _endsOption == 'Never'
                    ? Center(
                        child: Container(
                          width: screenWidth * 0.025,
                          height: screenWidth * 0.025,
                          decoration: BoxDecoration(
                            color: AppTheme.splashButtonBackgroundColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
            ),
            SizedBox(width: screenWidth * 0.03),
            Text(
              'Never',
              style: AppTextStyles.body(color: AppTheme.createProfileTitleColor),
            ),
          ],
        ),
        SizedBox(height: screenHeight * 0.015),
        // On option
        Row(
          children: [
            GestureDetector(
              onTap: () {
                setState(() {
                  _endsOption = 'On';
                  viewModel.setEndsType('on');
                });
              },
              child: Container(
                width: screenWidth * 0.05,
                height: screenWidth * 0.05,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _endsOption == 'On'
                        ? AppTheme.splashButtonBackgroundColor
                        : AppTheme.createProfileHintColor,
                    width: 2,
                  ),
                ),
                child: _endsOption == 'On'
                    ? Center(
                        child: Container(
                          width: screenWidth * 0.025,
                          height: screenWidth * 0.025,
                          decoration: BoxDecoration(
                            color: AppTheme.splashButtonBackgroundColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
            ),
            SizedBox(width: screenWidth * 0.03),
            Expanded(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenHeight * 0.015,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.createProfileInputBgColor,
                  border: Border.all(
                    color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(screenWidth * 0.02),
                ),
                child: Text(
                  'Feb 10, 2026',
                  style: AppTextStyles.body(
                    color: _endsOption == 'On'
                        ? AppTheme.createProfileTitleColor
                        : AppTheme.createProfileHintColor,
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: screenHeight * 0.015),
        // After option
        Row(
          children: [
            GestureDetector(
              onTap: () {
                setState(() {
                  _endsOption = 'After';
                  viewModel.setEndsType('after');
                });
              },
              child: Container(
                width: screenWidth * 0.05,
                height: screenWidth * 0.05,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _endsOption == 'After'
                        ? AppTheme.splashButtonBackgroundColor
                        : AppTheme.createProfileHintColor,
                    width: 2,
                  ),
                ),
                child: _endsOption == 'After'
                    ? Center(
                        child: Container(
                          width: screenWidth * 0.025,
                          height: screenWidth * 0.025,
                          decoration: BoxDecoration(
                            color: AppTheme.splashButtonBackgroundColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
            ),
            SizedBox(width: screenWidth * 0.03),
            Expanded(
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04,
                  vertical: screenHeight * 0.015,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.createProfileInputBgColor,
                  border: Border.all(
                    color: AppTheme.createProfileHintColor.withValues(alpha: 0.3),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(screenWidth * 0.02),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '$_endsAfterOccurrences occurrences',
                      style: AppTextStyles.body(
                        color: _endsOption == 'After'
                            ? AppTheme.createProfileTitleColor
                            : AppTheme.createProfileHintColor,
                      ),
                    ),
                    if (_endsOption == 'After')
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                if (_endsAfterOccurrences > 1) {
                                  _endsAfterOccurrences--;
                                }
                              });
                            },
                            child: Icon(
                              Icons.keyboard_arrow_up,
                              size: screenWidth * 0.04,
                              color: AppTheme.createProfileIconColor,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                _endsAfterOccurrences++;
                              });
                            },
                            child: Icon(
                              Icons.keyboard_arrow_down,
                              size: screenWidth * 0.04,
                              color: AppTheme.createProfileIconColor,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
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
      child: Row(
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
                // Check if device trigger is also selected
                final hasDeviceTrigger = widget.selectedTriggers.any(
                  (trigger) => trigger.id == 'device',
                );

                // Use AutomateViewModel from widget parameter
                final automateViewModel = widget.automateViewModel;

                // Store schedule trigger data in AutomateViewModel before navigating
                if (automateViewModel != null) {
                  final viewModel = Provider.of<ScheduleTriggerViewModel>(
                    context,
                    listen: false,
                  );
                  // Filter to only valid two-letter codes (Su, Mo, Tu, We, Th, Fr, Sa)
                  final validDayCodes = {
                    'Su',
                    'Mo',
                    'Tu',
                    'We',
                    'Th',
                    'Fr',
                    'Sa',
                  };
                  final weekdays = viewModel.selectedDays
                      .where((day) => validDayCodes.contains(day))
                      .toList();

                  automateViewModel.setScheduleTriggerData(
                    _selectedTime,
                    _isAm,
                    weekdays,
                  );
                }
                
                if (hasDeviceTrigger) {
                  // Navigate to Device Triggers screen
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SelectDevicesScreen(
                        isAutomationFlow: true,
                        titleOverride: 'Device Trigger(s)',
                        subtitleOverride:
                            'Select devices to check the condition of',
                        isEditMode: widget.isEditMode,
                        editAutomationId: widget.editAutomationId,
                        initialAutomationName: widget.initialAutomationName,
                        automateViewModel: automateViewModel,
                      ),
                    ),
                  );
                } else {
                  // Navigate to Actions screen (no device triggers, go directly to actions)
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => ActionsScreen(
                        selectedDevices: [], // No devices selected for triggers
                        isEditMode: widget.isEditMode,
                        editAutomationId: widget.editAutomationId,
                        initialAutomationName: widget.initialAutomationName,
                        automateViewModel: automateViewModel,
                      ),
                    ),
                  );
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
      ),
    );
  }
}

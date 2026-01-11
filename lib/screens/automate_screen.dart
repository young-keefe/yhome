import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../models/automation.dart';
import '../models/scene.dart';
import '../theme/app_theme.dart';
import '../utils/app_constants.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/automate_viewmodel.dart';
import '../widgets/bottom_navigation_widget.dart';
import 'select_devices_screen.dart';
import 'select_triggers_screen.dart';
import 'schedule_trigger_screen.dart';

class AutomateScreen extends StatelessWidget {
  const AutomateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => AutomateViewModel(),
      child: const _AutomateScreenContent(),
    );
  }
}

class _AutomateScreenContent extends StatefulWidget {
  const _AutomateScreenContent();

  @override
  State<_AutomateScreenContent> createState() => _AutomateScreenContentState();
}

class _AutomateScreenContentState extends State<_AutomateScreenContent> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Listen to search controller changes
    _searchController.addListener(_onSearchChanged);
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTheme.initializeTheme(context);
      AppTheme.updateStatusBarStyle();
    });
  }

  void _onSearchChanged() {
    setState(() {
      _searchQuery = _searchController.text.trim();
    });
  }

  // Filter scenes by search query (case-insensitive)
  List<Scene> _filterScenes(List<Scene> scenes) {
    if (_searchQuery.isEmpty) {
      return scenes;
    }
    final searchLower = _searchQuery.toLowerCase();
    return scenes.where((scene) {
      final sceneName = scene.name.toLowerCase();
      return sceneName.contains(searchLower);
    }).toList();
  }

  // Filter automations by search query (case-insensitive)
  List<Automation> _filterAutomations(List<Automation> automations) {
    if (_searchQuery.isEmpty) {
      return automations;
    }
    final searchLower = _searchQuery.toLowerCase();
    return automations.where((automation) {
      final automationName = automation.name.toLowerCase();
      return automationName.contains(searchLower);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDarkMode = AppTheme.isDarkMode;

    return Scaffold(
      backgroundColor: AppTheme.automateBackground,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                // Search Bar Section
                _buildSearchBar(context, screenWidth, isDarkMode),

                SizedBox(height: screenHeight * 0.025),

                // Main Content Area
                Expanded(
                  child: Consumer<AutomateViewModel>(
                    builder: (context, viewModel, child) {
                      return RefreshIndicator(
                        onRefresh: () async {
                          await viewModel.refreshAll();
                        },
                        child: SingleChildScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.05,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Scenes Section
                              _buildScenesSection(
                                context,
                                screenHeight,
                                screenWidth,
                                isDarkMode,
                              ),

                              SizedBox(height: screenHeight * 0.03),

                              // Automations Section
                              _buildAutomationsSection(
                                context,
                                screenHeight,
                                screenWidth,
                                isDarkMode,
                              ),

                              SizedBox(
                                height: screenHeight * 0.12,
                              ), // Space for floating button
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // Bottom Navigation
                const BottomNavigationWidget(currentIndex: 2),
              ],
            ),

            // Floating Add Button
            Positioned(
              bottom: screenHeight * 0.12,
              right: screenWidth * 0.05,
              child: _buildFloatingAddButton(
                context,
                screenWidth,
                screenHeight,
                isDarkMode,
              ),
            ),

            // Create New Popup
            Consumer<AutomateViewModel>(
              builder: (context, viewModel, child) {
                if (viewModel.showCreatePopup) {
                  return _buildCreateNewPopup(
                    context,
                    viewModel,
                    screenWidth,
                    screenHeight,
                    isDarkMode,
                  );
                }
                return const SizedBox.shrink();
              },
            ),

            // Details Popup
            Consumer<AutomateViewModel>(
              builder: (context, viewModel, child) {
                if (viewModel.showDetailsPopup) {
                  return _buildDetailsPopup(
                    context,
                    viewModel,
                    screenWidth,
                    screenHeight,
                    isDarkMode,
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar(
    BuildContext context,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: screenWidth * 0.05,
        vertical: AppSpacing.s16,
      ),
      child: Container(
        height: screenWidth * 0.12,
        decoration: BoxDecoration(
          color: AppTheme.automateSearchBarBg,
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
        ),
        child: Row(
          children: [
            SizedBox(width: screenWidth * 0.04),
            SvgPicture.asset(
              isDarkMode
                  ? 'assets/images/search_dark.svg'
                  : 'assets/images/search_light.svg',
              width: screenWidth * 0.05,
              height: screenWidth * 0.05,
              colorFilter: ColorFilter.mode(
                AppTheme.automateTextColor,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(width: screenWidth * 0.03),
            Expanded(
              child: TextField(
                controller: _searchController,
                style: AppTextStyles.body(color: AppTheme.automateTextColor),
                decoration: InputDecoration(
                  hintText: AppConstants.searchPlaceholder,
                  hintStyle: AppTextStyles.body(
                    color: AppTheme.automateTextColor.withOpacity(0.6),
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              ),
            ),
            GestureDetector(
              onDoubleTap: () {
                AppTheme.toggleDarkMode();
                AppTheme.updateStatusBarStyle();
                setState(() {});
              },
              child: SvgPicture.asset(
                isDarkMode
                    ? 'assets/images/search_trail_dark.svg'
                    : 'assets/images/search_trail_light.svg',
                width: screenWidth * 0.05,
                height: screenWidth * 0.05,
                colorFilter: ColorFilter.mode(
                  AppTheme.automateTextColor,
                  BlendMode.srcIn,
                ),
              ),
            ),
            SizedBox(width: screenWidth * 0.04),
          ],
        ),
      ),
    );
  }

  Widget _buildScenesSection(
    BuildContext context,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Consumer<AutomateViewModel>(
      builder: (context, viewModel, child) {
        final filteredScenes = _filterScenes(viewModel.scenes);
        
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onDoubleTap: () {
                AppTheme.toggleDarkMode();
                AppTheme.updateStatusBarStyle();
                setState(() {
                  // Trigger rebuild to reflect theme change
                });
              },
              child: Text(
                AppConstants.scenesSectionTitle,
                style: AppTextStyles.h4(color: AppTheme.automateTextColor),
              ),
            ),
            SizedBox(height: screenHeight * 0.015),
            if (viewModel.scenes.isEmpty)
              _buildEmptyState(
                AppConstants.noScenesMessage,
                screenHeight,
                screenWidth,
                isDarkMode,
              )
            else if (filteredScenes.isEmpty && _searchQuery.isNotEmpty)
              _buildEmptyState(
                'No scenes found matching "$_searchQuery"',
                screenHeight,
                screenWidth,
                isDarkMode,
              )
            else
              _buildScenesGrid(
                context,
                filteredScenes,
                screenHeight,
                screenWidth,
                isDarkMode,
              ),
          ],
        );
      },
    );
  }

  Widget _buildAutomationsSection(
    BuildContext context,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Consumer<AutomateViewModel>(
      builder: (context, viewModel, child) {
        final filteredAutomations = _filterAutomations(viewModel.automations);
        
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppConstants.automationsSectionTitle,
              style: AppTextStyles.h4(color: AppTheme.automateTextColor),
            ),
            SizedBox(height: screenHeight * 0.015),
            if (viewModel.isLoadingAutomations)
              Center(
                child: Padding(
                  padding: EdgeInsets.all(screenHeight * 0.02),
                  child: CircularProgressIndicator(
                    color: AppTheme.automateTextColor,
                  ),
                ),
              )
            else if (viewModel.automationsError != null)
              Center(
                child: Padding(
                  padding: EdgeInsets.all(screenHeight * 0.02),
                  child: Text(
                    viewModel.automationsError!,
                    style: AppTextStyles.body(color: Colors.red),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else if (viewModel.automations.isEmpty)
              _buildEmptyState(
                AppConstants.noAutomationsMessage,
                screenHeight,
                screenWidth,
                isDarkMode,
              )
            else if (filteredAutomations.isEmpty && _searchQuery.isNotEmpty)
              _buildEmptyState(
                'No automations found matching "$_searchQuery"',
                screenHeight,
                screenWidth,
                isDarkMode,
              )
            else
              _buildAutomationsGrid(
                context,
                filteredAutomations,
                screenHeight,
                screenWidth,
                isDarkMode,
              ),
          ],
        );
      },
    );
  }

  Widget _buildScenesGrid(
    BuildContext context,
    List<Scene> scenes,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    final crossAxisCount = 2; // Always 2 columns as per design
    final spacing = screenWidth * 0.03;
    final aspectRatio = 1.2;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: spacing,
        mainAxisSpacing: spacing,
        childAspectRatio: aspectRatio,
      ),
      itemCount: scenes.length,
      itemBuilder: (context, index) {
        return _buildSceneCard(
          context,
          scenes[index],
          screenHeight,
          screenWidth,
          isDarkMode,
        );
      },
    );
  }

  Widget _buildAutomationsGrid(
    BuildContext context,
    List<Automation> automations,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    final crossAxisCount = 2; // Always 2 columns as per design
    final spacing = screenWidth * 0.03;
    final aspectRatio = 1.2;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: spacing,
        mainAxisSpacing: spacing,
        childAspectRatio: aspectRatio,
      ),
      itemCount: automations.length,
      itemBuilder: (context, index) {
        return _buildAutomationCard(
          context,
          automations[index],
          screenHeight,
          screenWidth,
          isDarkMode,
        );
      },
    );
  }

  Widget _buildSceneCard(
    BuildContext context,
    Scene scene,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Consumer<AutomateViewModel>(
      builder: (context, viewModel, child) {
        return GestureDetector(
          onTap: () async {
            // Apply scene on tap
            final sceneId = scene.sceneId;
            String actualSceneId = sceneId;
            if (sceneId.startsWith('scene.')) {
              actualSceneId = sceneId.replaceFirst('scene.', '');
            }
            
            // Show loading indicator
            BuildContext? dialogContext;
            showDialog(
              context: context,
              barrierDismissible: false,
              builder: (ctx) {
                dialogContext = ctx;
                return Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.automateTextColor,
                  ),
                );
              },
            );
            
            // Apply scene
            bool success = false;
            String? errorMessage;
            try {
              final result = await viewModel.activateSceneOnServer(actualSceneId);
              
              if (result != null && !result.containsKey('error')) {
                success = true;
              } else {
                errorMessage = result?['error'] ?? 'Failed to apply scene';
                success = false;
              }
            } catch (e, stackTrace) {
              errorMessage = 'Error applying scene: $e';
              success = false;
            }
            
            // Close loading dialog
            if (dialogContext != null && context.mounted) {
              Navigator.of(dialogContext!, rootNavigator: true).pop();
            }
            
            // Show success or error message
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    success ? 'Scene applied successfully' : (errorMessage ?? 'Failed to apply scene'),
                  ),
                  backgroundColor: success ? Colors.green : Colors.red,
                  duration: Duration(seconds: success ? 2 : 3),
                ),
              );
            }
          },
          onLongPress: () {
            // Open details popup on long press
            viewModel.openDetailsPopup(scene.id, true);
          },
          child: Container(
            decoration: BoxDecoration(
              color: isDarkMode
                  ? AppTheme.darkServerCardBackground
                  : AppTheme.lightListBackgroundColor,
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.all(screenWidth * 0.04),
              child: Row(
                children: [
                  SvgPicture.asset(
                    'assets/images/scene_ph.svg',
                    width: screenWidth * 0.06,
                    height: screenWidth * 0.06,
                    colorFilter: ColorFilter.mode(
                      AppTheme.automateTextColor,
                      BlendMode.srcIn,
                    ),
                  ),
                  SizedBox(width: screenWidth * 0.03),
                  Expanded(
                    child: Text(
                      scene.name.isNotEmpty
                          ? scene.name
                          : AppConstants.namePlaceholder,
                      style: AppTextStyles.body(
                        color: AppTheme.automateTextColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

  Widget _buildAutomationCard(
    BuildContext context,
    Automation automation,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Consumer<AutomateViewModel>(
      builder: (context, viewModel, child) {
        return GestureDetector(
          onTap: () {
            // Single tap does nothing for automation cards
          },
          onLongPress: () {
            // Open details popup on long press
            viewModel.openDetailsPopup(automation.id, false);
          },
          child: Container(
            decoration: BoxDecoration(
              color: isDarkMode
                  ? AppTheme.darkServerCardBackground
                  : AppTheme.lightListBackgroundColor,
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.all(screenWidth * 0.04),
              child: Row(
                children: [
                  SvgPicture.asset(
                    'assets/images/automation_ph.svg',
                    width: screenWidth * 0.06,
                    height: screenWidth * 0.06,
                    colorFilter: ColorFilter.mode(
                      AppTheme.automateTextColor,
                      BlendMode.srcIn,
                    ),
                  ),
                  SizedBox(width: screenWidth * 0.03),
                  Expanded(
                    child: Text(
                      automation.name.isNotEmpty
                          ? automation.name
                          : AppConstants.namePlaceholder,
                      style: AppTextStyles.body(
                        color: AppTheme.automateTextColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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

  Widget _buildEmptyState(
    String message,
    double screenHeight,
    double screenWidth,
    bool isDarkMode,
  ) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(screenHeight * 0.02),
      decoration: BoxDecoration(
        color: isDarkMode
            ? AppTheme.darkServerCardBackground
            : AppTheme.lightListBackgroundColor,
        borderRadius: BorderRadius.circular(screenWidth * 0.03),
      ),
      child: Center(
        child: Text(
          message,
          style: AppTextStyles.body(
            color: AppTheme.automateTextColor.withOpacity(0.6),
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingAddButton(
    BuildContext context,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    // Determine if device is tablet based on screen width
    final isTablet = screenWidth > 600;

    // Responsive sizing: 40% for phone, 25% for tablet
    final buttonWidth = isTablet ? screenWidth * 0.25 : screenWidth * 0.4;
    final buttonHeight = screenHeight * 0.06;

    return Consumer<AutomateViewModel>(
      builder: (context, viewModel, child) {
        return GestureDetector(
          onTap: viewModel.showCreateNewPopup,
          child: Container(
            width: buttonWidth,
            height: buttonHeight,
            decoration: BoxDecoration(
              color: AppTheme.addDeviceBgColor,
              borderRadius: BorderRadius.circular(screenWidth * 0.03),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.add,
                  color: AppTheme.addDeviceTextColor,
                  size: screenWidth * 0.05,
                ),
                SizedBox(width: screenWidth * 0.02),
                Text(
                  AppConstants.add,
                  style: AppTextStyles.body(
                    color: AppTheme.addDeviceTextColor,
                  ).copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCreateNewPopup(
    BuildContext context,
    AutomateViewModel viewModel,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    final buttonSpacing = screenWidth * 0.03;

    return GestureDetector(
      onTap: viewModel.hideCreateNewPopup,
      child: Container(
        color: Colors.black.withOpacity(0.5),
        child: Center(
          child: GestureDetector(
            onTap: () {}, // Prevent closing when tapping inside
            child: Container(
              width: ResponsiveUtils.getResponsiveDialogWidth(context),
              margin: EdgeInsets.symmetric(horizontal: screenWidth * 0.05),
              padding: EdgeInsets.all(screenWidth * 0.05),
              decoration: BoxDecoration(
                color: AppTheme.createPopupBackground,
                borderRadius: BorderRadius.circular(screenWidth * 0.04),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Title Icon
                  SvgPicture.asset(
                    isDarkMode
                        ? 'assets/images/scene_new_dark.svg'
                        : 'assets/images/scene_new_light.svg',
                    width: screenWidth * 0.08,
                    height: screenWidth * 0.08,
                  ),

                  SizedBox(height: screenHeight * 0.02),

                  // Title
                  Text(
                    AppConstants.createNewTitle,
                    style: AppTextStyles.h4(
                      color: AppTheme.createPopupTextColor,
                    ),
                  ),

                  SizedBox(height: screenHeight * 0.01),

                  // Prompt text
                  Text(
                    AppConstants.chooseOnePrompt,
                    style: AppTextStyles.body(
                      color: AppTheme.createPopupTextColor,
                    ),
                  ),

                  SizedBox(height: screenHeight * 0.03),

                  // Buttons - Always side by side
                  Row(
                    children: [
                      Expanded(
                        child: _buildCreateButton(
                          context,
                          viewModel,
                          screenWidth,
                          screenHeight,
                          isDarkMode,
                          AppConstants.sceneOption,
                          'assets/images/scene_ph.svg',
                          () => viewModel.createNewScene(context),
                        ),
                      ),
                      SizedBox(width: buttonSpacing),
                      Expanded(
                        child: _buildCreateButton(
                          context,
                          viewModel,
                          screenWidth,
                          screenHeight,
                          isDarkMode,
                          AppConstants.automationOption,
                          'assets/images/automation_ph.svg',
                          () => viewModel.createNewAutomation(context),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: screenHeight * 0.03),

                  // Cancel Button
                  GestureDetector(
                    onTap: viewModel.hideCreateNewPopup,
                    child: Text(
                      AppConstants.cancel,
                      style: AppTextStyles.body(
                        color: AppTheme.createPopupCancelText,
                      ).copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCreateButton(
    BuildContext context,
    AutomateViewModel viewModel,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
    String label,
    String iconPath,
    VoidCallback onTap,
  ) {
    // Use smaller padding and icon size on smaller screens
    final isSmallScreen = screenWidth < 600;
    final horizontalPadding = isSmallScreen
        ? screenWidth * 0.02
        : screenWidth * 0.04;
    final iconSize = isSmallScreen ? screenWidth * 0.05 : screenWidth * 0.06;
    final spacing = isSmallScreen ? screenWidth * 0.02 : screenWidth * 0.03;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: screenHeight * 0.02,
        ),
        decoration: BoxDecoration(
          color: AppTheme.createPopupButtonBg,
          borderRadius: BorderRadius.circular(screenWidth * 0.03),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(
              iconPath,
              width: iconSize,
              height: iconSize,
              colorFilter: ColorFilter.mode(
                AppTheme.createPopupButtonIcon,
                BlendMode.srcIn,
              ),
            ),
            SizedBox(width: spacing),
            Flexible(
              child: Text(
                label,
                style: AppTextStyles.bodyWithFontSize(
                  fontSize: isSmallScreen ? 14 : 18,
                  color: AppTheme.createPopupButtonText,
                ).copyWith(fontWeight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailsPopup(
    BuildContext context,
    AutomateViewModel viewModel,
    double screenWidth,
    double screenHeight,
    bool isDarkMode,
  ) {
    final isScene = viewModel.isSelectedItemScene;
    final scene = viewModel.getSelectedScene();
    final automation = viewModel.getSelectedAutomation();
    final itemName = isScene 
        ? (scene?.name ?? AppConstants.namePlaceholder)
        : (automation?.name ?? AppConstants.namePlaceholder);

    return _DetailsPopupContent(
      viewModel: viewModel,
      isScene: isScene,
      scene: scene,
      automation: automation,
      itemName: itemName,
      screenWidth: screenWidth,
      screenHeight: screenHeight,
      isDarkMode: isDarkMode,
    );
  }
}

class _DetailsPopupContent extends StatefulWidget {
  final AutomateViewModel viewModel;
  final bool isScene;
  final Scene? scene;
  final Automation? automation;
  final String itemName;
  final double screenWidth;
  final double screenHeight;
  final bool isDarkMode;

  const _DetailsPopupContent({
    required this.viewModel,
    required this.isScene,
    this.scene,
    this.automation,
    required this.itemName,
    required this.screenWidth,
    required this.screenHeight,
    required this.isDarkMode,
  });

  @override
  State<_DetailsPopupContent> createState() => _DetailsPopupContentState();
}

class _DetailsPopupContentState extends State<_DetailsPopupContent> {
  late TextEditingController nameController;
  bool isEditing = false;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.itemName);
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => widget.viewModel.hideDetailsPopup(),
      child: Container(
        color: Colors.black.withOpacity(0.5),
        child: Center(
          child: GestureDetector(
            onTap: () {}, // Prevent closing when tapping inside
            child: Container(
              width: ResponsiveUtils.getResponsiveDialogWidth(context),
              margin: EdgeInsets.symmetric(
                horizontal: widget.screenWidth * 0.05,
              ),
              padding: EdgeInsets.all(widget.screenWidth * 0.05),
              decoration: BoxDecoration(
                color: AppTheme.detailsPopupBackground,
                borderRadius: BorderRadius.circular(widget.screenWidth * 0.04),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header with 3-dot menu
                  Stack(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              widget.isScene
                                  ? 'Scene Details'
                                  : 'Automation Details',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.h4(
                                color: AppTheme.detailsPopupTextColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: PopupMenuButton<String>(
                          icon: Icon(
                            Icons.more_vert,
                            color: AppTheme.detailsPopupTextColor,
                            size: widget.screenWidth * 0.06,
                          ),
                          color: AppTheme.detailsPopupBackground,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              widget.screenWidth * 0.03,
                          ),
                          ),
                          onSelected: (value) async {
                            if (value == 'edit') {
                              try {
                              // Navigate to edit flow
                              if (widget.isScene && widget.scene != null) {
                                  widget.viewModel.hideDetailsPopup();
                                  if (!context.mounted) return;
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => SelectDevicesScreen(
                                      isEditMode: true,
                                      editSceneId: widget.scene!.id,
                                      initialSceneName: widget.scene!.name,
                                      automateViewModel: widget.viewModel,
                                    ),
                                  ),
                                );
                                } else if (!widget.isScene &&
                                    widget.automation != null) {
                                  // Check if automation has a schedule trigger
                                  // If yes, navigate to SelectTriggersScreen (which will open ScheduleTriggerScreen)
                                  // If no, navigate to SelectDevicesScreen for device triggers
                                  final automationData = await widget.viewModel.getAutomationFromServer(widget.automation!.id);
                                  
                                  bool hasScheduleTrigger = false;
                                  
                                  if (automationData != null && !automationData.containsKey('error')) {
                                    final triggers = automationData['triggers'] as List<dynamic>? ?? automationData['trigger'] as List<dynamic>? ?? [];
                                    
                                    for (var trigger in triggers) {
                                      if (trigger is Map<String, dynamic>) {
                                        final platform = trigger['platform']?.toString() ?? trigger['trigger']?.toString();
                                        if (platform == 'time' || platform == 'time_pattern') {
                                          hasScheduleTrigger = true;
                                          break;
                                        }
                                      }
                                    }
                                  }
                                  
                                  // Hide popup before navigation
                                  widget.viewModel.hideDetailsPopup();
                                  
                                  if (!context.mounted) {
                                    return;
                                  }
                                  
                                  if (hasScheduleTrigger) {
                                    // Navigate directly to ScheduleTriggerScreen with pre-filled data
                                    // The ScheduleTriggerScreen will pre-fill the schedule data automatically
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                        builder: (context) => ScheduleTriggerScreen(
                                          selectedTriggers: [
                                            TriggerItem(
                                              id: 'schedule',
                                              name: 'Schedule',
                                              description: 'At a specific time and day in the week',
                                              icon: Icons.access_time,
                                              isSelected: true,
                                            ),
                                          ],
                                      isEditMode: true,
                                      editAutomationId: widget.automation!.id,
                                      initialAutomationName: widget.automation!.name,
                                          automateViewModel: widget.viewModel,
                                        ),
                                      ),
                                    );
                                  } else {
                                    // For automation edit without schedule trigger, start from device triggers (SelectDevicesScreen)
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => SelectDevicesScreen(
                                          isAutomationFlow: true,
                                          titleOverride: 'Device Trigger(s)',
                                          subtitleOverride: 'Select devices to check the condition of',
                                          isEditMode: true,
                                          editAutomationId: widget.automation!.id,
                                          initialAutomationName: widget.automation!.name,
                                          automateViewModel: widget.viewModel,
                                    ),
                                  ),
                                );
                                  }
                                }
                              } catch (e, stackTrace) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Error opening edit screen: $e'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }
                            } else if (value == 'delete') {
                              _showDeleteConfirmationDialog(
                                context,
                                widget.viewModel,
                                widget.isScene,
                                widget.scene?.id,
                                widget.automation?.id,
                                widget.scene?.name ??
                                    widget.automation?.name ??
                                    '',
                              );
                            }
                          },
                          itemBuilder: (context) {
                            final items = <PopupMenuItem<String>>[
                            PopupMenuItem<String>(
                              value: 'edit',
                              child: Text(
                                AppConstants.edit,
                                style: AppTextStyles.body(
                                  color: AppTheme.detailsPopupTextColor,
                                ),
                              ),
                            ),
                            ];

                            items.add(
                            PopupMenuItem<String>(
                              value: 'delete',
                              child: Text(
                                AppConstants.delete,
                                style: AppTextStyles.body(
                                  color: AppTheme.detailsPopupDeleteText,
                                ),
                              ),
                            ),
                            );

                            return items;
                          },
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: widget.screenHeight * 0.03),

                  // Name Input Field
                  Container(
                    padding: EdgeInsets.only(
                      top: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s16,
                      ),
                    ),
                    child: Stack(
                      children: [
                        TextFormField(
                          controller: nameController,
                          enabled: isEditing,
                          style:
                              AppTextStyles.body(
                            color: AppTheme.detailsPopupTextColor,
                          ).copyWith(
                                fontSize: ResponsiveUtils.getResponsiveFontSize(
                                  context,
                                  16,
                                ),
                          ),
                          decoration: InputDecoration(
                            hintText: AppConstants.namePlaceholder,
                            hintStyle:
                                AppTextStyles.body(
                                  color: AppTheme.detailsPopupTextColor
                                      .withOpacity(0.5),
                            ).copyWith(
                                  fontSize:
                                      ResponsiveUtils.getResponsiveFontSize(
                                        context,
                                        16,
                                      ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s8,
                                ),
                              ),
                              borderSide: BorderSide(
                                color: AppTheme.detailsPopupInputBorder,
                                width: 1,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s8,
                                ),
                              ),
                              borderSide: BorderSide(
                                color: AppTheme.detailsPopupInputBorder,
                                width: 1,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                ResponsiveUtils.getResponsiveSpacing(
                                  context,
                                  AppSpacing.s8,
                                ),
                              ),
                              borderSide: BorderSide(
                                color: AppTheme.detailsPopupInputBorder,
                                width: 2,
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
                          ),
                        ),
                        Positioned(
                          left: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            AppSpacing.s6,
                          ),
                          top: ResponsiveUtils.getResponsiveSpacing(
                            context,
                            -AppSpacing.s6,
                          ),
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
                            decoration: BoxDecoration(
                              color: AppTheme.detailsPopupBackground,
                            ),
                            child: Text(
                              'Name',
                              style:
                                  AppTextStyles.bodySmall(
                                color: AppTheme.detailsPopupTextColor,
                              ).copyWith(
                                    fontSize:
                                        ResponsiveUtils.getResponsiveFontSize(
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
                  ),

                  SizedBox(height: widget.screenHeight * 0.04),

                  // Exit Button
                  GestureDetector(
                    onTap: () async {
                      if (isEditing && nameController.text.isNotEmpty) {
                        // Show loading
                        if (context.mounted) {
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (context) => Center(
                              child: CircularProgressIndicator(
                                color: AppTheme.automateTextColor,
                              ),
                            ),
                          );
                        }

                        try {
                          // Update name using backend API
                          if (widget.isScene && widget.scene != null) {
                            // Get current scene data and update name
                            final sceneData = await widget.viewModel
                                .getSceneFromServer(widget.scene!.id);
                            if (sceneData != null &&
                                !sceneData.containsKey('error')) {
                              final entities =
                                  sceneData['entities']
                                      as Map<String, dynamic>? ??
                                  {};
                              final result = await widget.viewModel
                                  .updateSceneOnServer(
                                widget.scene!.id,
                                nameController.text,
                                entities,
                                icon: sceneData['icon']?.toString(),
                              );
                              
                              if (context.mounted) {
                                Navigator.of(context).pop(); // Close loading
                                if (result != null &&
                                    !result.containsKey('error')) {
                                  await widget.viewModel.fetchScenes();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Scene updated successfully',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        result?['error'] ??
                                            'Failed to update scene',
                                      ),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }
                            } else {
                              if (context.mounted) {
                                Navigator.of(context).pop(); // Close loading
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Scene not found'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          } else if (!widget.isScene &&
                              widget.automation != null) {
                            // Get current automation data and update alias
                            final automationData = await widget.viewModel
                                .getAutomationFromServer(widget.automation!.id);
                            if (automationData != null &&
                                !automationData.containsKey('error')) {
                              final result = await widget.viewModel
                                  .updateAutomationOnServer(
                                widget.automation!.id,
                                alias: nameController.text,
                              );
                              
                              if (context.mounted) {
                                Navigator.of(context).pop(); // Close loading
                                if (result != null &&
                                    !result.containsKey('error')) {
                                  await widget.viewModel.fetchAutomations();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Automation updated successfully',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        result?['error'] ??
                                            'Failed to update automation',
                                      ),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              }
                            } else {
                              if (context.mounted) {
                                Navigator.of(context).pop(); // Close loading
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Automation not found'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          }
                        } catch (e) {
                          if (context.mounted) {
                            Navigator.of(context).pop(); // Close loading
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error: $e'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      }
                      widget.viewModel.hideDetailsPopup();
                    },
                    child: Text(
                      'Exit',
                      style: AppTextStyles.body(
                        color: AppTheme.detailsPopupExitText,
                      ).copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Show delete confirmation dialog
  void _showDeleteConfirmationDialog(
    BuildContext context,
    AutomateViewModel viewModel,
    bool isScene,
    String? sceneId,
    String? automationId,
    String itemName,
  ) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: AppTheme.detailsPopupBackground,
          title: Text(
            AppConstants.delete,
            style: AppTextStyles.h4(color: AppTheme.detailsPopupTextColor),
          ),
          content: Text(
            'Are you sure you want to delete "$itemName"?',
            style: AppTextStyles.body(color: AppTheme.detailsPopupTextColor),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                AppConstants.cancel,
                style: AppTextStyles.body(
                  color: AppTheme.detailsPopupTextColor,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                // Get the root navigator and scaffold messenger before closing dialogs
                final rootNavigator = Navigator.of(context, rootNavigator: true);
                final scaffoldMessenger = ScaffoldMessenger.of(context);
                
                // Close confirmation dialog first
                Navigator.of(context).pop();
                viewModel.hideDetailsPopup();
                
                // Show loading using root navigator and capture its context
                BuildContext? loadingDialogContext;
                  showDialog(
                  context: rootNavigator.context,
                    barrierDismissible: false,
                  builder: (dialogContext) {
                    loadingDialogContext = dialogContext;
                    return Center(
                      child: CircularProgressIndicator(
                        color: AppTheme.automateTextColor,
                    ),
                  );
                  },
                );

                bool success = false;
                try {
                if (isScene && sceneId != null) {
                  success = await viewModel.deleteSceneFromServer(sceneId);
                  if (success) {
                    await viewModel.fetchScenes();
                  }
                } else if (!isScene && automationId != null) {
                    success = await viewModel.deleteAutomationFromServer(
                      automationId,
                    );
                  if (success) {
                    await viewModel.fetchAutomations();
                  }
                }
                } catch (e) {
                  success = false;
                } finally {
                  // Always close loading dialog, even if there's an error
                  if (loadingDialogContext != null) {
                    Navigator.of(loadingDialogContext!, rootNavigator: true).pop();
                  }
                  
                  // Show success/error message
                if (context.mounted) {
                    scaffoldMessenger.showSnackBar(
                    SnackBar(
                      content: Text(
                          success ? 'Deleted successfully' : 'Failed to delete',
                      ),
                      backgroundColor: success ? Colors.green : Colors.red,
                    ),
                  );
                  }
                }
              },
              child: Text(
                AppConstants.delete,
                style: AppTextStyles.body(
                  color: AppTheme.detailsPopupDeleteText,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

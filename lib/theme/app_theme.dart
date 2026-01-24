import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Dark mode flag
  static bool _isDarkMode = false;
  static bool _isInitialized = false;

  // Theme change notifier for widgets to listen to theme changes
  static final ValueNotifier<bool> themeNotifier = ValueNotifier<bool>(
    _isDarkMode,
  );

  // Initialize theme based on system preference
  static void initializeTheme(BuildContext context) {
    if (!_isInitialized) {
      _isDarkMode =
          MediaQuery.of(context).platformBrightness == Brightness.dark;
      themeNotifier.value = _isDarkMode;
      _isInitialized = true;
    }
  }

  // NEW UI START
  //NEW UI
  static const Color splashButtonFontColor = Color(0xFF2E8BC5);
  static const Color splashButtonBackgroundColor = Color(0xFF2E8BC5);
  static const Color serverCardBackgroundColor = Color(0xFFF4F4F4);
  static const Color serverIconBackgroundColor = Color(0xFF123A53);
  static const Color serverNameTextColor = Color(0xFF171D19);
  static const Color serverIpTextColor = Color(0xFF3F4943);
  static const Color progressIndicatorUnhighlighted = Color(0xFFB9E4FF);
  static const Color progressIndicatorHighlighted = Color(0xFF2E8BC5);
  static const Color createProfileTitleColor = Color(0xFF171D19);
  static const Color createProfileInputBgColor = Color(0xFFE7F0F2);
  static const Color createProfileIconColor = Color(0xFF2E8BC5);
  static const Color createProfileHintColor = Color(0xFFC2C2C2);
  static const Color createProfileErrorTextColor = Color(0xFFB3271E);
  static const Color weatherCardBgColor = Color(0xFF62B8EE);

  // NEW UI END
  // Light Mode Colors
  static const Color lightBackground = Color(0xFFF6FBF4);
  static const Color lightServerCardBackground = Color(0xFFDFE4DD);
  static const Color lightServerIconBackground = Color(0xFFACF2C8);
  static const Color lightServerIconColor = Color(0xFF025134);
  static const Color lightPopupButtonColor = Color(0xFF3E7A5D);
  static const Color lightTextColor = Color(0xFF3F4943);
  static const Color lightListBackgroundColor = Color(0xFFEAEFE8);
  static const Color lightDiscoveryPopupBackground = Color(0xFFE4EAE2);

  // Automate Screen Colors - Light Mode
  static const Color lightAutomateBackground = Color(0xFFF6FBF4);
  static const Color lightAutomateSearchBarBg = Color(0xFFE4EAE2);
  static const Color lightAutomateTextColor = Color(0xFF404943);

  // Create New Popup Colors - Light Mode
  static const Color lightCreatePopupBackground = Color(0xFFE4EAE2);
  static const Color lightCreatePopupTextColor = Color(0xFF171D19);
  static const Color lightCreatePopupButtonBg = Color(0xFFACF2C9);
  static const Color lightCreatePopupButtonText = Color(0xFF005234);
  static const Color lightCreatePopupButtonIcon = Color(0xFF171D19);
  static const Color lightCreatePopupCancelText = Color(0xFFBA1A1A);

  // Select Devices/States Screen Colors - Light Mode
  static const Color lightSelectScreenBackground = Color(0xFFF6FBF4);
  static const Color lightSelectScreenTextColor = Color(0xFF171D19);
  static const Color lightSelectScreenTableBorder = Color(0xFFE4EAE2);
  static const Color lightSelectScreenTableDivider = Color(0xFFC0C9C1);
  static const Color lightSelectScreenCheckboxUnselected = Color(0xFF404943);
  static const Color lightSelectScreenCheckboxSelected = Color(0xFF256A49);
  static const Color lightSelectScreenNextButtonBg = Color(0xFF256A49);
  static const Color lightSelectScreenNextButtonText = Color(0xFFFFFFFF);
  static const Color lightSelectScreenDeviceOffBg = Color(0xFFC2C8C1);
  static const Color lightSelectScreenDevicePercentageText = Color(0xFFC2C8C1);
  static const Color lightSelectScreenFieldBg = Color(0xFFDADFDA);
  static const Color lightSelectScreenSliderActive = Color(0xFF256A49);
  static const Color lightSelectScreenSliderInactive = Color(0xFFD1E8D7);
  static const Color lightSelectScreenSliderThumb = Color(0xFF256A49);

  // Scene Details Screen Colors - Light Mode
  static const Color lightSceneDetailsBackground = Color(0xFFF6FBF4);
  static const Color lightSceneDetailsTextColor = Color(0xFF171D19);
  static const Color lightSceneDetailsInputBorder = Color(0xFF707971);
  static const Color lightSceneDetailsButtonBg = Color(0xFF256A49);
  static const Color lightSceneDetailsButtonText = Color(0xFFFFFFFF);

  // Scene/Automation Details Popup Colors - Light Mode
  static const Color lightDetailsPopupBackground = Color(0xFFE4EAE2);
  static const Color lightDetailsPopupTextColor = Color(0xFF171D19);
  static const Color lightDetailsPopupInputBorder = Color(0xFFC9CEC7);
  static const Color lightDetailsPopupExitText = Color(0xFF256A49);
  static const Color lightDetailsPopupDeleteText = Color(0xFFBA1A1A);

  // Light Mode Welcome Screen Colors
  static const Color lightWelcomeBackground = Color(0xFFF6FBF4);
  static const Color lightWelcomeTextColor = Color(0xFF171D19);
  static const Color lightWelcomeStartButtonBg = Color(0xFF256A49);
  static const Color lightWelcomeStartButtonText = Color(0xFFFFFFFF);
  static const Color lightWelcomeTabBarActive = Color(0xFF4E6356);
  static const Color lightWelcomeTabBarInactive = Color(0xFFD1E8D7);
  static const Color lightAddressColor = Color(0xFF404943);

  // Popup Colors - Light Mode (for add/edit/delete dialogs)
  static const Color lightPopupBackground = Color(0xFFE4EAE2);
  static const Color lightPopupTitleColor = Color(0xFF171D19);
  static const Color lightPopupTextColor = Color(0xFF404943);
  static const Color lightPopupButtonTextColor = Color(0xFF256A49);
  static const Color lightPopupDeleteButtonTextColor = Color(0xFFBA1A1A);

  // Add Device Details Dialog Colors - Light Mode
  static const Color lightAddDeviceDialogBackground = Color(0xFFE4EAE2);
  static const Color lightAddDeviceDialogTextColor = Color(0xFF171D19);
  static const Color lightAddDeviceDialogInputBorder = Color(0xFF6F7971);
  static const Color lightAddDeviceDialogInputLabelBg = Color(0xFFF6FBF4);
  static const Color lightAddDeviceDialogSaveTextColor = Color(0xFF256A4B);
  static const Color lightAddDeviceDialogDropdownBackground = Color(0xFFEAEFE8);

  // Device Card Colors - Light Mode
  static const Color lightDeviceCardBackground = Color(0xFFACF2C9);
  static const Color lightDeviceCardText = Color(0xFF005234);

  // Status Bar Colors
  static const Color lightStatusBarColor = Color(0xFFF6FBF4);
  static const Color darkStatusBarColor = Color(0xFF0F1511);

  // Onboarding Colors - Light Mode
  static const Color lightDetectedDevicesBackground = Color(0xFFF6FBF4);
  static const Color lightErrorColor = Color(0xFFB91A1A);
  static const Color lightTextFieldBorderColor = Color(0xFF6F7971);
  static const Color lightOnboardingTitleColor = Color(0xFF171D19);
  static const Color lightHintsColor = Color(0xFF171D19);
  static const Color lightTextFieldHeaderColor = Color(0xFF3F4943);
  static const Color lightTextFieldHeaderBgColor = Color(0xFFF6FBF4);
  static const Color lightFormCardBackground = Color(0xFFF0F5ED);
  static const Color lightDevicesGridBgColor = Color(0xFFE4EAE2);
  static const Color lightDetectedDeviceBackground = Color(0xFFFFFFFF);
  static const Color lightThermostatBgColor = Color(0xFFD1E8D7);

  // Select Device Type Screen Colors - Light Mode
  static const Color lightSelectDeviceTypeBackground = Color(0xFFF6FBF4);
  static const Color lightSelectDeviceTypeTextColor = Color(0xFF171D19);
  static const Color lightSelectDeviceTypeBorderColor = Color(0xFFC0C9C1);

  // Onboarding Colors - Dark Mode
  static const Color darkDetectedDevicesBackground = Color(0xFF0F1511);
  static const Color darkErrorColor = Color(0xFFFFB4AA);
  static const Color darkTextFieldBorderColor = Color(0xFF89938A);
  static const Color darkOnboardingTitleColor = Color(0xFFDFE4DD);
  static const Color darkHintsColor = Color(0xFFDFE4DD);
  static const Color darkTextFieldHeaderColor = Color(0xFFBFC8C0);
  static const Color darkTextFieldHeaderBgColor = Color(0xFF0F1511);
  static const Color darkDevicesGridBgColor = Color(0xFF262B27);
  static const Color darkFormCardBackground = Color(0xFF171D19);
  static const Color darkDetectedDeviceBackground = Color(0xFF053542);
  static const Color darkThermostatBgColor = Color(0xFF364B3F);

  // Select Device Type Screen Colors - Dark Mode
  static const Color darkSelectDeviceTypeBackground = Color(0xFF0F1511);
  static const Color darkSelectDeviceTypeTextColor = Color(0xFFF6FBF4);
  static const Color darkSelectDeviceTypeBorderColor = Color(0xFF404943);

  // Dark Mode Colors
  static const Color darkBackground = Color(0xFF0F1511);
  static const Color darkServerCardBackground = Color(0xFF303632);
  static const Color darkServerIconBackground = Color(0xFF025134);
  static const Color darkServerIconColor = Color(0xFFACF2C8);
  static const Color darkPopupButtonColor = Color(0xFF91D5AD);
  static const Color darkTextColor = Color(0xFFDFE4DD);
  static const Color darkListBackgroundColor = Color(0xFF1C221F);
  static const Color darkDiscoveryPopupBackground = Color(0xFF262B27);
  static const Color darkAddressColor = Color(0xFF404943);

  // Automate Screen Colors - Dark Mode
  static const Color darkAutomateBackground = Color(0xFF0F1511);
  static const Color darkAutomateSearchBarBg = Color(0xFF262B27);
  static const Color darkAutomateTextColor = Color(0xFFC0C9C1);

  // Create New Popup Colors - Dark Mode
  static const Color darkCreatePopupBackground = Color(0xFF262B27);
  static const Color darkCreatePopupTextColor = Color(0xFFF6FBF4);
  static const Color darkCreatePopupButtonBg = Color(0xFF005234);
  static const Color darkCreatePopupButtonText = Color(0xFFACF2C9);
  static const Color darkCreatePopupButtonIcon = Color(0xFFACF2C9);
  static const Color darkCreatePopupCancelText = Color(0xFFFFB4AB);

  // Select Devices/States Screen Colors - Dark Mode
  static const Color darkSelectScreenBackground = Color(0xFF0F1511);
  static const Color darkSelectScreenTextColor = Color(0xFFF6FBF4);
  static const Color darkSelectScreenTableBorder = Color(0xFF262B27);
  static const Color darkSelectScreenTableDivider = Color(0xFFC0C9C1);
  static const Color darkSelectScreenCheckboxUnselected = Color(0xFFC0C9C1);
  static const Color darkSelectScreenCheckboxSelected = Color(0xFF90D5AE);
  static const Color darkSelectScreenNextButtonBg = Color(0xFF90D5AE);
  static const Color darkSelectScreenNextButtonText = Color(0xFF003822);
  static const Color darkSelectScreenDeviceOffBg = Color(0xFF424844);
  static const Color darkSelectScreenDevicePercentageText = Color(0xFF424844);
  static const Color darkSelectScreenFieldBg = Color(0xFF2B312D);
  static const Color darkSelectScreenSliderActive = Color(0xFF90D5AE);
  static const Color darkSelectScreenSliderInactive = Color(0xFF364B3F);
  static const Color darkSelectScreenSliderThumb = Color(0xFF90D5AE);

  // Scene Details Screen Colors - Dark Mode
  static const Color darkSceneDetailsBackground = Color(0xFF0F1511);
  static const Color darkSceneDetailsTextColor = Color(0xFFF6FBF4);
  static const Color darkSceneDetailsInputBorder = Color(0xFF8A938B);
  static const Color darkSceneDetailsButtonBg = Color(0xFF90D5AE);
  static const Color darkSceneDetailsButtonText = Color(0xFF003822);

  // Scene/Automation Details Popup Colors - Dark Mode
  static const Color darkDetailsPopupBackground = Color(0xFF262B27);
  static const Color darkDetailsPopupTextColor = Color(0xFFF6FBF4);
  static const Color darkDetailsPopupInputBorder = Color(0xFF3F4440);
  static const Color darkDetailsPopupExitText = Color(0xFF90D5AE);
  static const Color darkDetailsPopupDeleteText = Color(0xFFFFB4AB);

  // Dark Mode Welcome Screen Colors
  static const Color darkWelcomeBackground = Color(0xFF0F1511);
  static const Color darkWelcomeTextColor = Color(0xFFDFE4DD);
  static const Color darkWelcomeStartButtonBg = Color(0xFF91D5AD);
  static const Color darkWelcomeStartButtonText = Color(0xFF003821);
  static const Color darkWelcomeTabBarActive = Color(0xFFB5CCBB);
  static const Color darkWelcomeTabBarInactive = Color(0xFF364B3F);

  // Popup Colors - Dark Mode (for add/edit/delete dialogs)
  static const Color darkPopupBackground = Color(0xFF262B26);
  static const Color darkPopupTitleColor = Color(0xFFE0E4DC);
  static const Color darkPopupTextColor = Color(0xFFC0C9BE);
  static const Color darkPopupButtonTextColor = Color(0xFF90D5AE);
  static const Color darkPopupDeleteButtonTextColor = Color(0xFFFFB4AB);

  // Add Device Details Dialog Colors - Dark Mode
  static const Color darkAddDeviceDialogBackground = Color(0xFF262B27);
  static const Color darkAddDeviceDialogTextColor = Color(0xFFF6FBF4);
  static const Color darkAddDeviceDialogInputBorder = Color(0xFF89938B);
  static const Color darkAddDeviceDialogInputLabelBg = Color(0xFF0F1511);
  static const Color darkAddDeviceDialogSaveTextColor = Color(0xFF90D5AE);
  static const Color darkAddDeviceDialogDropdownBackground = Color(0xFF1B211D);

  // Device Card Colors - Dark Mode
  static const Color darkDeviceCardBackground = Color(0xFF256A49);
  static const Color darkDeviceCardText = Color(0xFFFFFFFF);

  // Profile Screen Colors - Light Mode
  static const Color lightProfileBackground = Color(0xFFF6FBF4);
  static const Color lightProfileTextColor = Color(0xFF404943);
  static const Color lightProfileBorderColor = Color(0xFFC0C9C1);
  static const Color lightProfileIconColor = Color(0xFF404943);
  static const Color lightProfileShutdownTextColor = Color(0xFF930009);
  static const Color lightProfileCardBackground = Colors.transparent;

  // Profile Screen Colors - Dark Mode
  static const Color darkProfileBackground = Color(0xFF0F1511);
  static const Color darkProfileTextColor = Color(0xFFF6FBF4);
  static const Color darkProfileBorderColor = Color(0xFF404943);
  static const Color darkProfileIconColor = Color(0xFFC0C9C1);
  static const Color darkProfileShutdownTextColor = Color(0xFFFFDAD6);
  static const Color darkProfileCardBackground = Colors.transparent;

  // People Screen Colors - Light Mode
  static const Color lightPeopleBackground = Color(0xFFF6FBF4);
  static const Color lightPeopleTextColor = Color(0xFF404943);
  static const Color lightPeopleListItemBorderColor = Color(0xFFC0C9C1);
  static const Color lightPeopleListItemDividerColor = Color(0xFFC0C9C1);
  static const Color lightPeopleAvatarBackground = Color(0xFFACF2C9);
  static const Color lightPeopleAvatarTextColor = Color(0xFFFFFFFF);

  // People Screen Colors - Dark Mode
  static const Color darkPeopleBackground = Color(0xFF0F1511);
  static const Color darkPeopleTextColor = Color(0xFFF6FBF4);
  static const Color darkPeopleListItemBorderColor = Color(0xFF404943);
  static const Color darkPeopleListItemDividerColor = Color(0xFF404943);
  static const Color darkPeopleAvatarBackground = Color(0xFF005234);
  static const Color darkPeopleAvatarTextColor = Color(0xFFFFFFFF);

  // Create User Screen Colors - Light Mode
  static const Color lightCreateUserBackground = Color(0xFFF6FBF4);
  static const Color lightCreateUserTextColor = Color(0xFF404943);
  static const Color lightCreateUserButtonBg = Color(0xFF256A49);
  static const Color lightCreateUserButtonText = Color(0xFFFFFFFF);
  static const Color lightCreateUserCloseText = Color(0xFF256A49);
  static const Color lightCreateUserSuccessBg = Color(0xFFFFFFFF);
  static const Color lightCreateUserSuccessText = Color(0xFF404943);

  // Create User Screen Colors - Dark Mode
  static const Color darkCreateUserBackground = Color(0xFF0F1511);
  static const Color darkCreateUserTextColor = Color(0xFFF6FBF4);
  static const Color darkCreateUserButtonBg = Color(0xFF90D5AE);
  static const Color darkCreateUserButtonText = Color(0xFF003822);
  static const Color darkCreateUserCloseText = Color(0xFF90D5AE);
  static const Color darkCreateUserSuccessBg = Color(0xFF1A1F1B);
  static const Color darkCreateUserSuccessText = Color(0xFFF6FBF4);

  // Person Details Dialog Colors - Light Mode
  static const Color lightPersonDetailsBackground = Color(0xFFF6FBF4);
  static const Color lightPersonDetailsTextColor = Color(0xFF404943);
  static const Color lightPersonDetailsDeleteText = Color(0xFF930009);

  // Person Details Dialog Colors - Dark Mode
  static const Color darkPersonDetailsBackground = Color(0xFF0F1511);
  static const Color darkPersonDetailsTextColor = Color(0xFFF6FBF4);
  static const Color darkPersonDetailsDeleteText = Color(0xFFFFDAD6);

  // Legacy colors for backward compatibility
  static const Color primaryGray = Color(0xFF6B6B6B);
  static const Color primaryLightGray = Color(0xFF9E9E9E);
  static const Color secondaryGray = Color(0xFF6B6B6B);
  static const Color secondaryLightGray = Color(0xFFE0E0E0);
  static const Color secondaryDarkGray = Color(0xFF2C2C2C);
  static const Color backgroundWhite = Color(0xFFFFFFFF);
  static const Color backgroundGray = Color(0xFFEAEFE9);
  static const Color textPrimary = Color(0xFF2C2C2C);
  static const Color textSecondary = Color(0xFF6B6B6B);
  static const Color textWhite = Color(0xFFFFFFFF);
  static const Color textWhite70 = Color(0xB3FFFFFF);
  static const Color shadowColor = Color(0x1A000000);

  static const Color thermostatLightLeftSliderColor = Color(0xFF994B3F);
  static const Color thermostatLightRightSliderColor = Color(0xFF3C6472);
  static const Color thermostatLightRadialColor = Color(0xFFACF2C9);
  static const Color thermostatLightDialColor = Color(0xFF005234);
  static const Color thermostatLightRadialBorderColor = Color(0xFF272E29);
  static const Color thermostatLightDialBGColor = Color(0xFFACF2C9);

  static const Color thermostatDarkLeftSliderColor = Color(0xFF994C3F);
  static const Color thermostatDarkRightSliderColor = Color(0xFFA4CDDD);
  static const Color thermostatDarkRadialColor = Color(0xFFACF2C9);
  static const Color thermostatDarkDialColor = Color(0xFFACF2C9);
  static const Color thermostatDarkRadialBorderColor = Color(0xFFE8F2E9);
  static const Color thermostatDarkDialBGColor = Color(0xFF005234);

  static const Color addDeviceLightBgColor = Color(0xFF9DE5BD);
  static const Color addDeviceDarkBgColor = Color(0xFF0E5F3E);
  static const Color addDeviceLightTextColor = Color(0xFF4F6356);
  static const Color addDeviceDarkTextColor = Color(0xFFB4CABB);

  // FullSliderWidget Colors - Light Mode
  static const Color lightSliderBackgroundColor = Color(0xFFACF2C9);
  static const Color lightSliderIconBorderColor = Color(0xFFFFFFFF);
  static const Color lightSliderIconBackgroundColor = Color(0xFF3C6472);
  static const Color lightSliderTextColor = Color(0xFF005234);
  static const Color lightSliderTextInvColor = Color(0xFFFFFFFF);
  static const Color lightSliderZeroIconBorderColor = Color(0xFF3C6472);
  static const Color lightSliderZeroIconBackgroundColor = Color(0xFFC0E9F9);

  // FullSliderWidget Colors - Dark Mode
  static const Color darkSliderBackgroundColor = Color(0xFF005234);
  static const Color darkSliderIconBorderColor = Color(0xFF003822);
  static const Color darkSliderIconBackgroundColor = Color(0xFFA4CDDD);
  static const Color darkSliderTextColor = Color(0xFFACF2C9);
  static const Color darkSliderTextInvColor = Color(0xFF003822);
  static const Color darkSliderZeroIconBorderColor = Color(0xFFA4CDDD);
  static const Color darkSliderZeroIconBackgroundColor = Color(0xFF224C5A);

  // FullSliderWidget Filled Color
  static const Color lightSliderFilledColor = Color(0xFF256A49);
  static const Color darkSliderFilledColor = Color(0xFF90D5AE);

  // SwitchWidget Colors - Light Mode (ON state)
  static const Color lightSwitchOnBackgroundColor = Color(0xFF256A49);
  static const Color lightSwitchOnBorderColor = Color(0xFF707971);
  static const Color lightSwitchOnTextColor = Color(0xFFFFFFFF);
  static const Color lightSwitchOnIconColor = Color(0xFFFFFFFF);

  // SwitchWidget Colors - Light Mode (OFF state)
  static const Color lightSwitchOffBackgroundColor = Color(0xFFACF2C9);
  static const Color lightSwitchOffBorderColor = Color(0xFF005234);
  static const Color lightSwitchOffTextColor = Color(0xFF005234);
  static const Color lightSwitchOffIconColor = Color(0xFF005234);

  // SwitchWidget Colors - Dark Mode (ON state)
  static const Color darkSwitchOnBackgroundColor = Color(0xFF90D5AE);
  static const Color darkSwitchOnBorderColor = Color(0xFF8A938B);
  static const Color darkSwitchOnTextColor = Color(0xFF003822);
  static const Color darkSwitchOnIconColor = Color(0xFF003822);

  // SwitchWidget Colors - Dark Mode (OFF state)
  static const Color darkSwitchOffBackgroundColor = Color(0xFF005234);
  static const Color darkSwitchOffBorderColor = Color(0xFFACF2C9);
  static const Color darkSwitchOffTextColor = Color(0xFFACF2C9);
  static const Color darkSwitchOffIconColor = Color(0xFFACF2C9);

  static const Color thermostatOffColor = Color(0xFFC7C7C7);
  static const Color thermostatOffElementsColor = Color(0xFF8E8E8E);
  static const Color thermostatNAColor = Color(0xFF878787);
  static const Color thermostatNAElementsColor = Color(0xFF606060);
  static const Color thermoStateOFFDialColor = Color(0xFFE5E5E5);
  static const Color thermoStateNADialColor = Color(0xFF9C9C9C);
  static const Color thermoStateOFFRadialColor = Color(0xFFAEAEAE);
  static const Color thermoStateNARadialColor = Color(0xFF767676);

  // Accent colors for decorative elements
  static const Color accentBlue = Color(0xFF4285F4);
  static const Color accentBlueDark = Color(0xFF5A9DFF);
  // Theme getters
  static bool get isDarkMode => _isDarkMode;

  static void setDarkMode(bool isDark) {
    _isDarkMode = isDark;
    themeNotifier.value = _isDarkMode;
  }

  static void toggleDarkMode() {
    _isDarkMode = !_isDarkMode;
    themeNotifier.value = _isDarkMode;
  }

  static Color get backgroundColor =>
      _isDarkMode ? darkBackground : lightBackground;
  static Color get serverCardBackground =>
      _isDarkMode ? darkServerCardBackground : lightServerCardBackground;
  static Color get serverIconBackground =>
      _isDarkMode ? darkServerIconBackground : lightServerIconBackground;
  static Color get serverIconColor =>
      _isDarkMode ? darkServerIconColor : lightServerIconColor;
  static Color get popupButtonColor =>
      _isDarkMode ? darkPopupButtonColor : lightPopupButtonColor;
  static Color get textColor => _isDarkMode ? darkTextColor : lightTextColor;

  // Welcome screen color getters
  static Color get welcomeBackground =>
      _isDarkMode ? darkWelcomeBackground : lightWelcomeBackground;
  static Color get welcomeTextColor =>
      _isDarkMode ? darkWelcomeTextColor : lightWelcomeTextColor;
  static Color get welcomeStartButtonBg =>
      _isDarkMode ? darkWelcomeStartButtonBg : lightWelcomeStartButtonBg;
  static Color get welcomeStartButtonText =>
      _isDarkMode ? darkWelcomeStartButtonText : lightWelcomeStartButtonText;
  static Color get welcomeTabBarActive =>
      _isDarkMode ? darkWelcomeTabBarActive : lightWelcomeTabBarActive;
  static Color get welcomeTabBarInactive =>
      _isDarkMode ? darkWelcomeTabBarInactive : lightWelcomeTabBarInactive;
  static Color get listBackgroundColor =>
      _isDarkMode ? darkListBackgroundColor : lightListBackgroundColor;
  static Color get discoveryPopupBackground => _isDarkMode
      ? darkDiscoveryPopupBackground
      : lightDiscoveryPopupBackground;

  static Color get thermostatRadialBorderColor => _isDarkMode
      ? thermostatDarkRadialBorderColor
      : thermostatLightRadialBorderColor;
  static Color get thermostatRadialBGColor =>
      _isDarkMode ? thermostatDarkDialBGColor : thermostatLightDialBGColor;

  static Color get thermoStatePowerOffColor =>
      _isDarkMode ? darkServerIconBackground : Colors.white;

  // Status bar color getter
  static Color get statusBarColor =>
      _isDarkMode ? darkStatusBarColor : lightStatusBarColor;

  // Onboarding color getters
  static Color get detectedDevicesBackground => _isDarkMode
      ? darkDetectedDevicesBackground
      : lightDetectedDevicesBackground;
  static Color get detectedDeviceBackground => _isDarkMode
      ? darkDetectedDeviceBackground
      : lightDetectedDeviceBackground;
  static Color get errorColor => _isDarkMode ? darkErrorColor : lightErrorColor;
  static Color get textFieldBorderColor =>
      _isDarkMode ? darkTextFieldBorderColor : lightTextFieldBorderColor;
  static Color get onboardingTitleColor =>
      _isDarkMode ? darkOnboardingTitleColor : lightOnboardingTitleColor;
  static Color get hintsColor => _isDarkMode ? darkHintsColor : lightHintsColor;
  static Color get textFieldHeaderColor =>
      _isDarkMode ? darkTextFieldHeaderColor : lightTextFieldHeaderColor;
  static Color get textFieldHeaderBgColor =>
      _isDarkMode ? darkTextFieldHeaderBgColor : lightTextFieldHeaderBgColor;
  static Color get devicesGridBgColor =>
      _isDarkMode ? darkDevicesGridBgColor : lightDevicesGridBgColor;
  static Color get formCardBackground =>
      _isDarkMode ? darkFormCardBackground : lightFormCardBackground;

  static Color get thermostatLeftSliderColor => _isDarkMode
      ? thermostatDarkLeftSliderColor
      : thermostatLightLeftSliderColor;
  static Color get thermostatRightSliderColor => _isDarkMode
      ? thermostatDarkRightSliderColor
      : thermostatLightRightSliderColor;
  static Color get thermostatRadialColor =>
      _isDarkMode ? thermostatDarkRadialColor : thermostatLightRadialColor;
  static Color get thermostatDialColor =>
      _isDarkMode ? thermostatDarkDialColor : thermostatLightDialColor;

  static Color get thermostatBgColor =>
      _isDarkMode ? darkThermostatBgColor : lightThermostatBgColor;

  // FullSliderWidget color getters
  static Color get sliderBackgroundColor =>
      _isDarkMode ? darkSliderBackgroundColor : lightSliderBackgroundColor;
  static Color get sliderIconBorderColor =>
      _isDarkMode ? darkSliderIconBorderColor : lightSliderIconBorderColor;
  static Color get sliderIconBackgroundColor => _isDarkMode
      ? darkSliderIconBackgroundColor
      : lightSliderIconBackgroundColor;
  static Color get sliderTextColor =>
      _isDarkMode ? darkSliderTextColor : lightSliderTextColor;
  static Color get sliderTextInvColor =>
      _isDarkMode ? darkSliderTextInvColor : lightSliderTextInvColor;
  static Color get sliderZeroIconBorderColor => _isDarkMode
      ? darkSliderZeroIconBorderColor
      : lightSliderZeroIconBorderColor;
  static Color get sliderZeroIconBackgroundColor => _isDarkMode
      ? darkSliderZeroIconBackgroundColor
      : lightSliderZeroIconBackgroundColor;
  static Color get sliderFilledColor =>
      _isDarkMode ? darkSliderFilledColor : lightSliderFilledColor;

  // SwitchWidget color getters
  static Color get switchOnBackgroundColor =>
      _isDarkMode ? darkSwitchOnBackgroundColor : lightSwitchOnBackgroundColor;
  static Color get switchOnBorderColor =>
      _isDarkMode ? darkSwitchOnBorderColor : lightSwitchOnBorderColor;
  static Color get switchOnTextColor =>
      _isDarkMode ? darkSwitchOnTextColor : lightSwitchOnTextColor;
  static Color get switchOnIconColor =>
      _isDarkMode ? darkSwitchOnIconColor : lightSwitchOnIconColor;
  static Color get switchOffBackgroundColor => _isDarkMode
      ? darkSwitchOffBackgroundColor
      : lightSwitchOffBackgroundColor;
  static Color get switchOffBorderColor =>
      _isDarkMode ? darkSwitchOffBorderColor : lightSwitchOffBorderColor;
  static Color get switchOffTextColor =>
      _isDarkMode ? darkSwitchOffTextColor : lightSwitchOffTextColor;
  static Color get switchOffIconColor =>
      _isDarkMode ? darkSwitchOffIconColor : lightSwitchOffIconColor;

  // Device Card Colors
  static Color get deviceCardBackground =>
      _isDarkMode ? darkDeviceCardBackground : lightDeviceCardBackground;
  static Color get deviceCardText =>
      _isDarkMode ? darkDeviceCardText : lightDeviceCardText;

  // Select Device Type Screen color getters
  static Color get selectDeviceTypeBackground => _isDarkMode
      ? darkSelectDeviceTypeBackground
      : lightSelectDeviceTypeBackground;
  static Color get selectDeviceTypeTextColor => _isDarkMode
      ? darkSelectDeviceTypeTextColor
      : lightSelectDeviceTypeTextColor;
  static Color get selectDeviceTypeBorderColor => _isDarkMode
      ? darkSelectDeviceTypeBorderColor
      : lightSelectDeviceTypeBorderColor;

  static Color get addDeviceBgColor =>
      _isDarkMode ? addDeviceDarkBgColor : addDeviceLightBgColor;

  static Color get addDeviceTextColor =>
      _isDarkMode ? addDeviceDarkTextColor : addDeviceLightTextColor;

  // Profile Screen color getters
  static Color get profileBackground =>
      _isDarkMode ? darkProfileBackground : lightProfileBackground;
  static Color get profileTextColor =>
      _isDarkMode ? darkProfileTextColor : lightProfileTextColor;
  static Color get profileBorderColor =>
      _isDarkMode ? darkProfileBorderColor : lightProfileBorderColor;
  static Color get profileIconColor =>
      _isDarkMode ? darkProfileIconColor : lightProfileIconColor;
  static Color get profileShutdownTextColor => _isDarkMode
      ? darkProfileShutdownTextColor
      : lightProfileShutdownTextColor;
  static Color get profileCardBackground =>
      _isDarkMode ? darkProfileCardBackground : lightProfileCardBackground;

  // People Screen color getters
  static Color get peopleBackground =>
      _isDarkMode ? darkPeopleBackground : lightPeopleBackground;
  static Color get peopleTextColor =>
      _isDarkMode ? darkPeopleTextColor : lightPeopleTextColor;
  static Color get peopleListItemBorderColor => _isDarkMode
      ? darkPeopleListItemBorderColor
      : lightPeopleListItemBorderColor;
  static Color get peopleListItemDividerColor => _isDarkMode
      ? darkPeopleListItemDividerColor
      : lightPeopleListItemDividerColor;
  static Color get peopleAvatarBackground =>
      _isDarkMode ? darkPeopleAvatarBackground : lightPeopleAvatarBackground;
  static Color get peopleAvatarTextColor =>
      _isDarkMode ? darkPeopleAvatarTextColor : lightPeopleAvatarTextColor;

  // Create User Screen color getters
  static Color get createUserBackground =>
      _isDarkMode ? darkCreateUserBackground : lightCreateUserBackground;
  static Color get createUserTextColor =>
      _isDarkMode ? darkCreateUserTextColor : lightCreateUserTextColor;
  static Color get createUserButtonBg =>
      _isDarkMode ? darkCreateUserButtonBg : lightCreateUserButtonBg;
  static Color get createUserButtonText =>
      _isDarkMode ? darkCreateUserButtonText : lightCreateUserButtonText;
  static Color get createUserCloseText =>
      _isDarkMode ? darkCreateUserCloseText : lightCreateUserCloseText;
  static Color get createUserSuccessBg =>
      _isDarkMode ? darkCreateUserSuccessBg : lightCreateUserSuccessBg;
  static Color get createUserSuccessText =>
      _isDarkMode ? darkCreateUserSuccessText : lightCreateUserSuccessText;

  // Person Details Dialog color getters
  static Color get personDetailsBackground =>
      _isDarkMode ? darkPersonDetailsBackground : lightPersonDetailsBackground;
  static Color get personDetailsTextColor =>
      _isDarkMode ? darkPersonDetailsTextColor : lightPersonDetailsTextColor;
  static Color get personDetailsDeleteText =>
      _isDarkMode ? darkPersonDetailsDeleteText : lightPersonDetailsDeleteText;

  // Automate Screen color getters
  static Color get automateBackground =>
      _isDarkMode ? darkAutomateBackground : lightAutomateBackground;
  static Color get automateSearchBarBg =>
      _isDarkMode ? darkAutomateSearchBarBg : lightAutomateSearchBarBg;
  static Color get automateTextColor =>
      _isDarkMode ? darkAutomateTextColor : lightAutomateTextColor;

  // Create New Popup color getters
  static Color get createPopupBackground =>
      _isDarkMode ? darkCreatePopupBackground : lightCreatePopupBackground;
  static Color get createPopupTextColor =>
      _isDarkMode ? darkCreatePopupTextColor : lightCreatePopupTextColor;
  static Color get createPopupButtonBg =>
      _isDarkMode ? darkCreatePopupButtonBg : lightCreatePopupButtonBg;
  static Color get createPopupButtonText =>
      _isDarkMode ? darkCreatePopupButtonText : lightCreatePopupButtonText;
  static Color get createPopupButtonIcon =>
      _isDarkMode ? darkCreatePopupButtonIcon : lightCreatePopupButtonIcon;
  static Color get createPopupCancelText =>
      _isDarkMode ? darkCreatePopupCancelText : lightCreatePopupCancelText;

  // Select Devices/States Screen color getters
  static Color get selectScreenBackground =>
      _isDarkMode ? darkSelectScreenBackground : lightSelectScreenBackground;
  static Color get selectScreenTextColor =>
      _isDarkMode ? darkSelectScreenTextColor : lightSelectScreenTextColor;
  static Color get selectScreenTableBorder =>
      _isDarkMode ? darkSelectScreenTableBorder : lightSelectScreenTableBorder;
  static Color get selectScreenTableDivider => _isDarkMode
      ? darkSelectScreenTableDivider
      : lightSelectScreenTableDivider;
  static Color get selectScreenCheckboxUnselected => _isDarkMode
      ? darkSelectScreenCheckboxUnselected
      : lightSelectScreenCheckboxUnselected;
  static Color get selectScreenCheckboxSelected => _isDarkMode
      ? darkSelectScreenCheckboxSelected
      : lightSelectScreenCheckboxSelected;
  static Color get selectScreenNextButtonBg => _isDarkMode
      ? darkSelectScreenNextButtonBg
      : lightSelectScreenNextButtonBg;
  static Color get selectScreenNextButtonText => _isDarkMode
      ? darkSelectScreenNextButtonText
      : lightSelectScreenNextButtonText;
  static Color get selectScreenDeviceOffBg =>
      _isDarkMode ? darkSelectScreenDeviceOffBg : lightSelectScreenDeviceOffBg;
  static Color get selectScreenDevicePercentageText => _isDarkMode
      ? darkSelectScreenDevicePercentageText
      : lightSelectScreenDevicePercentageText;
  static Color get selectScreenFieldBg =>
      _isDarkMode ? darkSelectScreenFieldBg : lightSelectScreenFieldBg;
  static Color get selectScreenSliderActive => _isDarkMode
      ? darkSelectScreenSliderActive
      : lightSelectScreenSliderActive;
  static Color get selectScreenSliderInactive => _isDarkMode
      ? darkSelectScreenSliderInactive
      : lightSelectScreenSliderInactive;
  static Color get selectScreenSliderThumb =>
      _isDarkMode ? darkSelectScreenSliderThumb : lightSelectScreenSliderThumb;

  // Scene Details Screen color getters
  static Color get sceneDetailsBackground =>
      _isDarkMode ? darkSceneDetailsBackground : lightSceneDetailsBackground;
  static Color get sceneDetailsTextColor =>
      _isDarkMode ? darkSceneDetailsTextColor : lightSceneDetailsTextColor;
  static Color get sceneDetailsInputBorder =>
      _isDarkMode ? darkSceneDetailsInputBorder : lightSceneDetailsInputBorder;
  static Color get sceneDetailsButtonBg =>
      _isDarkMode ? darkSceneDetailsButtonBg : lightSceneDetailsButtonBg;
  static Color get sceneDetailsButtonText =>
      _isDarkMode ? darkSceneDetailsButtonText : lightSceneDetailsButtonText;

  // Scene/Automation Details Popup color getters
  static Color get detailsPopupBackground =>
      _isDarkMode ? darkDetailsPopupBackground : lightDetailsPopupBackground;
  static Color get detailsPopupTextColor =>
      _isDarkMode ? darkDetailsPopupTextColor : lightDetailsPopupTextColor;
  static Color get detailsPopupInputBorder =>
      _isDarkMode ? darkDetailsPopupInputBorder : lightDetailsPopupInputBorder;
  static Color get detailsPopupExitText =>
      _isDarkMode ? darkDetailsPopupExitText : lightDetailsPopupExitText;
  static Color get detailsPopupDeleteText =>
      _isDarkMode ? darkDetailsPopupDeleteText : lightDetailsPopupDeleteText;

  // Popup color getters (for add/edit/delete dialogs)
  static Color get popupBackground =>
      _isDarkMode ? darkPopupBackground : lightPopupBackground;

  static Color get popupTitleColor =>
      _isDarkMode ? darkPopupTitleColor : lightPopupTitleColor;

  static Color get popupTextColor =>
      _isDarkMode ? darkPopupTextColor : lightPopupTextColor;

  static Color get popupButtonTextColor =>
      _isDarkMode ? darkPopupButtonTextColor : lightPopupButtonTextColor;

  static Color get popupDeleteButtonTextColor => _isDarkMode
      ? darkPopupDeleteButtonTextColor
      : lightPopupDeleteButtonTextColor;

  // Add Device Details Dialog color getters
  static Color get addDeviceDialogBackground => _isDarkMode
      ? darkAddDeviceDialogBackground
      : lightAddDeviceDialogBackground;

  static Color get addDeviceDialogTextColor => _isDarkMode
      ? darkAddDeviceDialogTextColor
      : lightAddDeviceDialogTextColor;

  static Color get addDeviceDialogInputBorder => _isDarkMode
      ? darkAddDeviceDialogInputBorder
      : lightAddDeviceDialogInputBorder;

  static Color get addDeviceDialogInputLabelBg => _isDarkMode
      ? darkAddDeviceDialogInputLabelBg
      : lightAddDeviceDialogInputLabelBg;

  static Color get addDeviceDialogSaveTextColor => _isDarkMode
      ? darkAddDeviceDialogSaveTextColor
      : lightAddDeviceDialogSaveTextColor;

  static Color get addDeviceDialogDropdownBackground => _isDarkMode
      ? darkAddDeviceDialogDropdownBackground
      : lightAddDeviceDialogDropdownBackground;

  static Color get selectAMPMColor => Color(0xFFC0E9F9);
  static const Color selectAMPMUnselectedBg = Color(0xFFE4EAE2);
  static const Color selectAMPMSelectedTextColor = Color(0xFF224C5A);
  static const Color selectAMPMUnselectedTextColor = Color(0xFF404943);

  // Thermostat Colors

  // Theme Data
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: lightPopupButtonColor,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: lightBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: lightBackground,
        foregroundColor: lightTextColor,
        elevation: 0,
      ),
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: lightTextColor,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: lightTextColor,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: lightTextColor,
        ),
        bodyMedium: TextStyle(fontSize: 14, color: lightTextColor),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: darkPopupButtonColor,
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: darkBackground,
      appBarTheme: AppBarTheme(
        backgroundColor: darkBackground,
        foregroundColor: darkTextColor,
        elevation: 0,
      ),
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: darkTextColor,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: darkTextColor,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: darkTextColor,
        ),
        bodyMedium: TextStyle(fontSize: 14, color: darkTextColor),
      ),
    );
  }

  static ThemeData get currentTheme => _isDarkMode ? darkTheme : lightTheme;

  // Update status bar style for all screens
  static void updateStatusBarStyle() {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: _isDarkMode
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: _isDarkMode ? Brightness.dark : Brightness.light,
      ),
    );
  }
}

class AppTextStyles {
  // H1 - Large headings (48px)
  static TextStyle h1({Color? color}) => GoogleFonts.montserrat(
    fontSize: 48,
    fontWeight: FontWeight.bold,
    color: color,
  );

  // H2 - Screen titles (36px)
  static TextStyle h2({Color? color}) => GoogleFonts.montserrat(
    fontSize: 36,
    fontWeight: FontWeight.bold,
    color: color,
  );

  // H3 - Section titles (32px)
  static TextStyle h3({Color? color}) => GoogleFonts.montserrat(
    fontSize: 32,
    fontWeight: FontWeight.bold,
    color: color,
  );

  // H4 - Subsection titles (24px)
  static TextStyle h4({Color? color}) => GoogleFonts.montserrat(
    fontSize: 24,
    fontWeight: FontWeight.bold,
    color: color,
  );

  static TextStyle h5({Color? color}) => GoogleFonts.montserrat(
    fontSize: 20,
    fontWeight: FontWeight.bold,
    color: color,
  );

  static TextStyle h6({Color? color}) => GoogleFonts.montserrat(
    fontSize: 16,
    fontWeight: FontWeight.bold,
    color: color,
  );

  // Body - Regular text (16px)
  static TextStyle body({Color? color}) => GoogleFonts.montserrat(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    color: color,
  );

  // Body - Regular text (16px)
  static TextStyle bodyWithFontSize({Color? color, double? fontSize}) =>
      GoogleFonts.montserrat(
        fontSize: fontSize ?? 16,
        fontWeight: FontWeight.w400,
        color: color,
      );

  // Body Small - Smaller text (12px)
  static TextStyle bodySmall({Color? color}) => GoogleFonts.montserrat(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: color,
  );

  static TextStyle bodySmallWeight({
    Color? color,
    fontWeight = FontWeight.w400,
  }) => GoogleFonts.montserrat(
    fontSize: 12,
    fontWeight: fontWeight,
    color: color,
  );

  // Button text (16px, bold)
  static TextStyle button({Color? color}) => GoogleFonts.montserrat(
    fontSize: 16,
    fontWeight: FontWeight.bold,
    color: color,
  );
}

class AppSpacing {
  static const s1 = 1.0;
  static const s2 = 2.0;
  static const s4 = 4.0;
  static const s6 = 6.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s28 = 28.0;
  static const s32 = 32.0;
  static const s36 = 36.0;
  static const s40 = 40.0;
  static const s44 = 44.0;
  static const s48 = 48.0;
  static const s56 = 56.0;
  static const s60 = 60.0;
  static const s64 = 64.0;
  static const s70 = 70.0;
  static const s80 = 80.0;
  static const s96 = 96.0;
  static const s128 = 128.0;
  static const s192 = 192.0;
  static const s256 = 256.0;
  static const s320 = 320.0;
  static const s384 = 384.0;
  static const s512 = 512.0;
  static const s640 = 640.0;
  static const s768 = 768.0;
}

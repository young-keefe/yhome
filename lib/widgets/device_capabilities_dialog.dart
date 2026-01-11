import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../services/home_assistant_websocket.dart';
import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';
import '../viewmodels/dashboard_viewmodel.dart';
import '../viewmodels/login_viewmodel.dart';
import '../widgets/slider_widgets.dart';

class DeviceCapabilitiesDialog extends StatefulWidget {
  final String deviceId;
  final String deviceName;
  final Map<String, List<Map<String, dynamic>>> capabilities;
  final DashboardViewModel? viewModel;

  const DeviceCapabilitiesDialog({
    super.key,
    required this.deviceId,
    required this.deviceName,
    required this.capabilities,
    this.viewModel,
  });

  @override
  State<DeviceCapabilitiesDialog> createState() =>
      _DeviceCapabilitiesDialogState();
}

class _DeviceCapabilitiesDialogState extends State<DeviceCapabilitiesDialog> {
  bool _isLoading = false;
  String? _error;

  /// Format entity name for display:
  /// - Remove domain prefix (sensor., switch., light., etc.)
  /// - Remove device name (e.g., tapo_plug) since it's already in the dialog title
  /// - Format underscores to spaces and capitalize words
  String _formatEntityName(String entityId, String? friendlyName, String deviceName) {
    // Use friendly_name if available and it doesn't contain the full entity ID
    if (friendlyName != null && friendlyName.isNotEmpty && !friendlyName.contains('.')) {
      // Check if friendly name contains device name - if so, remove it
      final deviceNameLower = deviceName.toLowerCase().replaceAll(' ', '_');
      final friendlyNameLower = friendlyName.toLowerCase().replaceAll(' ', '_');
      if (friendlyNameLower.contains(deviceNameLower)) {
        // Remove device name from friendly name
        final parts = friendlyNameLower.split(deviceNameLower);
        if (parts.length > 1 && parts[0].isEmpty) {
          // Device name is at the start
          final remaining = parts.sublist(1).join(deviceNameLower).trim();
          if (remaining.startsWith('_')) {
            return _capitalizeWords(remaining.substring(1).replaceAll('_', ' '));
          }
          return _capitalizeWords(remaining.replaceAll('_', ' '));
        }
      }
      return friendlyName;
    }

    // Extract the part after domain prefix (e.g., "tapo_plug_current_consumption" from "sensor.tapo_plug_current_consumption")
    String name = entityId;
    
    // Remove domain prefix (sensor., switch., light., etc.)
    final domainPrefix = entityId.split('.').first + '.';
    if (entityId.startsWith(domainPrefix)) {
      name = entityId.substring(domainPrefix.length);
    }
    
    // Remove device name (e.g., "tapo_plug") since it's already in the dialog title
    // Try to match device name in various formats
    final deviceNameLower = deviceName.toLowerCase().replaceAll(' ', '_').replaceAll('-', '_');
    final nameLower = name.toLowerCase();
    
    if (nameLower.startsWith(deviceNameLower + '_')) {
      name = name.substring(deviceNameLower.length + 1);
    } else if (nameLower == deviceNameLower) {
      // If the name is exactly the device name, use a generic label
      final domain = entityId.split('.').first;
      if (domain == 'switch') {
        return 'Switch';
      } else if (domain == 'light') {
        return 'Light';
      } else if (domain == 'sensor') {
        return 'Sensor';
      } else if (domain == 'media_player') {
        return 'Media Player';
      } else if (domain == 'fan') {
        return 'Fan';
      } else if (domain == 'cover') {
        return 'Cover';
      } else if (domain == 'climate') {
        return 'Climate';
      }
      return domain.substring(0, 1).toUpperCase() + domain.substring(1);
    }
    
    // Format: replace underscores with spaces and capitalize words
    return _capitalizeWords(name.replaceAll('_', ' '));
  }

  /// Capitalize words in a string (e.g., "current consumption" -> "Current Consumption")
  String _capitalizeWords(String text) {
    if (text.isEmpty) return text;
    
    final words = text.trim().split(' ');
    final formattedWords = words.map((word) {
      if (word.isEmpty) return '';
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).toList();
    
    return formattedWords.join(' ');
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.all(
        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
      ),
      child: Container(
        width: ResponsiveUtils.isMobile(context)
            ? MediaQuery.of(context).size.width * 0.95
            : MediaQuery.of(context).size.width * 0.6,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        padding: EdgeInsets.all(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
        ),
        decoration: BoxDecoration(
          color: AppTheme.discoveryPopupBackground,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
        ),
        child: Stack(
          children: [
            Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.deviceName,
                    style: AppTextStyles.h4(color: AppTheme.textColor),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.close,
                    color: AppTheme.textColor,
                  ),
                      onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                ),
              ],
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            // Capabilities content
            Flexible(
              child: SingleChildScrollView(
                child: _buildCapabilitiesContent(),
              ),
            ),
            if (_error != null)
              Padding(
                padding: EdgeInsets.only(
                  top: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s8,
                  ),
                ),
                child: Text(
                  _error!,
                  style: AppTextStyles.bodySmall(color: Colors.red),
                    ),
                  ),
              ],
            ),
            // Loading overlay
            if (_isLoading)
              Positioned.fill(
                child: AbsorbPointer(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(
                        ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
                      ),
                    ),
                    child: Center(
                      child: Container(
                        padding: EdgeInsets.all(
                          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.discoveryPopupBackground,
                          borderRadius: BorderRadius.circular(
                            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(
                                AppTheme.textColor,
                              ),
                            ),
                            SizedBox(
                              height: ResponsiveUtils.getResponsiveSpacing(
                                context,
                                AppSpacing.s16,
                              ),
                            ),
                            Text(
                              'Updating...',
                              style: AppTextStyles.body(color: AppTheme.textColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCapabilitiesContent() {
    if (widget.capabilities.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
          ),
          child: Text(
            'No capabilities available for this device',
            style: AppTextStyles.body(color: AppTheme.textColor),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widget.capabilities.entries.map((entry) {
        final domain = entry.key;
        final entities = entry.value;

        return Padding(
          padding: EdgeInsets.only(
            bottom: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s24,
            ),
          ),
          child: _buildDomainSection(domain, entities),
        );
      }).toList(),
    );
  }

  Widget _buildDomainSection(
    String domain,
    List<Map<String, dynamic>> entities,
  ) {
    // Get the first entity for this domain (primary entity)
    final primaryEntity = entities.first;
    final entityId = primaryEntity['entity_id']?.toString() ?? '';

    // Check entityId prefix to determine which controls to show
    if (entityId.startsWith('remote.')) {
      return _buildRemoteControls(entityId, primaryEntity);
    } else if (entityId.startsWith('media_player.')) {
      return _buildMediaPlayerControls(entityId, primaryEntity);
    } else if (entityId.startsWith('light.')) {
      return _buildLightControls(entityId, primaryEntity);
    } else if (entityId.startsWith('switch.')) {
      // For switch entities, show SwitchWidget for all entities
      return _buildSwitchControlsForAll(entities);
    } else if (entityId.startsWith('fan.')) {
      return _buildFanControls(entityId, primaryEntity);
    } else if (entityId.startsWith('cover.')) {
      return _buildCoverControls(entityId, primaryEntity);
    } else if (entityId.startsWith('climate.')) {
      return _buildClimateControls(entityId, primaryEntity);
    } else {
      return _buildGenericControls(domain, entities);
    }
  }

  Widget _buildRemoteControls(
    String entityId,
    Map<String, dynamic> entity,
  ) {
    final viewModel = widget.viewModel;
    if (viewModel == null) {
      return Text(
        'Remote Controls',
        style: AppTextStyles.body(color: AppTheme.textColor)
            .copyWith(fontWeight: FontWeight.bold),
      );
    }

    // Get entity state to check current status and capabilities
    final state = viewModel.getEntityState(entityId);
        final attributes = state?['attributes'] as Map<String, dynamic>? ??
            entity['attributes'] as Map<String, dynamic>? ??
            {};

        // Get available commands from entity attributes
        // Check multiple possible locations for commands
        List<dynamic>? availableCommands;
        
        // Try different attribute names that might contain commands
        if (attributes.containsKey('commands')) {
          availableCommands = attributes['commands'] as List<dynamic>?;
        } else if (attributes.containsKey('command_list')) {
          availableCommands = attributes['command_list'] as List<dynamic>?;
        } else if (attributes.containsKey('available_commands')) {
          availableCommands = attributes['available_commands'] as List<dynamic>?;
        }
        
        // Also check entity registry data
        if ((availableCommands == null || availableCommands.isEmpty) &&
            entity.containsKey('attributes')) {
          final entityAttrs = entity['attributes'] as Map<String, dynamic>?;
          if (entityAttrs != null) {
            if (entityAttrs.containsKey('commands')) {
              availableCommands = entityAttrs['commands'] as List<dynamic>?;
            } else if (entityAttrs.containsKey('command_list')) {
              availableCommands = entityAttrs['command_list'] as List<dynamic>?;
            }
          }
        }
        
        // Common remote commands (default set)
        final commands = <Map<String, String>>[];

        if (availableCommands != null && availableCommands.isNotEmpty) {
          // Use commands from entity attributes
          for (final cmd in availableCommands) {
            String cmdStr;
            if (cmd is String) {
              cmdStr = cmd;
            } else if (cmd is Map) {
              // If command is a map, try to extract the command string
              cmdStr = cmd['command']?.toString() ?? 
                      cmd['key']?.toString() ?? 
                      cmd.toString();
            } else {
              cmdStr = cmd.toString();
            }
            
            commands.add({
              'name': _formatCommandName(cmdStr),
              'command': cmdStr,
              'icon': _getCommandIcon(cmdStr),
            });
          }
        } else {
          // Default commands for remote devices (fallback)
          commands.addAll([
            {
              'name': 'Power',
              'command': 'KEY_POWER',
              'icon': 'power_settings_new',
            },
            {
              'name': 'Play',
              'command': 'KEY_PLAY',
              'icon': 'play_arrow',
            },
            {
              'name': 'Pause',
              'command': 'KEY_PAUSE',
              'icon': 'pause',
            },
            {
              'name': 'Stop',
              'command': 'KEY_STOP',
              'icon': 'stop',
            },
            {
              'name': 'Previous',
              'command': 'KEY_PREVIOUS',
              'icon': 'skip_previous',
            },
            {
              'name': 'Next',
              'command': 'KEY_NEXT',
              'icon': 'skip_next',
            },
            {
              'name': 'Volume Up',
              'command': 'KEY_VOLUMEUP',
              'icon': 'volume_up',
            },
            {
              'name': 'Volume Down',
              'command': 'KEY_VOLUMEDOWN',
              'icon': 'volume_down',
            },
            {
              'name': 'Mute',
              'command': 'KEY_MUTE',
              'icon': 'volume_off',
            },
            {
              'name': 'Home',
              'command': 'KEY_HOME',
              'icon': 'home',
            },
            {
              'name': 'Back',
              'command': 'KEY_BACK',
              'icon': 'arrow_back',
            },
            {
              'name': 'Menu',
              'command': 'KEY_MENU',
              'icon': 'menu',
            },
          ]);
        }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Remote Controls',
          style: AppTextStyles.body(color: AppTheme.textColor)
              .copyWith(fontWeight: FontWeight.bold),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        Wrap(
          spacing: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
          runSpacing: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s12,
          ),
          children: commands.map((cmd) {
            return _buildCommandButton(
              icon: cmd['icon']!,
              label: cmd['name']!,
              onTap: () => _sendRemoteCommand(entityId, cmd['command']!),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildMediaPlayerControls(
    String entityId,
    Map<String, dynamic> entity,
  ) {
    final viewModel = widget.viewModel;
    if (viewModel == null) {
      return Text(
        'Media Player',
        style: AppTextStyles.body(color: AppTheme.textColor)
            .copyWith(fontWeight: FontWeight.bold),
      );
    }

    final state = viewModel.getEntityState(entityId);
    final attributes = state?['attributes'] as Map<String, dynamic>? ?? {};
    final mediaTitle = attributes['media_title']?.toString() ?? '';
    final mediaArtist = attributes['media_artist']?.toString() ?? '';
    final isPlaying = state?['state']?.toString() == 'playing';
    
    // Get supported features from attributes
    final supportedFeatures = attributes['supported_features'] as int? ?? 0;
    
    // Media Player feature flags (from Home Assistant)
    // These are bit flags, so we check if the bit is set
    final bool supportsPlay = (supportedFeatures & 1) != 0;      // SUPPORT_PLAY
    final bool supportsPause = (supportedFeatures & 2) != 0;     // SUPPORT_PAUSE
    final bool supportsStop = (supportedFeatures & 4) != 0;     // SUPPORT_STOP
    final bool supportsPreviousTrack = (supportedFeatures & 8) != 0;  // SUPPORT_PREVIOUS_TRACK
    final bool supportsNextTrack = (supportedFeatures & 16) != 0;    // SUPPORT_NEXT_TRACK
    final bool supportsVolumeMute = (supportedFeatures & 64) != 0;   // SUPPORT_VOLUME_MUTE
    final bool supportsVolumeStep = (supportedFeatures & 128) != 0;  // SUPPORT_VOLUME_STEP

    // Collect all supported controls into a list
    final List<Widget> controlButtons = [];
    
    // Play/Pause button (always shown if either is supported)
    if (supportsPlay || supportsPause) {
      controlButtons.add(
        _buildCommandButton(
          icon: isPlaying ? 'pause' : 'play_arrow',
          label: isPlaying ? 'Pause' : 'Play',
          onTap: () => _callMediaPlayerService(
            entityId,
            isPlaying ? 'media_pause' : 'media_play',
          ),
          width: 90,
          height: 90,
        ),
      );
    }
    
    // Previous track
    if (supportsPreviousTrack) {
      controlButtons.add(
        _buildCommandButton(
          icon: 'skip_previous',
          label: 'Previous',
          onTap: () => _callMediaPlayerService(entityId, 'media_previous_track'),
          width: 90,
          height: 90,
        ),
      );
    }
    
    // Stop
    if (supportsStop) {
      controlButtons.add(
        _buildCommandButton(
          icon: 'stop',
          label: 'Stop',
          onTap: () => _callMediaPlayerService(entityId, 'media_stop'),
          width: 90,
          height: 90,
        ),
      );
    }
    
    // Next track
    if (supportsNextTrack) {
      controlButtons.add(
        _buildCommandButton(
          icon: 'skip_next',
          label: 'Next',
          onTap: () => _callMediaPlayerService(entityId, 'media_next_track'),
          width: 90,
          height: 90,
        ),
      );
    }
    
    // Power button (always shown)
    controlButtons.add(
      _buildCommandButton(
        icon: 'power_settings_new',
        label: 'Power',
        onTap: () => _callMediaPlayerService(entityId, 'turn_off'),
        width: 90,
        height: 90,
      ),
    );
    
    // Volume controls
    if (supportsVolumeStep) {
      controlButtons.add(
        _buildCommandButton(
          icon: 'volume_down',
          label: 'Vol Down',
          onTap: () => _callMediaPlayerService(entityId, 'volume_down'),
          width: 90,
          height: 90,
        ),
      );
    }
    
    if (supportsVolumeMute) {
      controlButtons.add(
        _buildCommandButton(
          icon: 'volume_mute',
          label: 'Mute',
          onTap: () => _callMediaPlayerService(entityId, 'volume_mute'),
          width: 90,
          height: 90,
        ),
      );
    }
    
    if (supportsVolumeStep) {
      controlButtons.add(
        _buildCommandButton(
          icon: 'volume_up',
          label: 'Vol Up',
          onTap: () => _callMediaPlayerService(entityId, 'volume_up'),
          width: 90,
          height: 90,
        ),
      );
    }

    // Group controls into rows of 3
    final List<Widget> controlRows = [];
    for (int i = 0; i < controlButtons.length; i += 3) {
      final rowControls = controlButtons.sublist(
        i,
        i + 3 > controlButtons.length ? controlButtons.length : i + 3,
      );
      
      // If row has less than 3 items, add empty spaces to maintain alignment
      while (rowControls.length < 3) {
        rowControls.add(SizedBox.shrink());
      }
      
      controlRows.add(
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: rowControls,
        ),
      );
      
      // Add spacing between rows (except for the last row)
      if (i + 3 < controlButtons.length) {
        controlRows.add(
          SizedBox(
            height: ResponsiveUtils.getResponsiveSpacing(
              context,
              AppSpacing.s12,
            ),
          ),
        );
      }
    }

    return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Media Player',
              style: AppTextStyles.body(color: AppTheme.textColor)
                  .copyWith(fontWeight: FontWeight.bold),
            ),
            if (mediaTitle.isNotEmpty || mediaArtist.isNotEmpty) ...[
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s8,
                ),
              ),
              Container(
                padding: EdgeInsets.all(
                  ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
                ),
                decoration: BoxDecoration(
                  color: AppTheme.serverCardBackground,
                  borderRadius: BorderRadius.circular(
                    ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (mediaTitle.isNotEmpty)
                      Text(
                        mediaTitle,
                        style: AppTextStyles.body(color: AppTheme.textColor),
                      ),
                    if (mediaArtist.isNotEmpty) ...[
                      SizedBox(
                        height: ResponsiveUtils.getResponsiveSpacing(
                          context,
                          AppSpacing.s4,
                        ),
                      ),
                      Text(
                        mediaArtist,
                        style: AppTextStyles.bodySmall(
                          color: AppTheme.textColor.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            ...controlRows,
          ],
        );
  }

  Widget _buildLightControls(
    String entityId,
    Map<String, dynamic> entity,
  ) {
    final viewModel = widget.viewModel;
    if (viewModel == null) {
      return Text(
        'Light Controls',
        style: AppTextStyles.body(color: AppTheme.textColor)
            .copyWith(fontWeight: FontWeight.bold),
      );
    }

    // Wrap in ListenableBuilder to listen to viewModel changes
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, child) {
    final state = viewModel.getEntityState(entityId);
    final isOn = state?['state']?.toString() == 'on';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Light Controls',
              style: AppTextStyles.body(color: AppTheme.textColor)
                  .copyWith(fontWeight: FontWeight.bold),
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Expanded(
                  child: SwitchWidget(
                    icon: Icon(
                      isOn ? Icons.lightbulb : Icons.lightbulb_outline,
                      size: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s32,
                      ),
                      color: isOn
                          ? AppTheme.switchOnIconColor
                          : AppTheme.switchOffIconColor,
                    ),
                    title: isOn ? 'On' : 'Off',
                    text: isOn ? 'on' : 'off',
                    isOn: isOn,
                    onChanged: (value) {
                      _callService(
                    'light',
                        value ? 'turn_on' : 'turn_off',
                    entityId,
                      );
                    },
                    backgroundColor: isOn
                        ? AppTheme.switchOnBackgroundColor
                        : AppTheme.switchOffBackgroundColor,
                    borderColor: isOn
                        ? AppTheme.switchOnBorderColor
                        : AppTheme.switchOffBorderColor,
                    borderWidth: 1.0,
                    titleColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    textColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    removeOuterPadding: true,
                  ),
                ),
                SizedBox(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s12,
                  ),
                ),
                Expanded(
                  child: ToggleWidget(
                    icon: Icon(
                      Icons.sync,
                      size: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s32,
                      ),
                      color: isOn
                          ? AppTheme.switchOnIconColor
                          : AppTheme.switchOffIconColor,
                    ),
                    title: 'Toggle',
                    text: isOn ? 'on' : 'off',
                    isOn: isOn,
                    onToggle: () {
                      _callService('light', 'toggle', entityId);
                    },
                    backgroundColor: isOn
                        ? AppTheme.switchOnBackgroundColor
                        : AppTheme.switchOffBackgroundColor,
                    borderColor: isOn
                        ? AppTheme.switchOnBorderColor
                        : AppTheme.switchOffBorderColor,
                    borderWidth: 1.0,
                    titleColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    textColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    removeOuterPadding: true,
                  ),
                ),
              ],
            ),
          ],
        );
      },
        );
  }

  Widget _buildSwitchControlsForAll(
    List<Map<String, dynamic>> entities,
  ) {
    final viewModel = widget.viewModel;
    if (viewModel == null) {
      return Text(
        'Switch Controls',
        style: AppTextStyles.body(color: AppTheme.textColor)
            .copyWith(fontWeight: FontWeight.bold),
      );
    }

    // Wrap in ListenableBuilder to listen to viewModel changes
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Switch Controls',
          style: AppTextStyles.body(color: AppTheme.textColor)
              .copyWith(fontWeight: FontWeight.bold),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s16,
          ),
        ),
            // Show SwitchWidget and ToggleWidget for each switch entity
            ...entities.map((entity) {
              final entityId = entity['entity_id']?.toString() ?? '';
              final state = viewModel.getEntityState(entityId);
              final isOn = state?['state']?.toString() == 'on';
              final friendlyName = entity['name']?.toString() ?? 
                                  state?['attributes']?['friendly_name']?.toString();
              final entityName = _formatEntityName(entityId, friendlyName, widget.deviceName);

              return Padding(
                padding: EdgeInsets.only(
                  bottom: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s16,
                  ),
                ),
                child: Row(
          children: [
                    // SwitchWidget for on/off control
            Expanded(
              child: SwitchWidget(
                icon: Icon(
                  isOn ? Icons.toggle_on : Icons.toggle_off,
                  size: ResponsiveUtils.getResponsiveIconSize(context, 32),
                  color: isOn
                      ? AppTheme.switchOnIconColor
                      : AppTheme.switchOffIconColor,
                ),
                title: entityName,
                text: isOn ? 'on' : 'off',
                isOn: isOn,
                        onChanged: _isLoading ? (value) {} : (value) {
                  _callService(
                    'switch',
                    value ? 'turn_on' : 'turn_off',
                    entityId,
                  );
                },
                backgroundColor: isOn
                    ? AppTheme.switchOnBackgroundColor
                    : AppTheme.switchOffBackgroundColor,
                borderColor: isOn
                    ? AppTheme.switchOnBorderColor
                    : AppTheme.switchOffBorderColor,
                borderWidth: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s2,
                ),
                titleColor: isOn
                    ? AppTheme.switchOnTextColor
                    : AppTheme.switchOffTextColor,
                textColor: isOn
                    ? AppTheme.switchOnTextColor
                    : AppTheme.switchOffTextColor,
                        removeOuterPadding: false,
              ),
            ),
            SizedBox(
              width: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s12,
              ),
            ),
                    // ToggleWidget for toggle control
            Expanded(
                      child: ToggleWidget(
                icon: Icon(
                  Icons.sync,
                  size: ResponsiveUtils.getResponsiveIconSize(context, 32),
                  color: isOn
                      ? AppTheme.switchOnIconColor
                      : AppTheme.switchOffIconColor,
                ),
                title: 'Toggle',
                text: isOn ? 'on' : 'off',
                isOn: isOn,
                        onToggle: _isLoading ? () {} : () {
                  _callService('switch', 'toggle', entityId);
                },
                backgroundColor: isOn
                    ? AppTheme.switchOnBackgroundColor
                    : AppTheme.switchOffBackgroundColor,
                borderColor: isOn
                    ? AppTheme.switchOnBorderColor
                    : AppTheme.switchOffBorderColor,
                borderWidth: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s2,
                ),
                titleColor: isOn
                    ? AppTheme.switchOnTextColor
                    : AppTheme.switchOffTextColor,
                textColor: isOn
                    ? AppTheme.switchOnTextColor
                    : AppTheme.switchOffTextColor,
                        removeOuterPadding: false,
              ),
            ),
          ],
        ),
              );
            }).toList(),
          ],
        );
      },
    );
  }

  Widget _buildSwitchControls(
    String entityId,
    Map<String, dynamic> entity,
  ) {
    final viewModel = widget.viewModel;
    if (viewModel == null) {
      return Text(
        'Switch Controls',
        style: AppTextStyles.body(color: AppTheme.textColor)
            .copyWith(fontWeight: FontWeight.bold),
      );
    }

    final state = viewModel.getEntityState(entityId);
    final isOn = state?['state']?.toString() == 'on';
    final friendlyName = entity['name']?.toString() ?? 
                        state?['attributes']?['friendly_name']?.toString();
    final entityName = _formatEntityName(entityId, friendlyName, widget.deviceName);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Switch Controls',
          style: AppTextStyles.body(color: AppTheme.textColor)
              .copyWith(fontWeight: FontWeight.bold),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s16,
          ),
        ),
        SwitchWidget(
          icon: Icon(
            isOn ? Icons.toggle_on : Icons.toggle_off,
            size: ResponsiveUtils.getResponsiveIconSize(context, 32),
            color: isOn
                ? AppTheme.switchOnIconColor
                : AppTheme.switchOffIconColor,
          ),
          title: entityName,
          text: isOn ? 'on' : 'off',
          isOn: isOn,
          onChanged: (value) {
            _callService(
              'switch',
              value ? 'turn_on' : 'turn_off',
              entityId,
            );
          },
          backgroundColor: isOn
              ? AppTheme.switchOnBackgroundColor
              : AppTheme.switchOffBackgroundColor,
          borderColor: isOn
              ? AppTheme.switchOnBorderColor
              : AppTheme.switchOffBorderColor,
          borderWidth: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s2,
          ),
          titleColor: isOn
              ? AppTheme.switchOnTextColor
              : AppTheme.switchOffTextColor,
          textColor: isOn
              ? AppTheme.switchOnTextColor
              : AppTheme.switchOffTextColor,
          removeOuterPadding: false,
        ),
      ],
    );
  }

  Widget _buildFanControls(
    String entityId,
    Map<String, dynamic> entity,
  ) {
    final viewModel = widget.viewModel;
    if (viewModel == null) {
      return Text(
        'Fan Controls',
        style: AppTextStyles.body(color: AppTheme.textColor)
            .copyWith(fontWeight: FontWeight.bold),
      );
    }

    // Wrap in ListenableBuilder to listen to viewModel changes
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, child) {
    final state = viewModel.getEntityState(entityId);
    final isOn = state?['state']?.toString() == 'on';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Fan Controls',
              style: AppTextStyles.body(color: AppTheme.textColor)
                  .copyWith(fontWeight: FontWeight.bold),
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildCommandButton(
                  icon: isOn ? 'air' : 'air_outlined',
                  label: isOn ? 'On' : 'Off',
                  onTap: () => _callService(
                    'fan',
                    isOn ? 'turn_off' : 'turn_on',
                    entityId,
                  ),
                ),
                _buildCommandButton(
                  icon: 'sync',
                  label: 'Toggle',
                  onTap: () => _callService('fan', 'toggle', entityId),
                ),
              ],
            ),
          ],
        );
      },
        );
  }

  Widget _buildCoverControls(
    String entityId,
    Map<String, dynamic> entity,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Cover Controls',
          style: AppTextStyles.body(color: AppTheme.textColor)
              .copyWith(fontWeight: FontWeight.bold),
        ),
        SizedBox(
          height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _buildCommandButton(
              icon: 'arrow_upward',
              label: 'Open',
              onTap: () => _callService('cover', 'open_cover', entityId),
            ),
            _buildCommandButton(
              icon: 'stop',
              label: 'Stop',
              onTap: () => _callService('cover', 'stop_cover', entityId),
            ),
            _buildCommandButton(
              icon: 'arrow_downward',
              label: 'Close',
              onTap: () => _callService('cover', 'close_cover', entityId),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildClimateControls(
    String entityId,
    Map<String, dynamic> entity,
  ) {
    final viewModel = widget.viewModel;
    if (viewModel == null) {
      return Text(
        'Climate Controls',
        style: AppTextStyles.body(color: AppTheme.textColor)
            .copyWith(fontWeight: FontWeight.bold),
      );
    }

    // Wrap in ListenableBuilder to listen to viewModel changes
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, child) {
    final state = viewModel.getEntityState(entityId);
    final temperature = state?['attributes']?['temperature']?.toString() ??
        state?['state']?.toString() ??
        'N/A';

    return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Climate Controls',
              style: AppTextStyles.body(color: AppTheme.textColor)
                  .copyWith(fontWeight: FontWeight.bold),
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s8,
              ),
            ),
            Text(
              'Temperature: $temperature°',
              style: AppTextStyles.body(color: AppTheme.textColor),
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildCommandButton(
                  icon: 'arrow_upward',
                  label: 'Heat',
                  onTap: () => _callService(
                    'climate',
                    'set_temperature',
                    entityId,
                    {'temperature': 25},
                  ),
                ),
                _buildCommandButton(
                  icon: 'arrow_downward',
                  label: 'Cool',
                  onTap: () => _callService(
                    'climate',
                    'set_temperature',
                    entityId,
                    {'temperature': 20},
                  ),
                ),
              ],
            ),
          ],
        );
      },
        );
  }

  Widget _buildGenericControls(
    String domain,
    List<Map<String, dynamic>> entities,
  ) {
    // For each entity, build controls based on its state and attributes
    final viewModel = widget.viewModel;
    if (viewModel == null) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: entities.map((entity) {
        final entityId = entity['entity_id']?.toString() ?? '';
          final entityName = _formatEntityName(entityId, null, widget.deviceName);
          return Padding(
            padding: EdgeInsets.only(
              bottom: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            child: Text(
              entityName,
              style: AppTextStyles.body(color: AppTheme.textColor)
                  .copyWith(fontWeight: FontWeight.bold),
            ),
          );
        }).toList(),
      );
    }
    
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, child) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: entities.map((entity) {
            final entityId = entity['entity_id']?.toString() ?? '';
            
            // Format entity name properly
            final friendlyName = entity['name']?.toString() ?? 
                                (viewModel?.getEntityState(entityId))?['attributes']?['friendly_name']?.toString();
            final entityName = _formatEntityName(entityId, friendlyName, widget.deviceName);

        // Try to get viewModel from widget
        
        if (viewModel == null) {
          // Fallback: show entity info without controls
          return Padding(
            padding: EdgeInsets.only(
              bottom: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entityName,
                  style: AppTextStyles.body(color: AppTheme.textColor)
                      .copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          );
        }

        // Check if this is a switch entity - use SwitchWidget for switches
        if (entityId.startsWith('switch.')) {
          final state = viewModel.getEntityState(entityId);
          final isOn = state?['state']?.toString() == 'on';
          final friendlyName = entity['name']?.toString() ?? 
                              state?['attributes']?['friendly_name']?.toString();
          final displayName = _formatEntityName(entityId, friendlyName, widget.deviceName);
          
          return Padding(
            padding: EdgeInsets.only(
              bottom: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            child: Row(
              children: [
                // SwitchWidget for on/off control
                Expanded(
                  child: SwitchWidget(
                    icon: Icon(
                      isOn ? Icons.toggle_on : Icons.toggle_off,
                      size: ResponsiveUtils.getResponsiveIconSize(context, 32),
                      color: isOn
                          ? AppTheme.switchOnIconColor
                          : AppTheme.switchOffIconColor,
                    ),
                    title: displayName,
                    text: isOn ? 'on' : 'off',
                    isOn: isOn,
                    onChanged: _isLoading 
                        ? (value) {} 
                        : (value) {
                            _callService(
                              'switch',
                              value ? 'turn_on' : 'turn_off',
                              entityId,
                            );
                          },
                    backgroundColor: isOn
                        ? AppTheme.switchOnBackgroundColor
                        : AppTheme.switchOffBackgroundColor,
                    borderColor: isOn
                        ? AppTheme.switchOnBorderColor
                        : AppTheme.switchOffBorderColor,
                    borderWidth: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s2,
                    ),
                    titleColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    textColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    removeOuterPadding: false,
                  ),
                ),
                SizedBox(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s12,
                  ),
                ),
                // ToggleWidget for toggle control
                Expanded(
                  child: ToggleWidget(
                    icon: Icon(
                      Icons.sync,
                      size: ResponsiveUtils.getResponsiveIconSize(context, 32),
                      color: isOn
                          ? AppTheme.switchOnIconColor
                          : AppTheme.switchOffIconColor,
                    ),
                    title: 'Toggle',
                    text: isOn ? 'on' : 'off',
                    isOn: isOn,
                    onToggle: _isLoading ? () {} : () {
                      _callService('switch', 'toggle', entityId);
                    },
                    backgroundColor: isOn
                        ? AppTheme.switchOnBackgroundColor
                        : AppTheme.switchOffBackgroundColor,
                    borderColor: isOn
                        ? AppTheme.switchOnBorderColor
                        : AppTheme.switchOffBorderColor,
                    borderWidth: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s2,
                    ),
                    titleColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    textColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    removeOuterPadding: false,
                  ),
                ),
              ],
            ),
          );
        }

        // Check if this is a light entity - use SwitchWidget for lights
        if (entityId.startsWith('light.')) {
          final state = viewModel.getEntityState(entityId);
          final isOn = state?['state']?.toString() == 'on';
          final friendlyName = entity['name']?.toString() ?? 
                              state?['attributes']?['friendly_name']?.toString();
          final displayName = _formatEntityName(entityId, friendlyName, widget.deviceName);
          
          return Padding(
            padding: EdgeInsets.only(
              bottom: ResponsiveUtils.getResponsiveSpacing(
                context,
                AppSpacing.s16,
              ),
            ),
            child: Row(
              children: [
                // SwitchWidget for on/off control
                Expanded(
                  child: SwitchWidget(
                    icon: Icon(
                      isOn ? Icons.lightbulb : Icons.lightbulb_outline,
                      size: ResponsiveUtils.getResponsiveIconSize(context, 32),
                      color: isOn
                          ? AppTheme.switchOnIconColor
                          : AppTheme.switchOffIconColor,
                    ),
                    title: displayName,
                    text: isOn ? 'on' : 'off',
                    isOn: isOn,
                    onChanged: _isLoading 
                        ? (value) {} 
                        : (value) {
                            _callService(
                              'light',
                              value ? 'turn_on' : 'turn_off',
                              entityId,
                            );
                          },
                    backgroundColor: isOn
                        ? AppTheme.switchOnBackgroundColor
                        : AppTheme.switchOffBackgroundColor,
                    borderColor: isOn
                        ? AppTheme.switchOnBorderColor
                        : AppTheme.switchOffBorderColor,
                    borderWidth: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s2,
                    ),
                    titleColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    textColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    removeOuterPadding: false,
                  ),
                ),
                SizedBox(
                  width: ResponsiveUtils.getResponsiveSpacing(
                    context,
                    AppSpacing.s12,
                  ),
                ),
                // ToggleWidget for toggle control
                Expanded(
                  child: ToggleWidget(
                    icon: Icon(
                      Icons.sync,
                      size: ResponsiveUtils.getResponsiveIconSize(context, 32),
                      color: isOn
                          ? AppTheme.switchOnIconColor
                          : AppTheme.switchOffIconColor,
                    ),
                    title: 'Toggle',
                    text: isOn ? 'on' : 'off',
                    isOn: isOn,
                    onToggle: _isLoading ? () {} : () {
                      _callService('light', 'toggle', entityId);
                    },
                    backgroundColor: isOn
                        ? AppTheme.switchOnBackgroundColor
                        : AppTheme.switchOffBackgroundColor,
                    borderColor: isOn
                        ? AppTheme.switchOnBorderColor
                        : AppTheme.switchOffBorderColor,
                    borderWidth: ResponsiveUtils.getResponsiveSpacing(
                      context,
                      AppSpacing.s2,
                    ),
                    titleColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    textColor: isOn
                        ? AppTheme.switchOnTextColor
                        : AppTheme.switchOffTextColor,
                    removeOuterPadding: false,
                  ),
                ),
              ],
            ),
          );
        }

        final state = viewModel.getEntityState(entityId);
        final attributes = state?['attributes'] as Map<String, dynamic>? ??
            entity['attributes'] as Map<String, dynamic>? ??
            {};
        final currentState = state?['state']?.toString() ?? 'unknown';
        final isOn = currentState == 'on' || currentState == 'active';
        final isOff = currentState == 'off' || currentState == 'inactive';

        // Determine what controls to show based on entity state and attributes
        final controls = <Widget>[];

        // Don't add grey command buttons for switch/light entities - they already have theme-based widgets above
        // Only add controls for other entity types that support on/off/toggle
        if ((isOn || isOff || currentState == 'unknown') && 
            !entityId.startsWith('switch.') && 
            !entityId.startsWith('light.')) {
          controls.addAll([
            _buildCommandButton(
              icon: isOn ? 'toggle_on' : 'toggle_off',
              label: isOn ? 'On' : 'Off',
              onTap: () => _callService(
                domain,
                isOn ? 'turn_off' : 'turn_on',
                entityId,
              ),
            ),
            _buildCommandButton(
              icon: 'sync',
              label: 'Toggle',
              onTap: () => _callService(domain, 'toggle', entityId),
            ),
          ]);
        }

        // Check for numeric attributes that might be controllable
        if (attributes.containsKey('value') || 
            attributes.containsKey('level') ||
            attributes.containsKey('position')) {
          // Could add a slider here if needed
        }

            // If no specific controls, show entity info with state
            // For sensors and other read-only entities, just show the formatted name and state
        if (controls.isEmpty) {
              // Don't add controls, just show the name and state in the main display
        }

        return Padding(
              padding: EdgeInsets.only(
                bottom: ResponsiveUtils.getResponsiveSpacing(
                  context,
                  AppSpacing.s16,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entityName,
                    style: AppTextStyles.body(color: AppTheme.textColor)
                        .copyWith(fontWeight: FontWeight.bold),
                  ),
                  if (currentState != 'unknown') ...[
                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s8,
                      ),
                    ),
                    Text(
                      currentState,
                      style: AppTextStyles.bodySmall(
                        color: AppTheme.textColor.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                  if (controls.isNotEmpty) ...[
                    SizedBox(
                      height: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s12,
                      ),
                    ),
                    Wrap(
                      spacing: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s12,
                      ),
                      runSpacing: ResponsiveUtils.getResponsiveSpacing(
                        context,
                        AppSpacing.s12,
                      ),
                      children: controls,
                    ),
                  ],
                ],
              ),
            );
      }).toList(),
        );
      },
    );
  }

  Widget _buildCommandButton({
    required String icon,
    required String label,
    required VoidCallback onTap,
    double? width,
    double? height,
  }) {
    return Opacity(
      opacity: _isLoading ? 0.5 : 1.0,
      child: GestureDetector(
      onTap: _isLoading ? null : onTap,
      child: Container(
        width: width,
        height: height,
        constraints: width == null && height == null
            ? BoxConstraints(
                minWidth: ResponsiveUtils.isMobile(context) ? 60 : 70,
                maxWidth: ResponsiveUtils.isMobile(context) ? 80 : 90,
              )
            : null,
        padding: EdgeInsets.symmetric(
          vertical: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s12,
          ),
          horizontal: ResponsiveUtils.getResponsiveSpacing(
            context,
            AppSpacing.s8,
          ),
        ),
        decoration: BoxDecoration(
          color: AppTheme.serverCardBackground,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
          ),
          border: Border.all(
            color: AppTheme.textColor.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _getIconData(icon),
              color: AppTheme.textColor,
              size: ResponsiveUtils.getResponsiveIconSize(context, 20),
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s4),
            ),
            Flexible(
              child: Text(
                label,
                style: AppTextStyles.bodySmall(color: AppTheme.textColor),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  IconData _getIconData(String iconName) {
    switch (iconName) {
      case 'power_settings_new':
        return Icons.power_settings_new;
      case 'play_arrow':
        return Icons.play_arrow;
      case 'pause':
        return Icons.pause;
      case 'stop':
        return Icons.stop;
      case 'skip_previous':
        return Icons.skip_previous;
      case 'skip_next':
        return Icons.skip_next;
      case 'volume_up':
        return Icons.volume_up;
      case 'volume_down':
        return Icons.volume_down;
      case 'volume_mute':
        return Icons.volume_off;
      case 'lightbulb':
        return Icons.lightbulb;
      case 'lightbulb_outline':
        return Icons.lightbulb_outline;
      case 'toggle_on':
        return Icons.toggle_on;
      case 'toggle_off':
        return Icons.toggle_off;
      case 'sync':
        return Icons.sync;
      case 'air':
        return Icons.air;
      case 'air_outlined':
        return Icons.air_outlined;
      case 'arrow_upward':
        return Icons.arrow_upward;
      case 'arrow_downward':
        return Icons.arrow_downward;
      case 'home':
        return Icons.home;
      case 'arrow_back':
        return Icons.arrow_back;
      case 'menu':
        return Icons.menu;
      default:
        return Icons.device_unknown;
    }
  }

  Future<void> _sendRemoteCommand(String entityId, String command) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final loginViewModel = Provider.of<LoginViewModel>(
        context,
        listen: false,
      );
      final tokenData = await loginViewModel.getStoredTokenData();

      if (tokenData == null) {
        setState(() {
          _error = 'No access token available';
          _isLoading = false;
        });
        return;
      }

      final accessToken = tokenData['access_token'] as String;
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) {
        setState(() {
          _error = 'Failed to connect';
          _isLoading = false;
        });
        return;
      }

      // For remote entities, commands are sent as a list
      final response = await websocket.callService(
        'remote',
        'send_command',
        {
          'entity_id': entityId,
          'command': [command], // Commands are sent as a list
        },
      );

      if (response != null && response['success'] == true) {
        setState(() {
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = 'Failed to send command';
          _isLoading = false;
        });
      }

      websocket.disconnect();
    } catch (e) {
      setState(() {
        _error = 'Error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  Future<void> _callMediaPlayerService(
    String entityId,
    String service,
  ) async {
    await _callService('media_player', service, entityId);
  }

  Future<void> _callService(
    String domain,
    String service,
    String entityId, [
    Map<String, dynamic>? additionalData,
  ]) async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // Use viewModel's WebSocket connection if available, otherwise create a new one
      if (widget.viewModel != null) {
        // Ensure WebSocket is connected
        if (!widget.viewModel!.isWebSocketConnected) {
          await widget.viewModel!.initializeWebSocketConnection();
        }
        
        // Use viewModel's WebSocket to call the service
      final loginViewModel = Provider.of<LoginViewModel>(
        context,
        listen: false,
      );
      final tokenData = await loginViewModel.getStoredTokenData();

      if (tokenData == null) {
        setState(() {
          _error = 'No access token available';
          _isLoading = false;
        });
        return;
      }

        // Get the WebSocket from viewModel (we'll need to access it via reflection or add a method)
        // For now, let's use the existing approach but ensure we wait for state updates
      final accessToken = tokenData['access_token'] as String;
      final websocket = HomeAssistantWebSocket();
      final connected = await websocket.connect(accessToken);

      if (!connected) {
        setState(() {
          _error = 'Failed to connect';
          _isLoading = false;
        });
        return;
      }

      final serviceData = <String, dynamic>{
        'entity_id': entityId,
        if (additionalData != null) ...additionalData,
      };

      final response = await websocket.callService(
        domain,
        service,
        serviceData,
      );

        websocket.disconnect();

      if (response != null && response['success'] == true) {
          // Wait for Home Assistant to process the state change
          // Then refresh states multiple times to ensure we get the updated state
          await Future.delayed(const Duration(milliseconds: 500));
          await widget.viewModel!.refreshStates();
          
          // Check state and refresh again if needed (with retries)
          for (int i = 0; i < 3; i++) {
            await Future.delayed(const Duration(milliseconds: 300));
            await widget.viewModel!.refreshStates();
          }

          setState(() {
            _isLoading = false;
          });
        } else {
          setState(() {
            _error = 'Failed to call service';
            _isLoading = false;
          });
        }
      } else {
        // Fallback: create new WebSocket connection
        final loginViewModel = Provider.of<LoginViewModel>(
          context,
          listen: false,
        );
        final tokenData = await loginViewModel.getStoredTokenData();

        if (tokenData == null) {
        setState(() {
            _error = 'No access token available';
          _isLoading = false;
        });
          return;
        }

        final accessToken = tokenData['access_token'] as String;
        final websocket = HomeAssistantWebSocket();
        final connected = await websocket.connect(accessToken);

        if (!connected) {
          setState(() {
            _error = 'Failed to connect';
            _isLoading = false;
          });
          return;
        }

        final serviceData = <String, dynamic>{
          'entity_id': entityId,
          if (additionalData != null) ...additionalData,
        };

        final response = await websocket.callService(
          domain,
          service,
          serviceData,
        );

      websocket.disconnect();

        if (response != null && response['success'] == true) {
          setState(() {
            _isLoading = false;
          });
        } else {
          setState(() {
            _error = 'Failed to call service';
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      setState(() {
        _error = 'Error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  String _formatCommandName(String command) {
    // Convert KEY_COMMAND to "Command" format
    if (command.startsWith('KEY_')) {
      final name = command.substring(4).toLowerCase();
      return name.split('_').map((word) {
        return word.isEmpty
            ? ''
            : word[0].toUpperCase() + word.substring(1);
      }).join(' ');
    }
    return command;
  }

  String _getCommandIcon(String command) {
    final cmdLower = command.toLowerCase();
    if (cmdLower.contains('power')) return 'power_settings_new';
    if (cmdLower.contains('play')) return 'play_arrow';
    if (cmdLower.contains('pause')) return 'pause';
    if (cmdLower.contains('stop')) return 'stop';
    if (cmdLower.contains('previous') || cmdLower.contains('prev')) {
      return 'skip_previous';
    }
    if (cmdLower.contains('next')) return 'skip_next';
    if (cmdLower.contains('volumeup') || cmdLower.contains('vol_up')) {
      return 'volume_up';
    }
    if (cmdLower.contains('volumedown') || cmdLower.contains('vol_down')) {
      return 'volume_down';
    }
    if (cmdLower.contains('mute')) return 'volume_off';
    if (cmdLower.contains('home')) return 'home';
    if (cmdLower.contains('back')) return 'arrow_back';
    if (cmdLower.contains('menu')) return 'menu';
    return 'device_unknown';
  }
}


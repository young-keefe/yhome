import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/responsive_utils.dart';

class AddDeviceMethodDialog extends StatefulWidget {
  const AddDeviceMethodDialog({super.key});

  @override
  State<AddDeviceMethodDialog> createState() => _AddDeviceMethodDialogState();
}

class _AddDeviceMethodDialogState extends State<AddDeviceMethodDialog> {
  String? _selectedMethod;
  final TextEditingController _ipController = TextEditingController();

  @override
  void dispose() {
    _ipController.dispose();
    super.dispose();
  }

  bool _isValidIP(String ip) {
    final ipPattern = RegExp(
      r'^(\d{1,3}\.){3}\d{1,3}$',
    );
    if (!ipPattern.hasMatch(ip)) {
      return false;
    }

    final parts = ip.split('.');
    for (final part in parts) {
      final num = int.tryParse(part);
      if (num == null || num < 0 || num > 255) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDarkMode = AppTheme.isDarkMode;

    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        width: screenWidth * 0.85,
        padding: EdgeInsets.all(
          ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
        ),
        decoration: BoxDecoration(
          color: AppTheme.discoveryPopupBackground,
          borderRadius: BorderRadius.circular(
            ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Title
            Text(
              'Add Device',
              style: AppTextStyles.h4(color: AppTheme.textColor).copyWith(
                fontSize: ResponsiveUtils.getResponsiveFontSize(context, 20),
              ),
            ),
            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
            ),

            // Manual option
            RadioListTile<String>(
              title: Text(
                'Manual (WiZ based)',
                style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                ),
              ),
              value: 'manual',
              groupValue: _selectedMethod,
              activeColor: AppTheme.popupButtonColor,
              onChanged: (value) {
                setState(() {
                  _selectedMethod = value;
                });
              },
            ),

            // IP Address input (only shown when Manual is selected)
            if (_selectedMethod == 'manual') ...[
              SizedBox(
                height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
              ),
              TextField(
                controller: _ipController,
                style: AppTextStyles.body(color: AppTheme.textColor),
                decoration: InputDecoration(
                  labelText: 'IP Address',
                  labelStyle: AppTextStyles.body(
                    color: AppTheme.textColor.withOpacity(0.6),
                  ),
                  hintText: 'e.g., 192.168.1.2',
                  hintStyle: AppTextStyles.body(
                    color: AppTheme.textColor.withOpacity(0.4),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                    ),
                    borderSide: BorderSide(color: AppTheme.textColor.withOpacity(0.3)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                    ),
                    borderSide: BorderSide(color: AppTheme.textColor.withOpacity(0.3)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s8),
                    ),
                    borderSide: BorderSide(color: AppTheme.popupButtonColor),
                  ),
                ),
                keyboardType: TextInputType.number,
              ),
            ],

            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s16),
            ),

            // Auto option
            RadioListTile<String>(
              title: Text(
                'Auto (Zigbee based)',
                style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
                  fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                ),
              ),
              value: 'auto',
              groupValue: _selectedMethod,
              activeColor: AppTheme.popupButtonColor,
              onChanged: (value) {
                setState(() {
                  _selectedMethod = value;
                });
              },
            ),

            SizedBox(
              height: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
            ),

            // Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Cancel',
                    style: AppTextStyles.body(color: AppTheme.textColor).copyWith(
                      fontSize: ResponsiveUtils.getResponsiveFontSize(context, 16),
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: _selectedMethod == null
                      ? null
                      : () {
                          if (_selectedMethod == 'manual') {
                            if (_ipController.text.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Please enter IP address'),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                              return;
                            }
                            if (!_isValidIP(_ipController.text)) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Please enter a valid IP address'),
                                  backgroundColor: Colors.orange,
                                ),
                              );
                              return;
                            }
                          }
                          Navigator.of(context).pop({
                            'method': _selectedMethod,
                            'ip': _ipController.text,
                          });
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.popupButtonColor,
                    foregroundColor: AppTheme.textColor,
                    padding: EdgeInsets.symmetric(
                      horizontal: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s24),
                      vertical: ResponsiveUtils.getResponsiveSpacing(context, AppSpacing.s12),
                    ),
                  ),
                  child: Text(
                    'Continue',
                    style: AppTextStyles.body(color: AppTheme.textColor),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}


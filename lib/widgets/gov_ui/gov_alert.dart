import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

enum GovAlertType { info, success, warning, error }

class GovAlert extends StatelessWidget {
  final String title;
  final String? subtitle;
  final GovAlertType type;
  final IconData? icon;
  final VoidCallback? onClose;

  const GovAlert({
    super.key,
    required this.title,
    this.subtitle,
    this.type = GovAlertType.info,
    this.icon,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color primaryColor;
    Color bgColor;
    IconData alertIcon;

    switch (type) {
      case GovAlertType.success:
        primaryColor = AppColors.success;
        bgColor = isDark
            ? primaryColor.withValues(alpha: 0.1)
            : AppColors.successLight;
        alertIcon = icon ?? Icons.check_circle;
        break;
      case GovAlertType.warning:
        primaryColor = AppColors.warning;
        bgColor = isDark
            ? primaryColor.withValues(alpha: 0.1)
            : AppColors.warningLight;
        alertIcon = icon ?? Icons.warning;
        break;
      case GovAlertType.error:
        primaryColor = AppColors.error;
        bgColor = isDark
            ? primaryColor.withValues(alpha: 0.1)
            : AppColors.error.withValues(alpha: 0.1);
        alertIcon = icon ?? Icons.error;
        break;
      case GovAlertType.info:
        primaryColor = isDark ? AppColors.govBlueSecondary : AppColors.govBlue;
        bgColor = isDark
            ? primaryColor.withValues(alpha: 0.1)
            : AppColors.govBlueLight;
        alertIcon = icon ?? Icons.info;
        break;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(4),
        border: Border(left: BorderSide(color: primaryColor, width: 4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(alertIcon, size: 20, color: primaryColor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: isDark ? AppColors.darkModeText : AppColors.darkText,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.darkModeSecondaryText
                          : AppColors.secondaryText,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (onClose != null)
            GestureDetector(
              onTap: onClose,
              child: Icon(
                Icons.close,
                size: 18,
                color: isDark
                    ? AppColors.darkModeSecondaryText
                    : AppColors.neutralGrey,
              ),
            ),
        ],
      ),
    );
  }
}

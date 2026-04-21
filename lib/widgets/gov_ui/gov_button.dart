import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

enum GovButtonStyle { primary, secondary, outline, text }

class GovButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final GovButtonStyle style;
  final bool fullWidth;
  final double? width;
  final bool isLoading;

  const GovButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.style = GovButtonStyle.primary,
    this.fullWidth = false,
    this.width,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark
        ? AppColors.govBlueSecondary
        : AppColors.govBlue;

    Widget child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (isLoading)
          const Padding(
            padding: EdgeInsets.only(right: 10),
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ),
          )
        else if (icon != null)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Icon(icon, size: 18),
          ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );

    ButtonStyle buttonStyle;

    switch (style) {
      case GovButtonStyle.primary:
        buttonStyle = ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        );
        break;
      case GovButtonStyle.secondary:
        buttonStyle = ElevatedButton.styleFrom(
          backgroundColor: isDark ? AppColors.surfaceDark2 : AppColors.bgLight,
          foregroundColor: primaryColor,
          elevation: 0,
          side: BorderSide(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        );
        break;
      case GovButtonStyle.outline:
        buttonStyle = OutlinedButton.styleFrom(
          foregroundColor: primaryColor,
          side: BorderSide(color: primaryColor, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        );
        break;
      case GovButtonStyle.text:
        buttonStyle = TextButton.styleFrom(
          foregroundColor: primaryColor,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        );
        break;
    }

    Widget finalButton = style == GovButtonStyle.outline
        ? OutlinedButton(
            onPressed: isLoading ? null : onPressed,
            style: buttonStyle,
            child: child,
          )
        : style == GovButtonStyle.text
        ? TextButton(
            onPressed: isLoading ? null : onPressed,
            style: buttonStyle,
            child: child,
          )
        : ElevatedButton(
            onPressed: isLoading ? null : onPressed,
            style: buttonStyle,
            child: child,
          );

    return SizedBox(
      width: fullWidth ? double.infinity : width,
      height: 44,
      child: finalButton,
    );
  }
}

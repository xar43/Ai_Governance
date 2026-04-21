import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

class ActionButtonRow extends StatelessWidget {
  final int upvotes;
  final int comments;
  final bool isUpvoted;

  const ActionButtonRow({
    super.key,
    required this.upvotes,
    required this.comments,
    this.isUpvoted = false,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).textTheme.bodyMedium?.color;

    return Row(
      children: [
        _buildAction(
          context,
          icon: isUpvoted ? LucideIcons.thumbsUp : LucideIcons.thumbsUp,
          iconColor: isUpvoted
              ? Theme.of(context).colorScheme.primary
              : textColor,
          isFilled: isUpvoted,
          label: upvotes.toString(),
        ),
        const SizedBox(width: 16),
        _buildAction(
          context,
          icon: LucideIcons.messageCircle,
          label: comments.toString(),
        ),
        const SizedBox(width: 16),
        _buildAction(context, icon: LucideIcons.share2, label: ''),
      ],
    );
  }

  Widget _buildAction(
    BuildContext context, {
    required IconData icon,
    required String label,
    Color? iconColor,
    bool isFilled = false,
  }) {
    final defaultColor =
        Theme.of(context).textTheme.bodyMedium?.color ?? Colors.grey;
    return Row(
      children: [
        Icon(
          icon,
          size: 24,
          color: iconColor ?? defaultColor,
          // If we had filled variants we'd switch it here, but lucide icons don't cleanly differentiate without changing weight.
          // For now, color difference works.
        ),
        if (label.isNotEmpty) ...[
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(fontWeight: FontWeight.w600, color: defaultColor),
          ),
        ],
      ],
    );
  }
}

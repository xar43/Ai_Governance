import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../utils/dummy_data.dart';

class UserAvatarCard extends StatelessWidget {
  final User user;
  final String? subtitle;
  final double avatarRadius;

  const UserAvatarCard({
    super.key,
    required this.user,
    this.subtitle,
    this.avatarRadius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: avatarRadius,
          backgroundColor: Colors.grey[300],
          backgroundImage: CachedNetworkImageProvider(user.avatarUrl),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              user.name,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ],
    );
  }
}

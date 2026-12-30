import 'package:flutter/material.dart';
import '../../utils/dummy_data.dart';
import '../profile/profile_screen.dart' as master_profile;

/// Legacy proxy for backward compatibility.
/// Seamlessly forwards calls to the master Citizen ProfileScreen.
class ProfileScreen extends StatelessWidget {
  final User user;
  final bool isMe;

  const ProfileScreen({
    super.key,
    required this.user,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    return master_profile.ProfileScreen(
      userId: user.id,
      initialName: user.name,
      initialHandle: user.handle,
      initialAvatarUrl: user.avatarUrl,
      initialRole: user.type,
      isMe: isMe,
      user: user,
    );
  }
}

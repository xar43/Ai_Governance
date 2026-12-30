import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../utils/lucide_icons.dart';
import '../theme/app_colors.dart';
import '../core/role_state.dart';
import '../screens/home/login_screen.dart';
import '../screens/officer_dashboard/officer_dashboard_screen.dart';
import '../screens/directory/department_directory_screen.dart';
import '../screens/help/helplines_screen.dart';
import '../screens/rti/rti_submission_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/chatbot/civic_ai_lens_screen.dart';

/// Callback when a drawer tab item is tapped
typedef DrawerNavCallback = void Function(int index);

class AppDrawer extends StatelessWidget {
  final int currentIndex;
  final DrawerNavCallback onNavigate;

  const AppDrawer({
    super.key,
    required this.currentIndex,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = FirebaseAuth.instance.currentUser;

    final bg = isDark ? AppColors.bgDark : AppColors.surfaceLight;
    final surface = isDark ? AppColors.surfaceDark : AppColors.bgLight;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext =
        isDark ? AppColors.darkModeSecondaryText : AppColors.secondaryText;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    const primary = Color(0xFF191B66);

    final String displayName =
        (user?.displayName != null && user!.displayName!.trim().isNotEmpty)
            ? user.displayName!
            : 'Citizen';
    final String email = user?.email ?? user?.phoneNumber ?? 'citizen@aig.gov.in';
    final String handle = email.contains('@')
        ? '@${email.split('@').first}'
        : '@${displayName.toLowerCase().replaceAll(' ', '')}';
    final String? photoUrl = user?.photoURL;
    final String initials =
        displayName.isNotEmpty ? displayName[0].toUpperCase() : 'C';

    return Drawer(
      width: MediaQuery.of(context).size.width * 0.84,
      backgroundColor: bg,
      child: SafeArea(
        child: ValueListenableBuilder<bool>(
          valueListenable: isOfficerMode,
          builder: (context, isOfficer, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ──────────────────────────────────────────
                // SECTION 1: X (Twitter) Style Profile Header
                // ──────────────────────────────────────────
                InkWell(
                  onTap: () {
                    Navigator.pop(context); // Close drawer
                    onNavigate(4); // Open Profile Tab
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    decoration: BoxDecoration(
                      color: surface,
                      border: Border(bottom: BorderSide(color: border)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Row 1: Profile Avatar & Role Switch Pill
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Circular Profile Avatar (X Style)
                            Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [primary, Color(0xFF3949AB)],
                                ),
                                border: Border.all(
                                  color: isDark
                                      ? AppColors.govBlueSecondary
                                      : primary,
                                  width: 2,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: primary.withValues(alpha: 0.28),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: photoUrl != null && photoUrl.isNotEmpty
                                    ? Image.network(
                                        photoUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Center(
                                          child: Text(
                                            initials,
                                            style: const TextStyle(
                                              fontSize: 24,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          initials,
                                          style: const TextStyle(
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                              ),
                            ),

                            // Citizen ↔ Officer Mode Toggle Switch Pill
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () {
                                  isOfficerMode.value = !isOfficerMode.value;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      duration:
                                          const Duration(milliseconds: 1400),
                                      backgroundColor: isOfficerMode.value
                                          ? AppColors.govBlue
                                          : AppColors.success,
                                      behavior: SnackBarBehavior.floating,
                                      content: Row(
                                        children: [
                                          Icon(
                                            isOfficerMode.value
                                                ? Icons
                                                    .admin_panel_settings_rounded
                                                : Icons.person_rounded,
                                            color: Colors.white,
                                            size: 18,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            isOfficerMode.value
                                                ? 'Switched to Government Officer Mode'
                                                : 'Switched to Citizen Mode',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isOfficer
                                        ? AppColors.govBlue
                                            .withValues(alpha: 0.14)
                                        : AppColors.success
                                            .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isOfficer
                                          ? AppColors.govBlue
                                              .withValues(alpha: 0.5)
                                          : AppColors.success
                                              .withValues(alpha: 0.5),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isOfficer
                                            ? Icons.shield_rounded
                                            : Icons.person_rounded,
                                        size: 14,
                                        color: isOfficer
                                            ? AppColors.govBlue
                                            : AppColors.success,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        isOfficer ? 'Officer' : 'Citizen',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: isOfficer
                                              ? AppColors.govBlue
                                              : AppColors.success,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 14,
                                        color: isOfficer
                                            ? AppColors.govBlue
                                            : AppColors.success,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Display Name
                        Text(
                          displayName,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: text,
                            letterSpacing: -0.3,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),

                        // Handle / Email
                        Text(
                          handle,
                          style: TextStyle(
                            fontSize: 13,
                            color: subtext,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 14),

                        // X-Style Civic Stats Row (Following/Followers style)
                        Row(
                          children: [
                            _buildStatItem('12', 'Reports', text, subtext),
                            const SizedBox(width: 18),
                            _buildStatItem('8', 'Resolved', text, subtext),
                            const SizedBox(width: 18),
                            _buildStatItem('96%', 'Impact', text, subtext),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // ──────────────────────────────────────────
                // SECTION 2: Navigation Links (All Main Windows)
                // ──────────────────────────────────────────
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: [
                      _buildSectionHeader('MAIN WINDOWS', subtext),

                      _NavItem(
                        icon: LucideIcons.home,
                        label: 'Home Feed & Map',
                        index: 0,
                        currentIndex: currentIndex,
                        isDark: isDark,
                        onTap: () => _navigate(context, 0),
                      ),
                      _NavItem(
                        icon: LucideIcons.list,
                        label: 'Browse Issues',
                        index: 1,
                        currentIndex: currentIndex,
                        isDark: isDark,
                        onTap: () => _navigate(context, 1),
                      ),
                      _NavItem(
                        icon: LucideIcons.plus,
                        label: 'Report an Issue',
                        index: 2,
                        currentIndex: currentIndex,
                        isDark: isDark,
                        isAccent: true,
                        onTap: () => _navigate(context, 2),
                      ),
                      _NavItem(
                        icon: LucideIcons.users,
                        label: 'Community Feed',
                        index: 3,
                        currentIndex: currentIndex,
                        isDark: isDark,
                        onTap: () => _navigate(context, 3),
                      ),
                      _NavItem(
                        icon: LucideIcons.user,
                        label: 'My Profile',
                        index: 4,
                        currentIndex: currentIndex,
                        isDark: isDark,
                        onTap: () => _navigate(context, 4),
                      ),

                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        child: Divider(color: border, height: 1),
                      ),

                      _buildSectionHeader('CIVIC SERVICES & TOOLS', subtext),

                      // Department Directory
                      _NavItem(
                        icon: LucideIcons.building,
                        label: 'Department Directory',
                        index: -2,
                        currentIndex: currentIndex,
                        isDark: isDark,
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const DepartmentDirectoryScreen(),
                            ),
                          );
                        },
                      ),

                      // RTI Submission
                      _NavItem(
                        icon: LucideIcons.fileText,
                        label: 'File RTI Online',
                        index: -3,
                        currentIndex: currentIndex,
                        isDark: isDark,
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RTISubmissionScreen(),
                            ),
                          );
                        },
                      ),

                      // Emergency Helplines
                      _NavItem(
                        icon: LucideIcons.phone,
                        label: 'Emergency Helplines',
                        index: -4,
                        currentIndex: currentIndex,
                        isDark: isDark,
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const HelplinesScreen(),
                            ),
                          );
                        },
                      ),

                      // AI Assist: XARN
                      _NavItem(
                        icon: LucideIcons.bot,
                        label: 'XARN',
                        index: -6,
                        currentIndex: currentIndex,
                        isDark: isDark,
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CivicAiLensScreen(),
                            ),
                          );
                        },
                      ),

                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        child: Divider(color: border, height: 1),
                      ),

                      _buildSectionHeader('ADMINISTRATION', subtext),

                      // Officer Dashboard
                      _NavItem(
                        icon: Icons.dashboard_customize_rounded,
                        label: 'Officer Dashboard',
                        index: -5,
                        currentIndex: currentIndex,
                        isDark: isDark,
                        isOfficerItem: true,
                        badgeText: isOfficer ? 'Active' : null,
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const OfficerDashboardScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),

                // ──────────────────────────────────────────
                // SECTION 3: Bottom Actions & Footer
                // ──────────────────────────────────────────
                Container(
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: border)),
                    color: surface,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Mode display info
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isDark ? LucideIcons.moon : LucideIcons.sun,
                              size: 18,
                              color: subtext,
                            ),
                            const SizedBox(width: 12),
                            Text(
                              isDark ? 'Dark Theme Active' : 'Light Theme Active',
                              style: TextStyle(
                                fontSize: 13,
                                color: text,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Settings & Privacy
                      ListTile(
                        leading: Icon(
                          LucideIcons.settings,
                          size: 20,
                          color: text,
                        ),
                        title: Text(
                          'Settings & Privacy',
                          style: TextStyle(
                            fontSize: 14,
                            color: text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        dense: true,
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SettingsScreen(),
                            ),
                          );
                        },
                      ),

                      // Logout Button
                      ListTile(
                        leading: const Icon(
                          Icons.logout_rounded,
                          size: 20,
                          color: AppColors.error,
                        ),
                        title: const Text(
                          'Log Out',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.error,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        dense: true,
                        onTap: () => _confirmLogout(context),
                      ),

                      // App Version Footer
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12, top: 2),
                        child: Text(
                          'AI Govern v1.0 • Delhi Civic Network',
                          style: TextStyle(
                            fontSize: 11,
                            color: subtext.withValues(alpha: 0.7),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color.withValues(alpha: 0.8),
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  Widget _buildStatItem(
    String count,
    String label,
    Color textColor,
    Color subtextColor,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          count,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: subtextColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  void _navigate(BuildContext context, int index) {
    Navigator.pop(context); // Close Drawer
    onNavigate(index); // Switch Tab
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text(
          'Are you sure you want to log out of your AI Govern account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );

    if (shouldLogout == true && context.mounted) {
      Navigator.pop(context); // Close drawer
      await FirebaseAuth.instance.signOut();
      isOfficerMode.value = false;
      if (context.mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }
}

// ──────────────────────────────────────────
// Reusable Nav Item Widget (X Style Pill / Hover)
// ──────────────────────────────────────────
class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int index;
  final int currentIndex;
  final bool isDark;
  final bool isAccent;
  final bool isOfficerItem;
  final String? badgeText;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.index,
    required this.currentIndex,
    required this.isDark,
    required this.onTap,
    this.isAccent = false,
    this.isOfficerItem = false,
    this.badgeText,
  });

  @override
  Widget build(BuildContext context) {
    final isActive = index >= 0 && index == currentIndex;
    const primary = Color(0xFF191B66);
    final activeColor = isDark ? AppColors.govBlueSecondary : primary;
    final officerColor = AppColors.govBlue;
    final accentColor = isDark ? AppColors.govBlueSecondary : primary;

    final Color iconColor = isOfficerItem
        ? officerColor
        : isAccent
            ? accentColor
            : isActive
                ? activeColor
                : (isDark
                    ? AppColors.darkModeSecondaryText
                    : AppColors.neutralGrey);

    final Color labelColor = isOfficerItem
        ? officerColor
        : isAccent
            ? accentColor
            : isActive
                ? activeColor
                : (isDark ? AppColors.darkModeText : AppColors.darkText);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: isActive
            ? activeColor.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 21, color: iconColor),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                      color: labelColor,
                    ),
                  ),
                ),
                if (badgeText != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: officerColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: officerColor.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      badgeText!,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: officerColor,
                      ),
                    ),
                  ),
                ] else if (isActive) ...[
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: activeColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

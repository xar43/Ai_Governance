import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../utils/dummy_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/gov_ui/gov_alert.dart';
import '../officer_dashboard/officer_dashboard_screen.dart';
import '../rti/rti_submission_screen.dart';
import '../help/helplines_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = DummyData.currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.govBlueSecondary : AppColors.govBlue;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext = isDark
        ? AppColors.darkModeSecondaryText
        : AppColors.secondaryText;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.govBlue,
        title: Text(user.handle),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.shieldCheck, color: Colors.white),
            tooltip: 'Officer Dashboard',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const OfficerDashboardScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(LucideIcons.settings, color: Colors.white),
            onPressed: () {},
            tooltip: 'Settings',
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Profile header
            Container(
              color: isDark ? AppColors.surfaceDark : AppColors.govBlue,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundImage: CachedNetworkImageProvider(
                          user.avatarUrl,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.handle,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Colors.white70,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      LucideIcons.checkCircle,
                                      size: 11,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'Verified Citizen',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Citizen ID Card
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isDark
                        ? [AppColors.surfaceDark2, AppColors.bgDark]
                        : [AppColors.govBlue, AppColors.govBlueSecondary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.2),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(color: Colors.white10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'CIVIC IDENTITY CARD',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                              ),
                            ),
                            Text(
                              'Government of India',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        Icon(
                          LucideIcons.landmark,
                          color: Colors.white.withOpacity(0.6),
                          size: 28,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white24, width: 2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: CachedNetworkImage(
                              imageUrl: user.avatarUrl,
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'ID: ${user.handle.toUpperCase()}-2026',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Text(
                                  'LEVEL 4 REPORTER',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 50,
                          height: 50,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Icon(
                            LucideIcons.qrCode,
                            color: Colors.black,
                            size: 40,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Official Status Alert
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: GovAlert(
                title: 'Account Verification',
                subtitle:
                    'Your account is linked with DigiLocker. All certificates are digitally signed.',
                type: GovAlertType.success,
              ),
            ),

            const SizedBox(height: 8),

            // Stats row (already updated in previous turns)
            Container(
              color: surface,
              child: Row(
                children: [
                  _StatItem(
                    label: 'Reports',
                    value: '12',
                    color: primary,
                    border: border,
                    isDark: isDark,
                  ),
                  Container(width: 1, height: 60, color: border),
                  _StatItem(
                    label: 'Resolved',
                    value: '8',
                    color: AppColors.success,
                    border: border,
                    isDark: isDark,
                  ),
                  Container(width: 1, height: 60, color: border),
                  _StatItem(
                    label: 'Karma',
                    value: '4.2k',
                    color: AppColors.saffron,
                    border: border,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
            Container(height: 1, color: border),

            const SizedBox(height: 8),

            // Achievement badges
            Container(
              color: surface,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Achievements',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _BadgeChip(
                        label: '★ Top Reporter',
                        color: AppColors.saffron,
                        isDark: isDark,
                      ),
                      const SizedBox(width: 8),
                      _BadgeChip(
                        label: '✓ Verified',
                        color: primary,
                        isDark: isDark,
                      ),
                      const SizedBox(width: 8),
                      _BadgeChip(
                        label: '⭐ Top 5%',
                        color: AppColors.success,
                        isDark: isDark,
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // Recent reports section heading
            Container(
              color: surface,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'My Reports',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  TextButton(
                    onPressed: () {},
                    child: Text(
                      'View All',
                      style: TextStyle(fontSize: 13, color: primary),
                    ),
                  ),
                ],
              ),
            ),

            // Reports grid
            Container(
              color: surface,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: DummyData.trendingIssues.length,
                itemBuilder: (context, i) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: CachedNetworkImage(
                      imageUrl: DummyData.trendingIssues[i].imageUrls.first,
                      fit: BoxFit.cover,
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 8),

            // Activity timeline
            Container(
              color: surface,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recent Activity',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ActivityItem(
                    text: 'Reported "Massive Pothole on 5th Ave"',
                    time: '4h ago',
                    icon: LucideIcons.fileText,
                    color: primary,
                    subtext: subtext,
                    isDark: isDark,
                    border: border,
                  ),
                  _ActivityItem(
                    text: 'Upvoted "Broken Streetlights in Park"',
                    time: '1d ago',
                    icon: LucideIcons.thumbsUp,
                    color: AppColors.success,
                    subtext: subtext,
                    isDark: isDark,
                    border: border,
                  ),
                  _ActivityItem(
                    text: 'Commented on "Illegal Dumping"',
                    time: '3d ago',
                    icon: LucideIcons.messageCircle,
                    color: AppColors.warning,
                    subtext: subtext,
                    isDark: isDark,
                    border: border,
                    isLast: true,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            // Help & RTI
            Container(
              color: surface,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Account & Help',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _MenuRow(
                    icon: LucideIcons.helpCircle,
                    label: 'Help & Helplines',
                    subtext: subtext,
                    isDark: isDark,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const HelplinesScreen(),
                      ),
                    ),
                  ),
                  _MenuRow(
                    icon: LucideIcons.shield,
                    label: 'File an RTI',
                    subtext: subtext,
                    isDark: isDark,
                    border: border,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const RTISubmissionScreen(),
                      ),
                    ),
                  ),
                  _MenuRow(
                    icon: LucideIcons.fileText,
                    label: 'Privacy Policy',
                    subtext: subtext,
                    isDark: isDark,
                    border: border,
                  ),
                  _MenuRow(
                    icon: LucideIcons.logOut,
                    label: 'Sign Out',
                    subtext: AppColors.error,
                    isDark: isDark,
                    border: border,
                    isLast: true,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            Text(
              '© Government of India · Civic Report Portal v1.0',
              style: TextStyle(fontSize: 12, color: subtext),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label, value;
  final Color color, border;
  final bool isDark;
  const _StatItem({
    required this.label,
    required this.value,
    required this.color,
    required this.border,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final subtext = isDark
        ? AppColors.darkModeSecondaryText
        : AppColors.secondaryText;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(fontSize: 11, color: subtext),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool isDark;
  const _BadgeChip({
    required this.label,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _ActivityItem extends StatelessWidget {
  final String text, time;
  final IconData icon;
  final Color color, subtext;
  final bool isDark, isLast;
  final Color border;
  const _ActivityItem({
    required this.text,
    required this.time,
    required this.icon,
    required this.color,
    required this.subtext,
    required this.isDark,
    required this.border,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isDark ? AppColors.darkModeText : AppColors.darkText;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            if (!isLast) Container(width: 1, height: 24, color: border),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: TextStyle(fontSize: 14, color: textColor, height: 1.4),
                ),
                const SizedBox(height: 2),
                Text(time, style: TextStyle(fontSize: 12, color: subtext)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color subtext;
  final bool isDark, isLast;
  final Color border;
  final VoidCallback? onTap;

  const _MenuRow({
    required this.icon,
    required this.label,
    required this.subtext,
    required this.isDark,
    required this.border,
    this.isLast = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 18, color: subtext),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 15, color: subtext),
                  ),
                ),
                Icon(LucideIcons.chevronRight, size: 16, color: subtext),
              ],
            ),
          ),
        ),
        if (!isLast) Container(height: 1, color: border),
      ],
    );
  }
}

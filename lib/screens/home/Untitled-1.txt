import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../theme/app_colors.dart';
import '../../utils/dummy_data.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/gov_ui/gov_alert.dart';
import '../issue_detail/issue_detail_screen.dart';
import '../directory/department_directory_screen.dart';
import '../help/helplines_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedFilter = 'All';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.govBlueSecondary : AppColors.govBlue;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext = isDark
        ? AppColors.darkModeSecondaryText
        : AppColors.secondaryText;

    final filters = ['All', 'Pending', 'In Progress', 'Resolved'];
    final issues = DummyData.trendingIssues.where((i) {
      if (_selectedFilter == 'All') return true;
      if (_selectedFilter == 'Pending') return i.status == 'pending';
      if (_selectedFilter == 'In Progress') return i.status == 'in_progress';
      if (_selectedFilter == 'Resolved') return i.status == 'resolved';
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.govBlue,
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(isDark ? 0.1 : 0.2),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Icon(
                LucideIcons.landmark,
                size: 16,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Civic Report Portal',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Government of India',
                  style: TextStyle(color: Colors.white60, fontSize: 10),
                ),
              ],
            ),
          ],
        ),
        actions: [
          // Language Toggle
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(isDark ? 0.1 : 0.2),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.white24),
              ),
              child: const Row(
                children: [
                  Text(
                    'EN',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 4),
                  Text(
                    '|',
                    style: TextStyle(color: Colors.white24, fontSize: 10),
                  ),
                  SizedBox(width: 4),
                  Text(
                    'हिं',
                    style: TextStyle(color: Colors.white54, fontSize: 10),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(LucideIcons.bell, color: Colors.white),
            onPressed: () {},
            tooltip: 'Notifications',
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search bar attached below app bar
            Container(
              color: isDark ? AppColors.surfaceDark : AppColors.govBlue,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceDark2 : Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: isDark
                        ? AppColors.borderDark
                        : Colors.white.withOpacity(0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    Icon(
                      LucideIcons.search,
                      size: 18,
                      color: isDark
                          ? AppColors.darkModeSecondaryText
                          : AppColors.neutralGrey,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        style: TextStyle(fontSize: 15, color: text),
                        decoration: InputDecoration(
                          hintText: 'Search issues, locations, ID...',
                          hintStyle: TextStyle(
                            color: isDark
                                ? AppColors.darkModeSecondaryText
                                : AppColors.neutralGrey,
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.zero,
                          fillColor: Colors.transparent,
                          filled: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Stats row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _StatCard(
                    label: 'Total Issues',
                    value: '1,234',
                    icon: LucideIcons.fileText,
                    color: primary,
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _StatCard(
                    label: 'Resolved',
                    value: '856',
                    icon: LucideIcons.checkCircle,
                    color: AppColors.success,
                    isDark: isDark,
                  ),
                  const SizedBox(width: 8),
                  _StatCard(
                    label: 'My Reports',
                    value: '12',
                    icon: LucideIcons.user,
                    color: AppColors.warning,
                    isDark: isDark,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Section header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recent Issues',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  TextButton(
                    onPressed: () {},
                    child: Text(
                      'View All',
                      style: TextStyle(
                        color: primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Filter chips
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: filters.map((f) {
                    final isActive = _selectedFilter == f;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedFilter = f),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isActive ? primary : surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isActive ? primary : border,
                            ),
                          ),
                          child: Text(
                            f,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: isActive ? Colors.white : subtext,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            // Issue list
            issues.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            LucideIcons.fileSearch,
                            size: 40,
                            color: isDark
                                ? AppColors.darkModeSecondaryText
                                : AppColors.neutralGrey,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No issues found',
                            style: TextStyle(fontSize: 15, color: subtext),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: issues.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final issue = issues[i];
                      return _IssueListCard(
                        issue: issue,
                        isDark: isDark,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => IssueDetailScreen(issue: issue),
                          ),
                        ),
                      );
                    },
                  ),

            const SizedBox(height: 24),

            // Quick Actions
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Quick Access',
                style: Theme.of(context).textTheme.headlineLarge,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  _QuickCard(
                    icon: LucideIcons.mapPin,
                    label: 'Nearby Issues',
                    subtitle: '5 in your area',
                    color: primary,
                    isDark: isDark,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const HelplinesScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _QuickCard(
                    icon: LucideIcons.building,
                    label: 'Dept. Directory',
                    subtitle: 'Contact officials',
                    color: AppColors.success,
                    isDark: isDark,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const DepartmentDirectoryScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Disclaimer
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: GovAlert(
                title: 'Official Government Platform',
                subtitle:
                    'All reports are reviewed by authorized department officials. False reporting is a punishable offence.',
                type: GovAlertType.info,
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label, value;
  final IconData icon;
  final Color color;
  final bool isDark;
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 8),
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
              style: TextStyle(
                fontSize: 11,
                color: isDark
                    ? AppColors.darkModeSecondaryText
                    : AppColors.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IssueListCard extends StatelessWidget {
  final Issue issue;
  final bool isDark;
  final VoidCallback onTap;
  const _IssueListCard({
    required this.issue,
    required this.isDark,
    required this.onTap,
  });

  Color _catColor(String cat) {
    switch (cat.toLowerCase()) {
      case 'infrastructure':
        return AppColors.govBlue;
      case 'safety':
        return AppColors.error;
      case 'sanitation':
        return AppColors.success;
      default:
        return AppColors.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext = isDark
        ? AppColors.darkModeSecondaryText
        : AppColors.secondaryText;
    final catColor = _catColor(issue.category);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category left-bar
            Container(
              width: 3,
              height: 60,
              decoration: BoxDecoration(
                color: catColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          issue.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(status: issue.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(LucideIcons.mapPin, size: 12, color: subtext),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          issue.location,
                          style: TextStyle(fontSize: 12, color: subtext),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: catColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Text(
                          issue.category,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: catColor,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Icon(LucideIcons.thumbsUp, size: 12, color: subtext),
                      const SizedBox(width: 4),
                      Text(
                        '${issue.upvotes}',
                        style: TextStyle(
                          fontSize: 12,
                          color: subtext,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(LucideIcons.chevronRight, size: 16, color: subtext),
          ],
        ),
      ),
    );
  }
}

class _QuickCard extends StatelessWidget {
  final IconData icon;
  final String label, subtitle;
  final Color color;
  final bool isDark;
  final VoidCallback? onTap;

  const _QuickCard({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.isDark,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext = isDark
        ? AppColors.darkModeSecondaryText
        : AppColors.secondaryText;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: isDark ? AppColors.borderDark : AppColors.borderLight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(icon, size: 20, color: color),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: text,
                ),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 12, color: subtext)),
            ],
          ),
        ),
      ),
    );
  }
}

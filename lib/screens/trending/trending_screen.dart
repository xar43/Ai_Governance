import 'package:flutter/material.dart';
import '../../../utils/lucide_icons.dart';
import '../../utils/dummy_data.dart';
import '../../widgets/status_badge.dart';
import '../../theme/app_colors.dart';
import '../issue_detail/issue_detail_screen.dart';

class IssuesBrowseScreen extends StatefulWidget {
  const IssuesBrowseScreen({super.key});

  @override
  State<IssuesBrowseScreen> createState() => _IssuesBrowseScreenState();
}

class _IssuesBrowseScreenState extends State<IssuesBrowseScreen> {
  String _sortBy = 'Upvotes';
  String _statusFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.govBlueSecondary : AppColors.govBlue;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final subtext = isDark
        ? AppColors.darkModeSecondaryText
        : AppColors.secondaryText;

    var issues = List.from(DummyData.trendingIssues);
    if (_statusFilter != 'All') {
      issues = issues.where((i) {
        if (_statusFilter == 'Pending') return i.status == 'pending';
        if (_statusFilter == 'In Progress') return i.status == 'in_progress';
        if (_statusFilter == 'Resolved') return i.status == 'resolved';
        return true;
      }).toList();
    }
    if (_sortBy == 'Upvotes') {
      issues.sort((a, b) => b.upvotes.compareTo(a.upvotes));
    } else if (_sortBy == 'Newest') {
      issues.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } else {
      issues.sort((a, b) => b.commentsCount.compareTo(a.commentsCount));
    }

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.govBlue,
        title: const Text('Issue Browse'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(
              LucideIcons.arrowUpDown,
              color: Colors.white,
              size: 20,
            ),
            tooltip: 'Sort by',
            onSelected: (v) => setState(() => _sortBy = v),
            itemBuilder: (_) => ['Upvotes', 'Newest', 'Comments']
                .map((v) => PopupMenuItem(value: v, child: Text('Sort: $v')))
                .toList(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter row
          Container(
            color: surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(LucideIcons.filter, size: 14, color: subtext),
                const SizedBox(width: 8),
                Text('Filter:', style: TextStyle(fontSize: 13, color: subtext)),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'Pending', 'In Progress', 'Resolved']
                          .map((f) {
                            final isActive = _statusFilter == f;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: GestureDetector(
                                onTap: () => setState(() => _statusFilter = f),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? primary
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isActive ? primary : border,
                                    ),
                                  ),
                                  child: Text(
                                    f,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: isActive ? Colors.white : subtext,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          })
                          .toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: border),

          // Sort info bar
          Container(
            color: isDark ? AppColors.surfaceDark2 : AppColors.rowAlt,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Text(
                  '${issues.length} issues · Sorted by $_sortBy',
                  style: TextStyle(fontSize: 12, color: subtext),
                ),
              ],
            ),
          ),

          // Issues list
          Expanded(
            child: issues.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.inbox, size: 48, color: subtext),
                        const SizedBox(height: 12),
                        Text(
                          'No issues match your filter',
                          style: TextStyle(fontSize: 15, color: subtext),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: issues.length,
                    itemBuilder: (context, i) {
                      final issue = issues[i] as Issue;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _IssueRow(
                          issue: issue,
                          rank: i + 1,
                          isDark: isDark,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => IssueDetailScreen(issue: issue),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _IssueRow extends StatelessWidget {
  final Issue issue;
  final int rank;
  final bool isDark;
  final VoidCallback onTap;
  const _IssueRow({
    required this.issue,
    required this.rank,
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
          children: [
            // Rank badge
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: rank == 1
                    ? AppColors.saffron.withValues(alpha: 0.15)
                    : (isDark ? AppColors.surfaceDark2 : AppColors.lightGrey),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Center(
                child: Text(
                  '#$rank',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: rank == 1 ? AppColors.saffron : subtext,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    issue.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(LucideIcons.mapPin, size: 11, color: subtext),
                      const SizedBox(width: 3),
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
                          color: catColor.withValues(alpha: 0.1),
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
                      const SizedBox(width: 8),
                      StatusBadge(status: issue.status),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              children: [
                Icon(
                  LucideIcons.thumbsUp,
                  size: 16,
                  color: isDark
                      ? AppColors.govBlueSecondary
                      : AppColors.govBlue,
                ),
                const SizedBox(height: 2),
                Text(
                  '${issue.upvotes}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.govBlueSecondary
                        : AppColors.govBlue,
                  ),
                ),
                const SizedBox(height: 2),
                Text('votes', style: TextStyle(fontSize: 9, color: subtext)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

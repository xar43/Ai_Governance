import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../utils/dummy_data.dart';
import '../../widgets/status_badge.dart';
import '../../theme/app_colors.dart';
import '../../widgets/gov_ui/gov_button.dart';

class OfficerDashboardScreen extends StatefulWidget {
  const OfficerDashboardScreen({super.key});

  @override
  State<OfficerDashboardScreen> createState() => _OfficerDashboardScreenState();
}

class _OfficerDashboardScreenState extends State<OfficerDashboardScreen> {
  late List<Issue> _issues;
  String _statusFilter = 'All';
  String _sortBy = 'Priority';

  @override
  void initState() {
    super.initState();
    _issues = List.from(DummyData.trendingIssues);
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

    var filtered = _issues.where((i) {
      if (_statusFilter == 'All') return true;
      if (_statusFilter == 'Pending') return i.status == 'pending';
      if (_statusFilter == 'In Progress') return i.status == 'in_progress';
      if (_statusFilter == 'Resolved') return i.status == 'resolved';
      return true;
    }).toList();

    final pending = _issues.where((i) => i.status == 'pending').length;
    final inProg = _issues.where((i) => i.status == 'in_progress').length;
    final resolved = _issues.where((i) => i.status == 'resolved').length;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.govBlue,
        foregroundColor: Colors.white,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Officer Dashboard',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              'Rajesh Kumar · Ward Officer, MCD Delhi',
              style: TextStyle(color: Colors.white60, fontSize: 11),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.bell, color: Colors.white),
            onPressed: () {},
          ),
        ],
      ),
      body: Column(
        children: [
          // Officer info bar
          Container(
            color: surface,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Stats
                Row(
                  children: [
                    _OfficerStat(
                      label: 'Open',
                      value: '$pending',
                      color: AppColors.warning,
                      isDark: isDark,
                      border: border,
                    ),
                    Container(width: 1, height: 48, color: border),
                    _OfficerStat(
                      label: 'In Progress',
                      value: '$inProg',
                      color: primary,
                      isDark: isDark,
                      border: border,
                    ),
                    Container(width: 1, height: 48, color: border),
                    _OfficerStat(
                      label: 'Resolved',
                      value: '$resolved',
                      color: AppColors.success,
                      isDark: isDark,
                      border: border,
                    ),
                    Container(width: 1, height: 48, color: border),
                    _OfficerStat(
                      label: 'Avg. Response',
                      value: '3.2d',
                      color: AppColors.neutralGrey,
                      isDark: isDark,
                      border: border,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(height: 1, color: border),

          // Filter & sort bar
          Container(
            color: surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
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
                PopupMenuButton<String>(
                  icon: Icon(LucideIcons.arrowUpDown, size: 18, color: subtext),
                  onSelected: (v) => setState(() => _sortBy = v),
                  itemBuilder: (_) => ['Priority', 'Upvotes', 'Newest']
                      .map(
                        (v) => PopupMenuItem(value: v, child: Text('Sort: $v')),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
          Container(height: 1, color: border),

          // Issue count
          Container(
            color: isDark ? AppColors.surfaceDark2 : AppColors.rowAlt,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Text(
                  '${filtered.length} issues · Sorted by $_sortBy',
                  style: TextStyle(fontSize: 12, color: subtext),
                ),
              ],
            ),
          ),

          // Issues list
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'No issues match filter',
                      style: TextStyle(color: subtext),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final issue = filtered[i];
                      final idx = _issues.indexOf(issue);
                      return _OfficerIssueCard(
                        issue: issue,
                        isDark: isDark,
                        border: border,
                        text: text,
                        subtext: subtext,
                        onUpdate: () => _showUpdateModal(
                          context,
                          idx,
                          isDark,
                          primary,
                          border,
                          text,
                          subtext,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showUpdateModal(
    BuildContext context,
    int idx,
    bool isDark,
    Color primary,
    Color border,
    Color text,
    Color subtext,
  ) {
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    String selected = _issues[idx].status;
    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Update Issue Status',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _issues[idx].title,
                style: TextStyle(fontSize: 14, color: subtext),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 20),
              Text(
                'New Status',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: text,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ['pending', 'in_progress', 'resolved'].map((s) {
                  final isSelected = selected == s;
                  final c = s == 'resolved'
                      ? AppColors.success
                      : s == 'in_progress'
                      ? primary
                      : AppColors.warning;
                  final label = s == 'in_progress'
                      ? 'In Progress'
                      : s == 'resolved'
                      ? 'Resolved'
                      : 'Pending';
                  return GestureDetector(
                    onTap: () => setModalState(() => selected = s),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? c.withOpacity(0.1)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: isSelected ? c : border),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: isSelected ? c : subtext,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: GovButton(
                      label: 'Cancel',
                      style: GovButtonStyle.secondary,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: GovButton(
                      label: 'Save Update',
                      style: GovButtonStyle.primary,
                      onPressed: () {
                        setState(() {
                          _issues[idx] = Issue(
                            id: _issues[idx].id,
                            title: _issues[idx].title,
                            description: _issues[idx].description,
                            location: _issues[idx].location,
                            imageUrls: _issues[idx].imageUrls,
                            category: _issues[idx].category,
                            status: selected,
                            upvotes: _issues[idx].upvotes,
                            commentsCount: _issues[idx].commentsCount,
                            reporter: _issues[idx].reporter,
                            createdAt: _issues[idx].createdAt,
                          );
                        });
                        Navigator.pop(context);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfficerStat extends StatelessWidget {
  final String label, value;
  final Color color, border;
  final bool isDark;
  const _OfficerStat({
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
        padding: const EdgeInsets.symmetric(vertical: 8),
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
              style: TextStyle(fontSize: 10, color: subtext),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _OfficerIssueCard extends StatelessWidget {
  final Issue issue;
  final bool isDark;
  final Color border, text, subtext;
  final VoidCallback onUpdate;
  const _OfficerIssueCard({
    required this.issue,
    required this.isDark,
    required this.border,
    required this.text,
    required this.subtext,
    required this.onUpdate,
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
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final primary = isDark ? AppColors.govBlueSecondary : AppColors.govBlue;
    final catColor = _catColor(issue.category);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: CachedNetworkImage(
                imageUrl: issue.imageUrls.first,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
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
                      fontSize: 14,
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
                      const SizedBox(width: 6),
                      StatusBadge(status: issue.status),
                      const Spacer(),
                      Icon(LucideIcons.thumbsUp, size: 11, color: subtext),
                      const SizedBox(width: 3),
                      Text(
                        '${issue.upvotes}',
                        style: TextStyle(
                          fontSize: 11,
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
            GestureDetector(
              onTap: onUpdate,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: primary.withOpacity(0.3)),
                ),
                child: Text(
                  'Update',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

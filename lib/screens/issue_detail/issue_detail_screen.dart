import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:intl/intl.dart';
import '../../utils/dummy_data.dart';
import '../../widgets/status_badge.dart';
import '../../theme/app_colors.dart';
import '../../widgets/gov_ui/gov_button.dart';

class IssueDetailScreen extends StatefulWidget {
  final Issue issue;
  const IssueDetailScreen({super.key, required this.issue});

  @override
  State<IssueDetailScreen> createState() => _IssueDetailScreenState();
}

class _IssueDetailScreenState extends State<IssueDetailScreen> {
  final _pageController = PageController();
  bool _upvoted = false;
  int _expandedSection = 0; // 0=desc, 1=response, 2=comments
  final _commentCtrl = TextEditingController();

  @override
  void dispose() {
    _pageController.dispose();
    _commentCtrl.dispose();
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

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.govBlue,
        title: Text('Issue #${widget.issue.id.toUpperCase()}'),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.share2, color: Colors.white),
            onPressed: () {},
            tooltip: 'Share',
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Image carousel
                  Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      SizedBox(
                        height: 260,
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: widget.issue.imageUrls.length,
                          itemBuilder: (_, i) => CachedNetworkImage(
                            imageUrl: widget.issue.imageUrls[i],
                            fit: BoxFit.cover,
                            width: double.infinity,
                          ),
                        ),
                      ),
                      if (widget.issue.imageUrls.length > 1)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SmoothPageIndicator(
                            controller: _pageController,
                            count: widget.issue.imageUrls.length,
                            effect: const ExpandingDotsEffect(
                              dotHeight: 6,
                              dotWidth: 6,
                              activeDotColor: Colors.white,
                              dotColor: Colors.white54,
                            ),
                          ),
                        ),
                    ],
                  ),

                  // Issue info card
                  Container(
                    color: surface,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                widget.issue.title,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: text,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            StatusBadge(status: widget.issue.status),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _InfoRow(
                          icon: LucideIcons.mapPin,
                          label: 'Location',
                          value: widget.issue.location,
                          subtext: subtext,
                        ),
                        const SizedBox(height: 8),
                        _InfoRow(
                          icon: LucideIcons.tag,
                          label: 'Category',
                          value: widget.issue.category,
                          subtext: subtext,
                        ),
                        const SizedBox(height: 8),
                        _InfoRow(
                          icon: LucideIcons.calendar,
                          label: 'Reported On',
                          value: DateFormat(
                            'dd-MM-yyyy',
                          ).format(widget.issue.createdAt),
                          subtext: subtext,
                        ),
                        const SizedBox(height: 8),
                        _InfoRow(
                          icon: LucideIcons.user,
                          label: 'Reported By',
                          value:
                              '${widget.issue.reporter.name} (${widget.issue.reporter.handle})',
                          subtext: subtext,
                        ),
                        const SizedBox(height: 8),
                        _InfoRow(
                          icon: LucideIcons.building2,
                          label: 'Assigned To',
                          value: 'Municipal Corporation of Delhi · Ward 42',
                          subtext: subtext,
                        ),
                      ],
                    ),
                  ),

                  Container(height: 8, color: bg),

                  // Upvote + action bar
                  Container(
                    color: surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        GestureDetector(
                          onTap: () => setState(() => _upvoted = !_upvoted),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: _upvoted
                                  ? primary.withOpacity(0.1)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: _upvoted ? primary : border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  LucideIcons.thumbsUp,
                                  size: 16,
                                  color: _upvoted ? primary : subtext,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${widget.issue.upvotes + (_upvoted ? 1 : 0)}',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: _upvoted ? primary : subtext,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: border),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.messageCircle,
                                size: 16,
                                color: subtext,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${widget.issue.commentsCount}',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: subtext,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        GovButton(
                          label: 'Evidence',
                          style: GovButtonStyle.outline,
                          icon: LucideIcons.paperclip,
                          width: 100,
                          onPressed: () {},
                        ),
                      ],
                    ),
                  ),

                  Container(height: 8, color: bg),

                  // Accordion sections
                  _AccordionSection(
                    title: 'Description',
                    isExpanded: _expandedSection == 0,
                    onTap: () => setState(
                      () => _expandedSection = _expandedSection == 0 ? -1 : 0,
                    ),
                    isDark: isDark,
                    border: border,
                    surface: surface,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        widget.issue.description,
                        style: TextStyle(
                          fontSize: 15,
                          color: isDark
                              ? AppColors.darkModeText
                              : AppColors.darkText,
                          height: 1.6,
                        ),
                      ),
                    ),
                  ),
                  Container(height: 1, color: bg),
                  _AccordionSection(
                    title: 'Official Response',
                    isExpanded: _expandedSection == 1,
                    onTap: () => setState(
                      () => _expandedSection = _expandedSection == 1 ? -1 : 1,
                    ),
                    isDark: isDark,
                    border: border,
                    surface: surface,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.govBlueLight,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.verified,
                                      size: 12,
                                      color: primary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Verified Official',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Rajesh Kumar · Ward Officer',
                                style: TextStyle(fontSize: 12, color: subtext),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'We have dispatched a team to assess this issue. The estimated repair timeline is 5–7 working days. Citizens will be notified via SMS once the work is completed.',
                            style: TextStyle(
                              fontSize: 15,
                              color: isDark
                                  ? AppColors.darkModeText
                                  : AppColors.darkText,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '20-04-2026 • 10:30 AM',
                            style: TextStyle(fontSize: 12, color: subtext),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(height: 1, color: bg),
                  _AccordionSection(
                    title: 'Comments (${widget.issue.commentsCount})',
                    isExpanded: _expandedSection == 2,
                    onTap: () => setState(
                      () => _expandedSection = _expandedSection == 2 ? -1 : 2,
                    ),
                    isDark: isDark,
                    border: border,
                    surface: surface,
                    child: Column(
                      children: [
                        _CommentTile(
                          name: 'Priya Sharma',
                          avatarUrl:
                              'https://images.unsplash.com/photo-1494790108377-be9c29b29330?auto=format&fit=crop&q=80&w=100',
                          comment:
                              'This pothole damaged my car last week. Glad someone finally reported it!',
                          time: '1d ago',
                          isDark: isDark,
                          subtext: subtext,
                        ),
                        Container(
                          height: 1,
                          color: isDark
                              ? AppColors.borderDark
                              : AppColors.borderLight,
                        ),
                        _CommentTile(
                          name: 'Amit Verma',
                          avatarUrl:
                              'https://images.unsplash.com/photo-1599566150163-29194dcaad36?auto=format&fit=crop&q=80&w=100',
                          comment:
                              'This issue has been here for months. The authorities need to be more responsive.',
                          time: '2d ago',
                          isDark: isDark,
                          subtext: subtext,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          // Comment input
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: surface,
              border: Border(top: BorderSide(color: border)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.surfaceDark2
                          : AppColors.bgLight,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: border),
                    ),
                    child: TextField(
                      controller: _commentCtrl,
                      style: TextStyle(fontSize: 15, color: text),
                      decoration: InputDecoration(
                        hintText: 'Add a comment...',
                        hintStyle: TextStyle(color: subtext, fontSize: 14),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                        fillColor: Colors.transparent,
                        filled: false,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GovButton(
                  label: 'Post',
                  style: GovButtonStyle.primary,
                  width: 80,
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label, value;
  final Color subtext;
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.subtext,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: subtext),
        const SizedBox(width: 8),
        SizedBox(
          width: 80,
          child: Text(label, style: TextStyle(fontSize: 13, color: subtext)),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

class _AccordionSection extends StatelessWidget {
  final String title;
  final bool isExpanded;
  final VoidCallback onTap;
  final bool isDark;
  final Color border, surface;
  final Widget child;
  const _AccordionSection({
    required this.title,
    required this.isExpanded,
    required this.onTap,
    required this.isDark,
    required this.border,
    required this.surface,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: surface,
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppColors.darkModeText
                          : AppColors.darkText,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    isExpanded
                        ? LucideIcons.chevronUp
                        : LucideIcons.chevronDown,
                    size: 18,
                    color: isDark
                        ? AppColors.darkModeSecondaryText
                        : AppColors.neutralGrey,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[Container(height: 1, color: border), child],
        ],
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final String name, avatarUrl, comment, time;
  final bool isDark;
  final Color subtext;
  const _CommentTile({
    required this.name,
    required this.avatarUrl,
    required this.comment,
    required this.time,
    required this.isDark,
    required this.subtext,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 16,
            backgroundImage: CachedNetworkImageProvider(avatarUrl),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.darkModeText
                            : AppColors.darkText,
                      ),
                    ),
                    const Spacer(),
                    Text(time, style: TextStyle(fontSize: 12, color: subtext)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  comment,
                  style: TextStyle(
                    fontSize: 14,
                    color: isDark ? AppColors.darkModeText : AppColors.darkText,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

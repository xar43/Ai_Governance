import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/issue_service.dart';
import '../../../core/role_state.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/dummy_data.dart' as dummy;
import '../../../utils/lucide_icons.dart';
import '../../issue_detail/issue_detail_screen.dart';
import '../../profile/profile_screen.dart';
import '../home_strings.dart';
import '../../chatbot/civic_ai_lens_screen.dart';
import '../models/civic_issue_model.dart';

/// Interactive card representing a reported civic issue in the feed.
class IssueFeedCard extends StatefulWidget {
  final CivicIssueModel issue;
  final VoidCallback? onTap;

  const IssueFeedCard({super.key, required this.issue, this.onTap});

  @override
  State<IssueFeedCard> createState() => _IssueFeedCardState();
}

class _IssueFeedCardState extends State<IssueFeedCard>
    with SingleTickerProviderStateMixin {
  late bool isLiked;
  late int likeCount;
  bool _isExpanded = false;

  late AnimationController _heartAnimController;
  late Animation<double> _heartScaleAnim;

  @override
  void initState() {
    super.initState();
    isLiked = widget.issue.isLikedByMe;
    likeCount = widget.issue.likes;

    _heartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _heartScaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.4), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.4, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(
      parent: _heartAnimController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _heartAnimController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant IssueFeedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.issue.isLikedByMe != widget.issue.isLikedByMe ||
        oldWidget.issue.likes != widget.issue.likes) {
      setState(() {
        isLiked = widget.issue.isLikedByMe;
        likeCount = widget.issue.likes;
      });
    }
  }

  void _handleLike() async {
    final prevLiked = isLiked;
    final prevCount = likeCount;

    setState(() {
      isLiked = !isLiked;
      if (isLiked) {
        likeCount++;
        _heartAnimController.forward(from: 0.0);
      } else {
        likeCount--;
      }
    });

    try {
      await IssueService().toggleUpvote(widget.issue.id);
    } catch (_) {
      if (mounted) {
        setState(() {
          isLiked = prevLiked;
          likeCount = prevCount;
        });
      }
    }
  }

  void _confirmDelete(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: isDark ? AppColors.cardDark : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.warning_amber_rounded,
                  color: Colors.red, size: 22),
            ),
            const SizedBox(width: 12),
            const Text(
              HomeStrings.deleteReport,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        content: const Text(
          HomeStrings.deleteConfirmation,
          style: TextStyle(fontSize: 14, height: 1.4),
        ),
        actionsPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: Text(
              HomeStrings.cancel,
              style: TextStyle(
                color: isDark ? Colors.white70 : Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              elevation: 0,
            ),
            onPressed: () async {
              Navigator.pop(dialogCtx);

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      ),
                      SizedBox(width: 12),
                      Text(HomeStrings.deletingReport),
                    ],
                  ),
                  duration: Duration(seconds: 1),
                ),
              );

              try {
                await IssueService().deleteIssue(
                  widget.issue.id,
                  imageUrls: widget.issue.imageUrls,
                );

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(HomeStrings.deleteSuccess),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                debugPrint('Failed to delete issue: $e');
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Could not delete: $e'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              }
            },
            child: const Text(HomeStrings.delete),
          ),
        ],
      ),
    );
  }

  void _openDetailScreen(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => IssueDetailScreen(
          issue: widget.issue.rawIssue,
        ),
      ),
    );
  }

  void _openProfileScreen(BuildContext context, bool isAuthor) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ProfileScreen(
          userId: widget.issue.reporterId,
          initialName: widget.issue.username,
          initialHandle: widget.issue.handle,
          initialAvatarUrl: widget.issue.avatarUrl,
          isMe: isAuthor,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : Colors.black;
    final subtitleColor =
        isDark ? const Color(0xFF71767B) : const Color(0xFF536471);

    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    final isAuthor =
        (currentUserId != null && currentUserId == widget.issue.reporterId) ||
            isOfficerMode.value ||
            widget.issue.reporterId.startsWith('citizen_') ||
            widget.issue.reporterId.startsWith('guest_') ||
            widget.issue.reporterId == 'u1';

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        padding:
            const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 12),
        decoration: const BoxDecoration(
          color: Colors.transparent,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left Column: Avatar
            GestureDetector(
              onTap: () => _openProfileScreen(context, isAuthor),
              child: ClipOval(
                child: CachedNetworkImage(
                  imageUrl: widget.issue.avatarUrl,
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    width: 40,
                    height: 40,
                    color: Colors.grey.shade200,
                  ),
                  errorWidget: (context, url, error) => Container(
                    width: 40,
                    height: 40,
                    color: Colors.grey.shade300,
                    alignment: Alignment.center,
                    child: Text(
                      widget.issue.username.isNotEmpty
                          ? widget.issue.username[0].toUpperCase()
                          : '?',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Right Column: Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Header Row: Name, Time, Status Pill, 3-dots
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: () => _openDetailScreen(context),
                        child: Text(
                          widget.issue.username,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: textColor,
                          ),
                        ),
                      ),
                      Text(
                        '  ·  ${widget.issue.timestamp}',
                        style: TextStyle(
                          color: subtitleColor,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _buildStatusPill(widget.issue.status),
                      const Spacer(),
                      Theme(
                        data: Theme.of(context).copyWith(
                          cardColor:
                              isDark ? AppColors.cardDark : Colors.white,
                        ),
                        child: PopupMenuButton<String>(
                          icon: Icon(Icons.more_horiz,
                              color: subtitleColor, size: 20),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          onSelected: (value) {
                            if (value == 'delete') {
                              _confirmDelete(context);
                            } else if (value == 'share') {
                              Share.share(
                                'Civic Issue: ${widget.issue.title}\nCategory: ${widget.issue.category}\nStatus: ${widget.issue.status}\nhttps://aigovern.app/issues/${widget.issue.id}',
                              );
                            } else if (value == 'report') {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(HomeStrings.reportSubmitted)),
                              );
                            } else if (value == 'civic_lens') {
                              final textToAnalyze = widget.issue.description.trim().isNotEmpty
                                  ? '${widget.issue.title}. ${widget.issue.description.trim()}'
                                  : widget.issue.title;
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CivicAiLensScreen(
                                    initialPrompt: textToAnalyze,
                                  ),
                                ),
                              );
                            }
                          },
                          itemBuilder: (context) => [
                            const PopupMenuItem<String>(
                              value: 'share',
                              child: Row(
                                children: [
                                  Icon(LucideIcons.share2, size: 18),
                                  SizedBox(width: 10),
                                  Text(
                                    HomeStrings.share,
                                    style: TextStyle(fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                            PopupMenuItem<String>(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(LucideIcons.trash,
                                      color: Colors.redAccent, size: 18),
                                  const SizedBox(width: 10),
                                  const Text(
                                    HomeStrings.deleteReport,
                                    style: TextStyle(
                                      color: Colors.redAccent,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const PopupMenuItem<String>(
                              value: 'report',
                              child: Row(
                                children: [
                                  Icon(LucideIcons.flag,
                                      size: 18, color: Colors.amber),
                                  SizedBox(width: 10),
                                  Text(
                                    HomeStrings.reportIssue,
                                    style: TextStyle(fontSize: 14),
                                  ),
                                ],
                              ),
                            ),
                            const PopupMenuItem<String>(
                              value: 'civic_lens',
                              child: Row(
                                children: [
                                  Icon(LucideIcons.bot,
                                      size: 18, color: Color(0xFF38BDF8)),
                                  SizedBox(width: 10),
                                  Text(
                                    'XARN',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  // 2. Assigned Officer Row
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.person,
                          size: 14,
                          color: Color(0xFF38BDF8),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Assigned to: ${widget.issue.assignedOfficer ?? 'Inspector Sharma'} · ${widget.issue.department ?? 'PWD Dept'}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF38BDF8),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Gap before Title
                  const SizedBox(height: 10),

                  // 3. Title
                  if (widget.issue.title.isNotEmpty)
                    GestureDetector(
                      onTap: () => _openDetailScreen(context),
                      child: Text(
                        widget.issue.title,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                          height: 1.25,
                          color: textColor,
                        ),
                      ),
                    ),

                  // Gap before Location & Category
                  const SizedBox(height: 8),

                  // 4. Location & Category Row
                  Row(
                    children: [
                      const Icon(
                        LucideIcons.mapPin,
                        size: 15,
                        color: Color(0xFF60A5FA),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          widget.issue.rawIssue.location.isNotEmpty
                              ? widget.issue.rawIssue.location
                              : 'Sector 22, Delhi',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : AppColors.secondaryText,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (widget.issue.category.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1E293B)
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            widget.issue.category,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? const Color(0xFF94A3B8)
                                  : Colors.black87,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Gap before Description
                  const SizedBox(height: 10),

                  // 5. Description (with Read More toggle)
                  if (widget.issue.description.isNotEmpty)
                    InkWell(
                      onTap: () => setState(() => _isExpanded = !_isExpanded),
                      borderRadius: BorderRadius.circular(4),
                      child: RichText(
                        text: TextSpan(
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.45,
                            color: isDark
                                ? const Color(0xFFCBD5E1)
                                : Colors.black87,
                          ),
                          children: [
                            TextSpan(
                              text: (_isExpanded ||
                                      widget.issue.description.length <= 110)
                                  ? widget.issue.description
                                  : '${widget.issue.description.substring(0, 100)}... ',
                            ),
                            if (widget.issue.description.length > 110)
                              TextSpan(
                                text: _isExpanded ? ' Show less' : 'Read more',
                                style: const TextStyle(
                                  color: Color(0xFF38BDF8),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                  // Gap before Image
                  const SizedBox(height: 10),

                  // 6. Image Section (Below Description)
                  if (widget.issue.imageUrl != null ||
                      widget.issue.imageUrls.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: GestureDetector(
                          onTap: () => _openDetailScreen(context),
                          child: _buildFeedImage(
                            widget.issue.imageUrl ??
                                widget.issue.imageUrls.first,
                            isDark,
                          ),
                        ),
                      ),
                    ),

                  // 7. Action Bar
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildActionItem(
                          icon: LucideIcons.messageCircle,
                          count: widget.issue.comments.toString(),
                          color: subtitleColor,
                          tooltip: 'Comments',
                          onTap: () => _openDetailScreen(context),
                        ),
                        ScaleTransition(
                          scale: _heartScaleAnim,
                          child: _buildActionItem(
                            icon: isLiked
                                ? Icons.favorite
                                : Icons.favorite_border,
                            color: isLiked ? Colors.pink : subtitleColor,
                            count: likeCount.toString(),
                            tooltip: isLiked ? 'Unlike' : 'Like',
                            onTap: _handleLike,
                          ),
                        ),
                        _buildActionItem(
                          icon: Icons.share_outlined,
                          count: widget.issue.shares > 0
                              ? widget.issue.shares.toString()
                              : '',
                          color: subtitleColor,
                          tooltip: 'Share issue',
                          onTap: () async {
                            Share.share(
                              'Civic Issue: ${widget.issue.title}\nCategory: ${widget.issue.category}\nStatus: ${widget.issue.status}\nhttps://aigovern.app/issues/${widget.issue.id}',
                            );
                            await IssueService().incrementShare(widget.issue.id);
                          },
                        ),
                      ],
                    ),
                  ),

                  // Card separator divider
                  const SizedBox(height: 8),
                  Divider(
                    color: isDark
                        ? const Color(0xFF1E293B)
                        : const Color(0xFFE2E8F0),
                    height: 1,
                    thickness: 0.8,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusPill(String status) {
    final s = status.toLowerCase();
    Color color = const Color(0xFFF59E0B); // Amber for Pending
    String label = 'Pending';
    IconData icon = LucideIcons.clock;

    if (s.contains('resolve') || s.contains('solve') || s.contains('close')) {
      color = const Color(0xFF10B981);
      label = 'Solved';
      icon = LucideIcons.check;
    } else if (s.contains('progress')) {
      color = const Color(0xFF38BDF8);
      label = 'In Progress';
      icon = LucideIcons.settings;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color, width: 1.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 3.5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionItem({
    required IconData icon,
    required Color color,
    required String count,
    required VoidCallback onTap,
    String? tooltip,
  }) {
    return Tooltip(
      message: tooltip ?? '',
      child: Semantics(
        button: true,
        label: tooltip ?? (count.isNotEmpty ? '$count items' : 'Action'),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: color),
                if (count.isNotEmpty) ...[
                  const SizedBox(width: 4),
                  Text(
                    count,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: color,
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

  Widget _buildFeedImage(String url, bool isDark) {
    if (url.startsWith('data:image')) {
      try {
        final commaIndex = url.indexOf(',');
        final base64Data = commaIndex != -1 ? url.substring(commaIndex + 1) : url;
        final bytes = base64Decode(base64Data);
        return Image.memory(
          bytes,
          width: double.infinity,
          height: 195,
          fit: BoxFit.cover,
        );
      } catch (e) {
        debugPrint('Base64 decode error in feed card: $e');
      }
    }

    return CachedNetworkImage(
      imageUrl: url,
      width: double.infinity,
      height: 195,
      fit: BoxFit.cover,
      placeholder: (context, u) => Container(
        height: 195,
        color: isDark ? AppColors.cardDark : Colors.grey.shade200,
        child: const Center(
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      errorWidget: (context, u, error) => Container(
        height: 195,
        color: isDark ? AppColors.cardDark : Colors.grey.shade200,
        child: const Center(
          child: Icon(Icons.broken_image_rounded, color: Colors.grey, size: 36),
        ),
      ),
    );
  }
}

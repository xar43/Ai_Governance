import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../utils/lucide_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../../utils/dummy_data.dart';
import '../../theme/app_colors.dart';
import '../chatbot/civic_ai_lens_screen.dart';
import '../profile/profile_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';
import '../../core/issue_service.dart';

class IssueDetailScreen extends StatefulWidget {
  final Issue issue;
  const IssueDetailScreen({super.key, required this.issue});

  @override
  State<IssueDetailScreen> createState() => _IssueDetailScreenState();
}

class _IssueDetailScreenState extends State<IssueDetailScreen> {
  final _scrollController = ScrollController();
  final _commentCtrl = TextEditingController();
  final _pageController = PageController();

  late bool _upvoted;
  late int _upvoteCount;
  bool _isSaved = false;
  bool _isDescExpanded = false;
  bool _isPostingComment = false;
  int _currentImageIndex = 0;

  // Local likes tracking for comments
  final Map<String, int> _commentLikes = {
    'demo_1': 12,
    'demo_2': 8,
  };
  final Set<String> _likedComments = {};

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    _upvoted = uid != null && widget.issue.upvotedBy.contains(uid);
    _upvoteCount = widget.issue.upvotes;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _commentCtrl.dispose();
    _pageController.dispose();
    super.dispose();
  }

  String _formatCommentTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  String _formatCount(int count) {
    if (count >= 1000) {
      final k = (count / 1000).toStringAsFixed(1);
      return '${k.endsWith('.0') ? k.substring(0, k.length - 2) : k}k';
    }
    return '$count';
  }

  void _scrollToComments() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _postComment() async {
    final text = _commentCtrl.text.trim();
    if (text.isEmpty || _isPostingComment) return;

    setState(() => _isPostingComment = true);
    try {
      await IssueService().addComment(widget.issue.id, text);
      _commentCtrl.clear();
      if (mounted) {
        FocusScope.of(context).unfocus();
        _scrollToComments();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Comment posted successfully!'),
            backgroundColor: Color(0xFF1D64EC),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to post comment: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPostingComment = false);
      }
    }
  }

  void _toggleSave() {
    setState(() => _isSaved = !_isSaved);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isSaved ? 'Issue saved to bookmarks' : 'Issue removed from bookmarks'),
        backgroundColor: const Color(0xFF1D64EC),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _toggleCommentLike(String id, int current) {
    setState(() {
      if (_likedComments.contains(id)) {
        _likedComments.remove(id);
        _commentLikes[id] = (_commentLikes[id] ?? current) - 1;
      } else {
        _likedComments.add(id);
        _commentLikes[id] = (_commentLikes[id] ?? current) + 1;
      }
    });
  }

  void _showAddEvidenceSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF0F1A2E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF334155) : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Add Evidence',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Help authorities verify and expedite this issue by attaching geo-tagged photos or details.',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? const Color(0xFF94A3B8) : AppColors.secondaryText,
                  ),
                ),
                const SizedBox(height: 20),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1D64EC).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(LucideIcons.camera, color: Color(0xFF1D64EC), size: 20),
                  ),
                  title: Text(
                    'Take a Photo',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : AppColors.darkText,
                    ),
                  ),
                  subtitle: const Text('Capture live condition at location'),
                  onTap: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Opening camera...')),
                    );
                  },
                ),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1D64EC).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(LucideIcons.image, color: Color(0xFF1D64EC), size: 20),
                  ),
                  title: Text(
                    'Upload from Gallery',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : AppColors.darkText,
                    ),
                  ),
                  subtitle: const Text('Select photos or video files'),
                  onTap: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Opening gallery...')),
                    );
                  },
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openFullScreenImage(BuildContext context, int initialIndex) {
    final images = widget.issue.imageUrls.isNotEmpty
        ? widget.issue.imageUrls
        : ['https://images.unsplash.com/photo-1515162816999-a0c47dc192f7?w=800'];

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(
              'Evidence Images (${images.length})',
              style: const TextStyle(fontSize: 16),
            ),
          ),
          body: PageView.builder(
            itemCount: images.length,
            controller: PageController(initialPage: initialIndex),
            itemBuilder: (context, idx) {
              return Center(
                child: InteractiveViewer(
                  child: _buildImageWidget(
                    images[idx],
                    fit: BoxFit.contain,
                    forFullScreen: true,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildImageWidget(
    String url, {
    BoxFit fit = BoxFit.cover,
    bool isDark = true,
    bool forFullScreen = false,
  }) {
    if (url.startsWith('data:image')) {
      try {
        final commaIndex = url.indexOf(',');
        final base64Data = commaIndex != -1 ? url.substring(commaIndex + 1) : url;
        final bytes = base64Decode(base64Data);
        return Image.memory(
          bytes,
          fit: fit,
          width: double.infinity,
          height: double.infinity,
        );
      } catch (e) {
        debugPrint('Error decoding base64 image in detail: $e');
      }
    }

    return CachedNetworkImage(
      imageUrl: url,
      fit: fit,
      placeholder: (_, __) => Container(
        color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade200,
        child: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: forFullScreen ? Colors.white : null,
          ),
        ),
      ),
      errorWidget: (_, __, ___) => Container(
        color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade300,
        child: Icon(
          Icons.broken_image,
          size: forFullScreen ? 60 : 36,
          color: forFullScreen ? Colors.white54 : Colors.grey,
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 24),
            SizedBox(width: 10),
            Text('Delete Report', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
        content: const Text(
          'Are you sure you want to permanently delete this report? This action cannot be undone.',
          style: TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Deleting report...')),
              );

              try {
                await IssueService().deleteIssue(
                  widget.issue.id,
                  imageUrls: widget.issue.imageUrls,
                );
                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Report deleted successfully'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Theme color tokens matching the reference screenshot
    final bg = isDark ? const Color(0xFF070D18) : AppColors.bgLight;
    final cardBg = isDark ? const Color(0xFF0F1A2E) : Colors.white;
    final cardBorder = isDark ? const Color(0xFF1C2B47) : const Color(0xFFE2E8F0);
    final text = isDark ? Colors.white : AppColors.darkText;
    final subtext = isDark ? const Color(0xFF94A3B8) : AppColors.secondaryText;
    final dimText = isDark ? const Color(0xFF64748B) : Colors.grey.shade500;
    const accentBlue = Color(0xFF1D64EC);

    final images = widget.issue.imageUrls.isNotEmpty
        ? widget.issue.imageUrls
        : ['https://images.unsplash.com/photo-1515162816999-a0c47dc192f7?w=800'];

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF070D18) : AppColors.govBlue,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Issue Details',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.share2, color: Colors.white, size: 20),
            onPressed: () {
              Share.share(
                'Civic Issue: ${widget.issue.title}\nCategory: ${widget.issue.category}\nStatus: ${widget.issue.status}\nLocation: ${widget.issue.location}',
              );
              IssueService().incrementShare(widget.issue.id);
            },
            tooltip: 'Share',
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (val) {
              if (val == 'delete') {
                _confirmDelete(context);
              } else if (val == 'share') {
                Share.share(
                  'Civic Issue: ${widget.issue.title}\nLocation: ${widget.issue.location}',
                );
                IssueService().incrementShare(widget.issue.id);
              } else if (val == 'copy') {
                Clipboard.setData(ClipboardData(text: widget.issue.id));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Issue ID copied to clipboard')),
                );
              } else if (val == 'civic_lens') {
                final textToAnalyze = widget.issue.description.trim().isNotEmpty
                    ? '${widget.issue.title}. ${widget.issue.description.trim()}'
                    : widget.issue.title;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CivicAiLensScreen(initialPrompt: textToAnalyze),
                  ),
                );
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'copy',
                child: Row(
                  children: [
                    Icon(LucideIcons.copy, size: 16),
                    SizedBox(width: 8),
                    Text('Copy Issue ID'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'share',
                child: Row(
                  children: [
                    Icon(LucideIcons.share2, size: 16),
                    SizedBox(width: 8),
                    Text('Share Issue'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(LucideIcons.trash, size: 16, color: Colors.redAccent),
                    SizedBox(width: 8),
                    Text('Delete Report', style: TextStyle(color: Colors.redAccent)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'civic_lens',
                child: Row(
                  children: [
                    Icon(LucideIcons.bot, size: 16, color: Color(0xFF38BDF8)),
                    SizedBox(width: 8),
                    Text('XARN'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ==========================================
                  // 1. MAIN HERO & INFO & ACTION CARD
                  // ==========================================
                  _buildMainCard(
                    context: context,
                    isDark: isDark,
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    text: text,
                    subtext: subtext,
                    dimText: dimText,
                    images: images,
                  ),

                  const SizedBox(height: 12),

                  // ==========================================
                  // 2. ISSUE DESCRIPTION CARD
                  // ==========================================
                  _buildDescriptionCard(
                    isDark: isDark,
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    text: text,
                    subtext: subtext,
                  ),

                  const SizedBox(height: 12),

                  // ==========================================
                  // 3. STATUS TIMELINE CARD
                  // ==========================================
                  _buildStatusTimelineCard(
                    isDark: isDark,
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    text: text,
                    subtext: subtext,
                    dimText: dimText,
                  ),

                  const SizedBox(height: 12),

                  // ==========================================
                  // 4. OFFICIAL RESPONSE CARD
                  // ==========================================
                  _buildOfficialResponseCard(
                    isDark: isDark,
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    text: text,
                    subtext: subtext,
                    dimText: dimText,
                  ),

                  const SizedBox(height: 12),

                  // ==========================================
                  // 5. COMMUNITY DISCUSSION CARD
                  // ==========================================
                  _buildCommunityDiscussionCard(
                    isDark: isDark,
                    cardBg: cardBg,
                    cardBorder: cardBorder,
                    text: text,
                    subtext: subtext,
                    dimText: dimText,
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),

          // ==========================================
          // 6. BOTTOM STICKY INPUT BAR
          // ==========================================
          _buildBottomInputBar(
            isDark: isDark,
            bg: bg,
            cardBorder: cardBorder,
            text: text,
            dimText: dimText,
            accentBlue: accentBlue,
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // CARD 1: MAIN CARD (Thumbnail + Title + Info Grid + Action Bar)
  // =========================================================================
  Widget _buildMainCard({
    required BuildContext context,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color text,
    required Color subtext,
    required Color dimText,
    required List<String> images,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Row: Thumbnail (Left) + Details (Right)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Image Thumbnail with 1/N pill and expand icon
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 110,
                  height: 110,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PageView.builder(
                        controller: _pageController,
                        itemCount: images.length,
                        onPageChanged: (i) => setState(() => _currentImageIndex = i),
                        itemBuilder: (_, i) => _buildImageWidget(
                          images[i],
                          fit: BoxFit.cover,
                          isDark: isDark,
                        ),
                      ),
                      // 1/N overlay badge
                      Positioned(
                        top: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${_currentImageIndex + 1}/${images.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      // Expand / Fullscreen icon button
                      Positioned(
                        bottom: 6,
                        right: 6,
                        child: GestureDetector(
                          onTap: () => _openFullScreenImage(context, _currentImageIndex),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(
                              LucideIcons.maximize,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(width: 12),

              // Right: Status Badge + Title + Short Description
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStatusPill(widget.issue.status),
                    const SizedBox(height: 6),
                    Text(
                      widget.issue.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: text,
                        height: 1.25,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.issue.description,
                      style: TextStyle(
                        fontSize: 12,
                        color: subtext,
                        height: 1.35,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          Divider(color: cardBorder, height: 1, thickness: 1),
          const SizedBox(height: 14),

          // Info Grid: 2 rows of 3 columns
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildInfoItem(
                  icon: LucideIcons.mapPin,
                  label: 'Location',
                  value: widget.issue.location,
                  text: text,
                  dimText: dimText,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildInfoItem(
                  icon: LucideIcons.grid,
                  label: 'Category',
                  value: widget.issue.category,
                  text: text,
                  dimText: dimText,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildInfoItem(
                  icon: LucideIcons.calendar,
                  label: 'Reported On',
                  value: DateFormat('dd MMM yyyy').format(widget.issue.createdAt),
                  text: text,
                  dimText: dimText,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProfileScreen(
                          userId: widget.issue.reporter.id,
                          initialName: widget.issue.reporter.name,
                          initialHandle: widget.issue.reporter.handle,
                          initialAvatarUrl: widget.issue.reporter.avatarUrl,
                        ),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: _buildInfoItem(
                    icon: LucideIcons.user,
                    label: 'Reported By',
                    value: widget.issue.reporter.handle.isNotEmpty
                        ? '${widget.issue.reporter.name} · ${widget.issue.reporter.handle}'
                        : widget.issue.reporter.name,
                    text: text,
                    dimText: dimText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildInfoItem(
                  icon: LucideIcons.building2,
                  label: 'Assigned To',
                  value: 'Municipal Corporation\nof Delhi · Ward 42',
                  text: text,
                  dimText: dimText,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _buildPriorityBadge(widget.issue.priority),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          Divider(color: cardBorder, height: 1, thickness: 1),
          const SizedBox(height: 12),

          // Action Bar: Support (Like) | Comments | Save | Add Evidence
          Row(
            children: [
              // 1. Support (Upvote)
              Expanded(
                flex: 3,
                child: _buildPillActionButton(
                  icon: LucideIcons.thumbsUp,
                  label: '${_formatCount(_upvoteCount)} Support',
                  isSelected: _upvoted,
                  activeColor: const Color(0xFF1D64EC),
                  cardBorder: cardBorder,
                  textColor: text,
                  subtext: subtext,
                  onTap: () async {
                    setState(() {
                      _upvoted = !_upvoted;
                      if (_upvoted) {
                        _upvoteCount++;
                      } else {
                        _upvoteCount--;
                      }
                    });

                    try {
                      await IssueService().toggleUpvote(widget.issue.id);
                    } catch (_) {
                      if (mounted) {
                        setState(() {
                          _upvoted = !_upvoted;
                          _upvoteCount = widget.issue.upvotes;
                        });
                      }
                    }
                  },
                ),
              ),
              const SizedBox(width: 6),

              // 2. Comments
              Expanded(
                flex: 3,
                child: _buildPillActionButton(
                  icon: LucideIcons.messageSquare,
                  label: '${_formatCount(widget.issue.commentsCount)} Comments',
                  isSelected: false,
                  cardBorder: cardBorder,
                  textColor: text,
                  subtext: subtext,
                  onTap: _scrollToComments,
                ),
              ),
              const SizedBox(width: 6),

              // 3. Save
              Expanded(
                flex: 2,
                child: _buildPillActionButton(
                  icon: _isSaved ? Icons.bookmark : LucideIcons.bookmark,
                  label: 'Save',
                  isSelected: _isSaved,
                  activeColor: const Color(0xFF1D64EC),
                  cardBorder: cardBorder,
                  textColor: text,
                  subtext: subtext,
                  onTap: _toggleSave,
                ),
              ),
              const SizedBox(width: 6),

              // 4. Add Evidence (Solid Blue)
              Expanded(
                flex: 3,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showAddEvidenceSheet(context),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1D64EC),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(LucideIcons.paperclip, size: 14, color: Colors.white),
                          SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Add Evidence',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // CARD 2: ISSUE DESCRIPTION CARD (Expandable with Show More/Less)
  // =========================================================================
  Widget _buildDescriptionCard({
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color text,
    required Color subtext,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.fileText, size: 18, color: Color(0xFF3B82F6)),
              SizedBox(width: 8),
              Text(
                'Issue Description',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            widget.issue.description,
            style: TextStyle(
              fontSize: 13,
              color: subtext,
              height: 1.45,
            ),
            maxLines: _isDescExpanded ? null : 3,
            overflow: _isDescExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () => setState(() => _isDescExpanded = !_isDescExpanded),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _isDescExpanded ? 'Show Less' : 'Show More',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF3B82F6),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  _isDescExpanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                  size: 14,
                  color: const Color(0xFF3B82F6),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================================
  // CARD 3: STATUS TIMELINE CARD (Horizontal Stepper)
  // =========================================================================
  Widget _buildStatusTimelineCard({
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color text,
    required Color subtext,
    required Color dimText,
  }) {
    // Determine status index: 0 = Reported, 1 = Under Review, 2 = In Progress, 3 = Resolved
    final s = widget.issue.status.toLowerCase();
    int activeStep = 1; // Default "Under Review" like in reference screenshot
    if (s.contains('resolve') || s.contains('close') || s.contains('solved')) {
      activeStep = 3;
    } else if (s.contains('progress')) {
      activeStep = 2;
    } else if (s.contains('report') || s.contains('open')) {
      activeStep = 0;
    }

    final reportedDateStr = DateFormat('dd MMM, hh:mm a').format(widget.issue.createdAt);
    final reviewDate = widget.issue.createdAt.add(const Duration(hours: 25));
    final reviewDateStr = DateFormat('dd MMM, hh:mm a').format(reviewDate);

    final steps = [
      _TimelineStep(
        title: 'Reported',
        time: reportedDateStr,
        icon: LucideIcons.fileText,
        isCompleted: activeStep >= 0,
        isActive: activeStep == 0,
        color: const Color(0xFF1D64EC),
      ),
      _TimelineStep(
        title: 'Under Review',
        time: activeStep >= 1 ? reviewDateStr : '—',
        icon: LucideIcons.search,
        isCompleted: activeStep >= 1,
        isActive: activeStep == 1,
        color: const Color(0xFFF59E0B),
      ),
      _TimelineStep(
        title: 'In Progress',
        time: activeStep >= 2 ? 'In Progress' : '—',
        icon: LucideIcons.settings,
        isCompleted: activeStep >= 2,
        isActive: activeStep == 2,
        color: const Color(0xFF3B82F6),
      ),
      _TimelineStep(
        title: 'Resolved',
        time: activeStep >= 3 ? 'Resolved' : '—',
        icon: LucideIcons.check,
        isCompleted: activeStep >= 3,
        isActive: activeStep == 3,
        color: const Color(0xFF10B981),
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.clock, size: 18, color: Color(0xFF3B82F6)),
              SizedBox(width: 8),
              Text(
                'Status Timeline',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Stepper Row
          LayoutBuilder(
            builder: (context, constraints) {
              return Column(
                children: [
                  // Nodes and connecting lines
                  Row(
                    children: [
                      for (int i = 0; i < steps.length; i++) ...[
                        // Node Circle
                        _buildTimelineNode(steps[i]),
                        // Connecting line
                        if (i < steps.length - 1)
                          Expanded(
                            child: Container(
                              height: 2,
                              color: steps[i + 1].isCompleted
                                  ? (steps[i + 1].isActive
                                      ? const Color(0xFFF59E0B)
                                      : const Color(0xFF1D64EC))
                                  : (isDark ? const Color(0xFF24334D) : Colors.grey.shade300),
                            ),
                          ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Text labels row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: steps.map((step) {
                      final isHighlight = step.isActive;
                      return SizedBox(
                        width: constraints.maxWidth / 4,
                        child: Column(
                          children: [
                            Text(
                              step.title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isHighlight ? FontWeight.bold : FontWeight.w500,
                                color: isHighlight
                                    ? step.color
                                    : (step.isCompleted ? text : dimText),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              step.time,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                color: dimText,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineNode(_TimelineStep step) {
    if (step.isActive) {
      return Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: const Color(0xFF111C30),
          shape: BoxShape.circle,
          border: Border.all(color: step.color, width: 2),
          boxShadow: [
            BoxShadow(
              color: step.color.withValues(alpha: 0.35),
              blurRadius: 6,
              spreadRadius: 1,
            ),
          ],
        ),
        child: Center(
          child: Icon(step.icon, size: 14, color: step.color),
        ),
      );
    } else if (step.isCompleted) {
      return Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: step.color,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(step.icon, size: 14, color: Colors.white),
        ),
      );
    } else {
      return Container(
        width: 32,
        height: 32,
        decoration: const BoxDecoration(
          color: Color(0xFF152238),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(step.icon, size: 14, color: Color(0xFF64748B)),
        ),
      );
    }
  }

  // =========================================================================
  // CARD 4: OFFICIAL RESPONSE CARD
  // =========================================================================
  Widget _buildOfficialResponseCard({
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color text,
    required Color subtext,
    required Color dimText,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(LucideIcons.shieldCheck, size: 18, color: Color(0xFF3B82F6)),
              SizedBox(width: 8),
              Text(
                'Official Response',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Inset container
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0B1424) : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? const Color(0xFF19273E) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Building Icon in square box
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF14233C) : const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark ? const Color(0xFF1E3254) : const Color(0xFFDBEAFE),
                    ),
                  ),
                  child: const Center(
                    child: Icon(
                      LucideIcons.building2,
                      size: 20,
                      color: Color(0xFF60A5FA),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Department Name, Date & Message
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Municipal Corporation of Delhi',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: text,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            DateFormat('dd MMM, hh:mm a').format(
                              widget.issue.createdAt.add(const Duration(hours: 28)),
                            ),
                            style: TextStyle(fontSize: 11, color: dimText),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'The issue has been identified and will be added to the maintenance work list. Action will be taken soon.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: subtext,
                          height: 1.4,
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
    );
  }

  // =========================================================================
  // CARD 5: COMMUNITY DISCUSSION CARD
  // =========================================================================
  Widget _buildCommunityDiscussionCard({
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color text,
    required Color subtext,
    required Color dimText,
  }) {
    return StreamBuilder<List<IssueComment>>(
      stream: IssueService().getCommentsStream(widget.issue.id),
      builder: (context, snapshot) {
        final comments = snapshot.data ?? [];
        final count = comments.isNotEmpty ? comments.length : widget.issue.commentsCount;

        return Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Row: "Community Discussion" ... "$count comments >"
              Row(
                children: [
                  const Icon(LucideIcons.messageSquare, size: 18, color: Color(0xFF3B82F6)),
                  const SizedBox(width: 8),
                  const Text(
                    'Community Discussion',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: _scrollToComments,
                    child: Row(
                      children: [
                        Text(
                          '$count comments',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF3B82F6),
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(LucideIcons.chevronRight, size: 14, color: Color(0xFF3B82F6)),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Live comments from Firestore
              if (comments.isNotEmpty) ...[
                Column(
                  children: [
                    for (int i = 0; i < comments.length; i++) ...[
                      _buildCommentItem(
                        id: comments[i].id,
                        name: comments[i].userName,
                        avatarUrl: comments[i].userAvatar,
                        time: _formatCommentTime(comments[i].createdAt),
                        text: comments[i].text,
                        likes: _commentLikes[comments[i].id] ?? 0,
                        isDark: isDark,
                        primaryText: text,
                        subtext: subtext,
                        dimText: dimText,
                      ),
                      if (i < comments.length - 1)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Divider(color: cardBorder, height: 1, thickness: 1),
                        ),
                    ],
                  ],
                ),
              ] else ...[
                  _buildCommentItem(
                    id: 'demo_1',
                    name: 'Rohit Sharma',
                    avatarUrl: 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=150',
                    time: '2h ago',
                    text: "I live nearby too. It's really deep. Please fix this soon.",
                    likes: _commentLikes['demo_1'] ?? 12,
                    isDark: isDark,
                    primaryText: text,
                    subtext: subtext,
                    dimText: dimText,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Divider(color: cardBorder, height: 1, thickness: 1),
                  ),
                  _buildCommentItem(
                    id: 'demo_2',
                    name: 'Priya Singh',
                    isVerified: true,
                    avatarUrl: 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=150',
                    time: '3h ago',
                    text: "I've added a photo from today. The condition hasn't changed.",
                    photoThumbnailUrl:
                        'https://images.unsplash.com/photo-1515162816999-a0c47dc192f7?w=150',
                    likes: _commentLikes['demo_2'] ?? 8,
                    isDark: isDark,
                    primaryText: text,
                    subtext: subtext,
                    dimText: dimText,
                  ),
                ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildCommentItem({
    required String id,
    required String name,
    required String avatarUrl,
    required String time,
    required String text,
    required int likes,
    required bool isDark,
    required Color primaryText,
    required Color subtext,
    required Color dimText,
    bool isVerified = false,
    String? photoThumbnailUrl,
  }) {
    final isLiked = _likedComments.contains(id);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Avatar
        CircleAvatar(
          radius: 18,
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.grey.shade200,
          child: ClipOval(
            child: CachedNetworkImage(
              imageUrl: avatarUrl,
              width: 36,
              height: 36,
              fit: BoxFit.cover,
              placeholder: (_, __) => Icon(Icons.person, size: 18, color: dimText),
              errorWidget: (_, __, ___) => Icon(Icons.person, size: 18, color: dimText),
            ),
          ),
        ),

        const SizedBox(width: 12),

        // Comment content
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User Name, Verified badge & Time
              Row(
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: primaryText,
                    ),
                  ),
                  if (isVerified) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.verified, size: 13, color: Color(0xFF3B82F6)),
                  ],
                  const SizedBox(width: 6),
                  Text(
                    '· $time',
                    style: TextStyle(fontSize: 11, color: dimText),
                  ),
                  const Spacer(),
                  Icon(Icons.more_vert, size: 16, color: dimText),
                ],
              ),
              const SizedBox(height: 4),

              // Comment Text
              Text(
                text,
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? const Color(0xFFCBD5E1) : AppColors.darkText,
                  height: 1.4,
                ),
              ),

              // Photo attachment if present
              if (photoThumbnailUrl != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: CachedNetworkImage(
                        imageUrl: photoThumbnailUrl,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF152238) : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '+1 photo',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: dimText,
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 8),

              // Like and Reply Actions
              Row(
                children: [
                  GestureDetector(
                    onTap: () => _toggleCommentLike(id, likes),
                    child: Row(
                      children: [
                        Icon(
                          isLiked ? Icons.favorite : LucideIcons.heart,
                          size: 14,
                          color: isLiked ? Colors.redAccent : dimText,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$likes',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: isLiked ? Colors.redAccent : dimText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: () {
                      _commentCtrl.text = '@$name ';
                      FocusScope.of(context).requestFocus();
                    },
                    child: Text(
                      'Reply',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: dimText,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // =========================================================================
  // 6. BOTTOM INPUT BAR
  // =========================================================================
  Widget _buildBottomInputBar({
    required bool isDark,
    required Color bg,
    required Color cardBorder,
    required Color text,
    required Color dimText,
    required Color accentBlue,
  }) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          border: Border(top: BorderSide(color: cardBorder)),
        ),
        child: Row(
          children: [
            // Rounded input field with photo icon
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F1A2E) : Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: cardBorder),
                ),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => _showAddEvidenceSheet(context),
                      child: Icon(
                        LucideIcons.image,
                        size: 20,
                        color: dimText,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _commentCtrl,
                        style: TextStyle(fontSize: 14, color: text),
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _postComment(),
                        decoration: InputDecoration(
                          hintText: 'Add a comment...',
                          hintStyle: TextStyle(color: dimText, fontSize: 14),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(width: 10),

            // Circular blue send button
            GestureDetector(
              onTap: _isPostingComment ? null : _postComment,
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: Color(0xFF1D64EC),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: _isPostingComment
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Icon(
                          Icons.send_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================================
  // HELPER WIDGETS (Status Pill, Info Item, Priority Badge, Pill Button)
  // =========================================================================
  Widget _buildStatusPill(String status) {
    Color color = const Color(0xFFF59E0B); // Amber
    String label = 'Pending';
    IconData icon = LucideIcons.clock;

    final s = status.toLowerCase();
    if (s.contains('resolve') || s.contains('close') || s.contains('solved')) {
      color = const Color(0xFF10B981); // Green
      label = 'Resolved';
      icon = LucideIcons.check;
    } else if (s.contains('progress')) {
      color = const Color(0xFF3B82F6); // Blue
      label = 'In Progress';
      icon = LucideIcons.settings;
    } else if (s.contains('review')) {
      color = const Color(0xFFF59E0B);
      label = 'Under Review';
      icon = LucideIcons.search;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriorityBadge(String priority) {
    final isHigh = priority.toLowerCase() == 'high' ||
        priority.toLowerCase() == 'critical' ||
        priority.toLowerCase() == 'urgent';

    final color = isHigh ? const Color(0xFFEF4444) : const Color(0xFF3B82F6);
    final label = isHigh ? 'High Priority' : 'Normal Priority';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isHigh ? Icons.error_outline_rounded : LucideIcons.info,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoItem({
    required IconData icon,
    required String label,
    required String value,
    required Color text,
    required Color dimText,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14, color: dimText),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: dimText,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: text,
                  height: 1.2,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPillActionButton({
    required IconData icon,
    required String label,
    required bool isSelected,
    required Color cardBorder,
    required Color textColor,
    required Color subtext,
    required VoidCallback onTap,
    Color activeColor = const Color(0xFF1D64EC),
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 38,
          decoration: BoxDecoration(
            color: isSelected ? activeColor.withValues(alpha: 0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? activeColor : cardBorder,
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 13,
                color: isSelected ? activeColor : subtext,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? activeColor : textColor,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineStep {
  final String title;
  final String time;
  final IconData icon;
  final bool isCompleted;
  final bool isActive;
  final Color color;

  const _TimelineStep({
    required this.title,
    required this.time,
    required this.icon,
    required this.isCompleted,
    required this.isActive,
    required this.color,
  });
}

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/dummy_data.dart';
import '../../../utils/lucide_icons.dart';
import '../home_strings.dart';
import '../models/civic_issue_model.dart';
import 'issue_feed_card.dart';

/// Twitter-style civic issue feed with category filter chips and empty/error states.
class CivicFeedBody extends StatefulWidget {
  final Function(double lat, double lng, String id)? onIssueTapped;
  final ScrollController? scrollController;
  final String searchQuery;
  final Stream<List<Issue>> issuesStream;

  const CivicFeedBody({
    super.key,
    this.onIssueTapped,
    this.scrollController,
    this.searchQuery = '',
    required this.issuesStream,
  });

  @override
  State<CivicFeedBody> createState() => _CivicFeedBodyState();
}

class _CivicFeedBodyState extends State<CivicFeedBody> {
  late final Stream<List<Issue>> _issuesStream;

  final List<String> _categories = [
    HomeStrings.categoryAll,
    HomeStrings.categoryPending,
    HomeStrings.categorySolved,
    HomeStrings.categoryHighAlert,
    HomeStrings.categoryMyReports,
  ];
  String _selectedCategory = HomeStrings.categoryAll;

  List<Issue>? _lastRawIssues;
  String? _lastSearchQuery;
  String? _lastCategory;
  List<CivicIssueModel> _cachedFilteredIssues = [];

  @override
  void initState() {
    super.initState();
    _issuesStream = widget.issuesStream;
  }

  String _formatTimestamp(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inDays > 0) return '${diff.inDays}d';
    if (diff.inHours > 0) return '${diff.inHours}h';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m';
    return 'Just now';
  }

  List<CivicIssueModel> _computeFilteredIssues(
    List<Issue> issuesFromDb,
    String? currentUserId,
  ) {
    if (_lastRawIssues != null &&
        _lastRawIssues!.length == issuesFromDb.length &&
        identical(_lastRawIssues, issuesFromDb) &&
        _lastSearchQuery == widget.searchQuery &&
        _lastCategory == _selectedCategory) {
      return _cachedFilteredIssues;
    }

    _lastRawIssues = issuesFromDb;
    _lastSearchQuery = widget.searchQuery;
    _lastCategory = _selectedCategory;

    final q = widget.searchQuery.toLowerCase();

    final List<CivicIssueModel> result = [];
    for (final issue in issuesFromDb) {
      // Category filter
      bool categoryMatches = false;
      switch (_selectedCategory) {
        case HomeStrings.categoryMyReports:
          categoryMatches =
              currentUserId != null && issue.reporter.id == currentUserId;
          break;
        case HomeStrings.categoryPending:
          categoryMatches = issue.status.toLowerCase() == 'pending';
          break;
        case HomeStrings.categorySolved:
          categoryMatches = issue.status.toLowerCase() == 'resolved' ||
              issue.status.toLowerCase() == 'solved';
          break;
        case HomeStrings.categoryHighAlert:
          categoryMatches = issue.priority.toLowerCase() == 'high' ||
              issue.priority.toLowerCase() == 'urgent';
          break;
        case HomeStrings.categoryAll:
        default:
          categoryMatches = true;
      }
      if (!categoryMatches) continue;

      // Search filter
      if (q.isNotEmpty) {
        final matches = issue.title.toLowerCase().contains(q) ||
            issue.description.toLowerCase().contains(q) ||
            issue.category.toLowerCase().contains(q);
        if (!matches) continue;
      }

      final bool isLiked = currentUserId != null &&
          issue.upvotedBy.contains(currentUserId);

      result.add(
        CivicIssueModel(
          rawIssue: issue,
          id: issue.id,
          reporterId: issue.reporter.id,
          username: issue.reporter.name,
          handle: issue.reporter.handle,
          avatarUrl: issue.reporter.avatarUrl,
          timestamp: _formatTimestamp(issue.createdAt),
          title: issue.title,
          description: issue.description,
          category: issue.category,
          status: issue.status,
          priority: issue.priority,
          likes: issue.upvotes,
          isLikedByMe: isLiked,
          comments: issue.commentsCount,
          shares: issue.shares,
          imageUrl: issue.imageUrls.isNotEmpty ? issue.imageUrls.first : null,
          imageUrls: issue.imageUrls,
          assignedOfficer: issue.assignedOfficer ?? 'Pending Allocation',
          department: issue.department ?? 'Civic Authority',
          latitude: issue.latitude,
          longitude: issue.longitude,
        ),
      );
    }

    _cachedFilteredIssues = result;
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Issue>>(
      stream: _issuesStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Center(
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 32.0, vertical: 48.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      size: 32,
                      color: Colors.redAccent,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    HomeStrings.errorTitle,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    HomeStrings.errorSubtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.white60 : Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: () {
                      setState(() {});
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text(HomeStrings.tryAgain),
                    style: ElevatedButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final issuesFromDb = snapshot.data ?? [];
        final currentUserId = FirebaseAuth.instance.currentUser?.uid;
        final filteredIssues =
            _computeFilteredIssues(issuesFromDb, currentUserId);

        return RefreshIndicator(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : AppColors.headerNavy,
          backgroundColor: Theme.of(context).brightness == Brightness.dark
              ? AppColors.cardDark
              : Colors.white,
          onRefresh: () async {
            await Future.delayed(const Duration(milliseconds: 400));
          },
          child: ListView.builder(
            controller: widget.scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            padding: const EdgeInsets.only(bottom: 24),
            itemCount:
                filteredIssues.isEmpty ? 2 : filteredIssues.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Column(
                  children: [
                    _buildFilterBar(),
                    const SizedBox(height: 8),
                  ],
                );
              }

              if (filteredIssues.isEmpty) {
                return _buildEmptyState(
                    _selectedCategory, widget.searchQuery);
              }

              final civicIssue = filteredIssues[index - 1];
              final itemIdx = index - 1;
              return IssueFeedCard(
                issue: civicIssue,
                onTap: () {
                  final lat = civicIssue.latitude ??
                      civicIssue.rawIssue.latitude ??
                      (28.6139 + ((itemIdx % 5) * 0.007) - 0.014);
                  final lng = civicIssue.longitude ??
                      civicIssue.rawIssue.longitude ??
                      (77.2090 + ((itemIdx % 4) * 0.007) - 0.010);
                  widget.onIssueTapped?.call(lat, lng, civicIssue.id);
                },
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildFilterBar() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? Colors.indigoAccent : AppColors.headerNavy;

    return SizedBox(
      height: 48,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final isSelected = _selectedCategory == category;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Semantics(
              button: true,
              selected: isSelected,
              label: 'Filter by $category',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _selectedCategory = category;
                    });
                  },
                  borderRadius: BorderRadius.circular(20),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? activeColor
                          : (isDark ? AppColors.chipDark : Colors.white),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? activeColor
                            : (isDark ? Colors.white24 : Colors.grey.shade300),
                        width: 1.2,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: activeColor.withValues(alpha: 0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                    ),
                    child: Text(
                      category,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.0,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : (isDark ? Colors.white70 : Colors.black87),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(String filter, String searchQuery) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: (isDark ? Colors.white : Colors.black)
                    .withValues(alpha: 0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(
                searchQuery.isNotEmpty
                    ? LucideIcons.search
                    : LucideIcons.inbox,
                size: 40,
                color: isDark ? Colors.white54 : Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              searchQuery.isNotEmpty
                  ? 'No results for "$searchQuery"'
                  : (filter == HomeStrings.categoryAll
                      ? HomeStrings.noIssuesFound
                      : 'No $filter issues'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              searchQuery.isNotEmpty
                  ? 'Try searching with different keywords.'
                  : HomeStrings.noIssuesSubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.white54 : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

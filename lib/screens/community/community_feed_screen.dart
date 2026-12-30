import 'package:flutter/material.dart';
import '../../../utils/lucide_icons.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../utils/dummy_data.dart';
import '../../theme/app_colors.dart';
import '../profile_screen/profile_screen.dart';
import '../../core/role_state.dart';
import '../officer_dashboard/officer_dashboard_screen.dart';

class CommunityFeedScreen extends StatelessWidget {
  const CommunityFeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surfaceDark : const Color(0xFFF2F4F7);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF1A1A1A) : Colors.blue[800],
        elevation: 0,
        title: const Text(
          'Community',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.search, size: 20),
            onPressed: () {},
          ),
          IconButton(
            icon: const Icon(LucideIcons.bell, size: 20),
            onPressed: () {},
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: ValueListenableBuilder<bool>(
              valueListenable: isOfficerMode,
              builder: (context, isOfficer, child) {
                if (!isOfficer) return const SizedBox.shrink();
                return Container(
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? AppColors.govBlueSecondary : Colors.blue[800],
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.dashboard),
                    label: const Text(
                      'Open Officer Dashboard',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const OfficerDashboardScreen(),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
          SliverToBoxAdapter(child: _ImpactStatsSection(isDark: isDark)),
          SliverToBoxAdapter(child: _CommunityPollCard(isDark: isDark)),
          SliverToBoxAdapter(child: TrendingSection(isDark: isDark)),

          SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final issue = DummyData
                    .trendingIssues[index % DummyData.trendingIssues.length];
                return _InstagramStyleCard(issue: issue, isDark: isDark);
              }, childCount: DummyData.trendingIssues.length),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {},
        backgroundColor: Colors.blue[800],
        child: const Icon(LucideIcons.plus, color: Colors.white),
      ),
    );
  }
}

// --- IMPACT STATS SECTION ---
class _ImpactStatsSection extends StatelessWidget {
  final bool isDark;
  const _ImpactStatsSection({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF262626) : Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statItem("24", "Resolved", Colors.green),
          _statItem("150", "Active", Colors.blue),
          _statItem("4h", "Avg. Time", Colors.orange),
        ],
      ),
    );
  }

  Widget _statItem(String val, String label, Color color) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          val,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}

// --- COMMUNITY POLL CARD ---
class _CommunityPollCard extends StatelessWidget {
  final bool isDark;
  const _CommunityPollCard({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue[800]!, Colors.blue[600]!],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "POLL OF THE WEEK",
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "Should we install more CCTV in the park?",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: const [
              Expanded(
                child: Text(
                  "Yes (82%)",
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              Expanded(
                child: Text(
                  "No (18%)",
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// --- INSTAGRAM STYLE CARD ---
class _InstagramStyleCard extends StatelessWidget {
  final dynamic issue;
  final bool isDark;
  const _InstagramStyleCard({required this.issue, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final userType = issue.reporter.type ?? 'normal people';

    return Container(
      margin: const EdgeInsets.only(bottom: 12, left: 12, right: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF262626) : Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            dense: true,
            leading: GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      ProfileScreen(user: issue.reporter, isMe: false),
                ),
              ),
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: NetworkImage(issue.reporter.avatarUrl),
                  ),
                  _buildCategoryMiniIcon(userType),
                ],
              ),
            ),
            title: GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      ProfileScreen(user: issue.reporter, isMe: false),
                ),
              ),
              child: Row(
                children: [
                  Text(
                    issue.reporter.name,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 5),
                  _buildCategoryTag(userType),
                ],
              ),
            ),
            subtitle: Text(
              issue.location,
              style: const TextStyle(fontSize: 10, color: Colors.grey),
            ),
          ),
          // Image
          ClipRRect(
            child: CachedNetworkImage(
              imageUrl: issue.imageUrls[0],
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
              errorWidget: (context, url, error) => Container(
                color: Colors.grey[300],
                child: const Icon(Icons.broken_image),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  issue.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  issue.description,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --- ALL HELPER WIDGETS ---

Widget _buildCategoryTag(String type) {
  Color color = type.contains('gov')
      ? Colors.blue
      : (type.contains('contributor') ? Colors.green : Colors.orange);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      type.split(' ')[0].toUpperCase(),
      style: TextStyle(fontSize: 8, color: color, fontWeight: FontWeight.bold),
    ),
  );
}

Widget _buildCategoryMiniIcon(String type) {
  if (type.contains('gov') || type.contains('politician')) {
    return const Icon(Icons.verified, size: 12, color: Colors.blue);
  }
  return const SizedBox.shrink();
}

class TrendingSection extends StatelessWidget {
  final bool isDark;
  const TrendingSection({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> topics = [
      {"title": "Chain Snatching", "cat": "CRIME", "tag": "red"},
      {"title": "Water Shortage", "cat": "INFRA", "tag": "yellow"},
      {"title": "Park Clean Drive", "cat": "SOCIAL", "tag": "green"},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 20, 16, 10),
          child: Text(
            "🔥 TRENDING TOPICS",
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
          ),
        ),
        SizedBox(
          height: 100,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(left: 12),
            itemCount: topics.length,
            itemBuilder: (context, index) {
              final t = topics[index];
              Color color = t['tag'] == 'red'
                  ? Colors.red
                  : (t['tag'] == 'yellow' ? Colors.orange : Colors.green);
              return Container(
                width: 150,
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF262626) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t['cat'],
                      style: TextStyle(
                        color: color,
                        fontSize: 8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      t['title'],
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

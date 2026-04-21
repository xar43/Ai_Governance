import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../utils/dummy_data.dart';

class ProfileScreen extends StatelessWidget {
  final User user;
  final bool isMe; // <--- Ye decide karega ki Edit dikhega ya Follow

  const ProfileScreen({
    super.key,
    required this.user,
    required this.isMe, // <--- Ise required kar diya hai taaki bhulo nahi
  });

  @override
  Widget build(BuildContext context) {
    final isGovt = user.type.toLowerCase().contains('gov');
    final accentColor = isGovt ? Colors.blueAccent : Colors.tealAccent.shade700;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          user.handle,
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.menu, color: Colors.black),
            onPressed: () {},
          ),
        ],
      ),
      body: DefaultTabController(
        length: 3,
        child: NestedScrollView(
          headerSliverBuilder: (context, innerBoxIsScrolled) => [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. PHOTO & STATS
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 40,
                          backgroundImage: NetworkImage(user.avatarUrl),
                          backgroundColor: Colors.grey[200],
                        ),
                        const Spacer(),
                        _buildStatColumn("${user.followers}", "Followers"),
                        const SizedBox(width: 20),
                        _buildStatColumn("${user.following}", "Following"),
                        const SizedBox(width: 20),
                        _impactBadge(accentColor),
                      ],
                    ),
                    const SizedBox(height: 15),

                    // 2. NAME & BIO
                    Row(
                      children: [
                        Text(
                          user.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified,
                          color: Colors.blue,
                          size: 18,
                        ),
                      ],
                    ),
                    const Text(
                      "Dedicated to community development. Stay connected for updates. 🇮🇳",
                      style: TextStyle(color: Colors.black87),
                    ),
                    const SizedBox(height: 20),

                    // 3. ACTION BUTTONS (LOGIC APPLIED HERE)
                    _buildDynamicButtons(accentColor),

                    const SizedBox(height: 10),
                  ],
                ),
              ),
            ),

            SliverPersistentHeader(
              pinned: true,
              delegate: _SliverAppBarDelegate(
                TabBar(
                  indicatorColor: Colors.black,
                  labelColor: Colors.black,
                  unselectedLabelColor: Colors.grey,
                  tabs: const [
                    Tab(icon: Icon(LucideIcons.grid, size: 20)),
                    Tab(icon: Icon(LucideIcons.list, size: 20)),
                    Tab(icon: Icon(LucideIcons.users, size: 20)),
                  ],
                ),
              ),
            ),
          ],
          body: TabBarView(
            children: [
              _buildGrid(accentColor),
              _buildList(),
              const Center(child: Text("Connections")),
            ],
          ),
        ),
      ),
    );
  }

  // --- BUTTON LOGIC: Edit Profile vs Follow ---
  Widget _buildDynamicButtons(Color accentColor) {
    if (isMe) {
      // AGAR MERI PROFILE HAI -> EDIT & SHARE
      return Row(
        children: [
          Expanded(child: _actionButton("Edit Profile")),
          const SizedBox(width: 8),
          Expanded(child: _actionButton("Share Profile")),
        ],
      );
    } else {
      // AGAR DUSRO KI PROFILE HAI -> FOLLOW & MESSAGE
      return Row(
        children: [
          Expanded(
            child: ElevatedButton(
              onPressed: () {},
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                "Follow",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: _actionButton("Message")),
        ],
      );
    }
  }

  Widget _actionButton(String label) {
    return OutlinedButton(
      onPressed: () {},
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    );
  }

  // --- UI HELPERS ---
  Widget _buildStatColumn(String count, String label) {
    return Column(
      children: [
        Text(
          count,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      ],
    );
  }

  Widget _impactBadge(Color color) {
    return Column(
      children: [
        Text(
          "85%",
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        Text(
          "IMPACT",
          style: TextStyle(
            color: color,
            fontSize: 9,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _buildGrid(Color color) {
    return GridView.builder(
      padding: const EdgeInsets.all(1),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 1,
        mainAxisSpacing: 1,
      ),
      itemCount: 9,
      itemBuilder: (context, index) => Container(
        color: color.withOpacity(0.05),
        child: Icon(LucideIcons.image, color: color.withOpacity(0.1)),
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      itemCount: 5,
      itemBuilder: (context, index) => ListTile(
        leading: const Icon(LucideIcons.info),
        title: Text("Issue reported at sector $index"),
        subtitle: const Text("Status: Resolved"),
      ),
    );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar);
  final TabBar _tabBar;
  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;
  @override
  Widget build(context, offset, overlaps) =>
      Container(color: Colors.white, child: _tabBar);
  @override
  bool shouldRebuild(_SliverAppBarDelegate old) => false;
}

import 'package:flutter/material.dart';
import '../../utils/lucide_icons.dart';
import '../screens/home/home_screen.dart';
import '../screens/trending/trending_screen.dart';
import '../screens/report/report_screen.dart';
import '../screens/community/community_feed_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../theme/app_colors.dart';
import '../widgets/app_drawer.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  // GlobalKey to open drawer from HomeScreen avatar button
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  void _openDrawer() => _scaffoldKey.currentState?.openDrawer();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.govBlueSecondary : AppColors.govBlue;
    final bgColor = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final borderColor = isDark ? AppColors.borderDark : AppColors.borderLight;

    final List<Widget> screens = [
      HomeScreen(onOpenDrawer: _openDrawer),
      const IssuesBrowseScreen(),
      ReportScreen(
        onSuccess: () {
          setState(() => _currentIndex = 0);
        },
      ),
      const CommunityFeedScreen(),
      const ProfileScreen(),
    ];

    if (_currentIndex >= screens.length) {
      _currentIndex = screens.length - 1;
    }

    return Scaffold(
      key: _scaffoldKey,
      drawerEdgeDragWidth: MediaQuery.of(context).size.width * 0.45,
      drawer: AppDrawer(
        currentIndex: _currentIndex,
        onNavigate: (index) => setState(() => _currentIndex = index),
      ),
      drawerScrimColor: Colors.black.withValues(alpha: 0.5),
      body: IndexedStack(index: _currentIndex, children: screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: bgColor,
          border: Border(top: BorderSide(color: borderColor, width: 1)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          backgroundColor: bgColor,
          selectedItemColor: activeColor,
          unselectedItemColor:
              isDark ? AppColors.darkModeSecondaryText : AppColors.neutralGrey,
          showSelectedLabels: true,
          showUnselectedLabels: true,
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          selectedFontSize: 11,
          unselectedFontSize: 11,
          onTap: (index) => setState(() => _currentIndex = index),
          items: [
            const BottomNavigationBarItem(
              icon: Icon(LucideIcons.home, size: 22),
              label: 'Home',
            ),
            const BottomNavigationBarItem(
              icon: Icon(LucideIcons.list, size: 22),
              label: 'Issues',
            ),
            BottomNavigationBarItem(
              icon: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: activeColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Icon(
                  LucideIcons.plus,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              label: 'Report',
            ),
            const BottomNavigationBarItem(
              icon: Icon(LucideIcons.users, size: 22),
              label: 'Community',
            ),
            const BottomNavigationBarItem(
              icon: Icon(LucideIcons.user, size: 22),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

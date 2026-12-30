import 'package:flutter/material.dart';
import '../../../utils/lucide_icons.dart';
import '../../utils/dummy_data.dart';
import '../../theme/app_colors.dart';
import '../../widgets/gov_ui/gov_button.dart';

class DepartmentDirectoryScreen extends StatefulWidget {
  const DepartmentDirectoryScreen({super.key});

  @override
  State<DepartmentDirectoryScreen> createState() =>
      _DepartmentDirectoryScreenState();
}

class _DepartmentDirectoryScreenState extends State<DepartmentDirectoryScreen> {
  final _searchController = TextEditingController();
  List<Department> _filteredDepts = DummyData.departments;

  void _onSearchChanged(String query) {
    setState(() {
      _filteredDepts = DummyData.departments
          .where(
            (d) =>
                d.name.toLowerCase().contains(query.toLowerCase()) ||
                d.description.toLowerCase().contains(query.toLowerCase()),
          )
          .toList();
    });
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
        title: const Text('Department Directory'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.govBlue,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Search Header
          Container(
            color: isDark ? AppColors.surfaceDark : AppColors.govBlue,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceDark2 : Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: TextStyle(color: text, fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'Search department or service...',
                  hintStyle: TextStyle(color: subtext, fontSize: 14),
                  prefixIcon: Icon(
                    LucideIcons.search,
                    size: 18,
                    color: subtext,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),

          Expanded(
            child: _filteredDepts.isEmpty
                ? Center(
                    child: Text(
                      'No departments found',
                      style: TextStyle(color: subtext),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredDepts.length,
                    separatorBuilder: (_,__) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final dept = _filteredDepts[index];
                      return _DeptCard(
                        dept: dept,
                        isDark: isDark,
                        primary: primary,
                        border: border,
                        text: text,
                        subtext: subtext,
                        surface: surface,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DeptCard extends StatelessWidget {
  final Department dept;
  final bool isDark;
  final Color primary, border, text, subtext, surface;

  const _DeptCard({
    required this.dept,
    required this.isDark,
    required this.primary,
    required this.border,
    required this.text,
    required this.subtext,
    required this.surface,
  });

  IconData _getIcon(String iconName) {
    switch (iconName) {
      case 'building':
        return LucideIcons.building;
      case 'droplets':
        return LucideIcons.alertCircle;
      case 'landmark':
        return LucideIcons.landmark;
      case 'shield':
        return LucideIcons.shield;
      default:
        return LucideIcons.building2;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Icon(_getIcon(dept.icon), color: primary, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dept.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Head: ${dept.head}',
                      style: TextStyle(
                        fontSize: 12,
                        color: subtext,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            dept.description,
            style: TextStyle(fontSize: 14, color: text, height: 1.4),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: GovButton(
                  label: 'Call Official',
                  style: GovButtonStyle.secondary,
                  icon: LucideIcons.phone,
                  onPressed: () {},
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GovButton(
                  label: 'Send Email',
                  style: GovButtonStyle.secondary,
                  icon: LucideIcons.mail,
                  onPressed: () {},
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

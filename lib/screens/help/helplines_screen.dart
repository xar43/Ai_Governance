import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../theme/app_colors.dart';
import '../../widgets/gov_ui/gov_button.dart';

class HelplinesScreen extends StatelessWidget {
  const HelplinesScreen({super.key});

  static const List<Map<String, String>> _emergency = [
    {'name': 'National Emergency', 'number': '112', 'icon': 'phone'},
    {'name': 'Police', 'number': '100', 'icon': 'shield'},
    {'name': 'Fire', 'number': '101', 'icon': 'flame'},
    {'name': 'Ambulance', 'number': '102', 'icon': 'plus-circle'},
    {'name': 'Women Helpline', 'number': '1091', 'icon': 'user'},
    {'name': 'Child Helpline', 'number': '1098', 'icon': 'smile'},
  ];

  static const List<Map<String, String>> _civic = [
    {
      'name': 'Centralized Public Grievance',
      'number': '181',
      'icon': 'message-square',
    },
    {'name': 'MCD Helpline', 'number': '1266', 'icon': 'building'},
    {'name': 'Electricity Grievances', 'number': '19122', 'icon': 'zap'},
    {'name': 'Water Grievances', 'number': '1916', 'icon': 'droplet'},
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext = isDark
        ? AppColors.darkModeSecondaryText
        : AppColors.secondaryText;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text('Official Helplines'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.govBlue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader('Emergency services', text),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.5,
              ),
              itemCount: _emergency.length,
              itemBuilder: (context, i) => _HelplineCard(
                data: _emergency[i],
                color: i < 4 ? AppColors.error : AppColors.govBlue,
                isDark: isDark,
                surface: surface,
                border: border,
                text: text,
              ),
            ),
            const SizedBox(height: 32),
            _sectionHeader('Civic & Service Helplines', text),
            const SizedBox(height: 12),
            ..._civic.map(
              (h) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _CivicListTile(
                  data: h,
                  isDark: isDark,
                  surface: surface,
                  border: border,
                  text: text,
                  subtext: subtext,
                ),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String t, Color textColor) {
    return Text(
      t.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        color: textColor.withOpacity(0.6),
      ),
    );
  }
}

class _HelplineCard extends StatelessWidget {
  final Map<String, String> data;
  final Color color;
  final bool isDark;
  final Color surface, border, text;
  const _HelplineCard({
    required this.data,
    required this.color,
    required this.isDark,
    required this.surface,
    required this.border,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: border),
      ),
      child: InkWell(
        onTap: () {},
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                data['number']!,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                data['name']!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CivicListTile extends StatelessWidget {
  final Map<String, String> data;
  final bool isDark;
  final Color surface, border, text, subtext;
  const _CivicListTile({
    required this.data,
    required this.isDark,
    required this.surface,
    required this.border,
    required this.text,
    required this.subtext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data['name']!,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  data['number']!,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.govBlueSecondary,
                  ),
                ),
              ],
            ),
          ),
          GovButton(
            label: 'Call',
            style: GovButtonStyle.secondary,
            icon: LucideIcons.phone,
            onPressed: () {},
          ),
        ],
      ),
    );
  }
}

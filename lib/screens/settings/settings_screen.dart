import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../utils/lucide_icons.dart';
import '../../theme/app_colors.dart';
import '../../core/role_state.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _pushNotifications = true;
  bool _municipalAlerts = true;
  bool _anonymousReporting = false;
  bool _highAccuracyGps = true;
  String _selectedLanguage = 'English';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext =
        isDark ? AppColors.darkModeSecondaryText : AppColors.secondaryText;
    final primary = isDark ? AppColors.govBlueSecondary : AppColors.govBlue;

    final user = FirebaseAuth.instance.currentUser;
    final displayName = user?.displayName ?? 'Citizen';
    final email = user?.email ?? user?.phoneNumber ?? 'citizen@aig.gov.in';

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.govBlue,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        children: [
          // Section 1: User Summary Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: primary,
                  backgroundImage: user?.photoURL != null
                      ? NetworkImage(user!.photoURL!)
                      : null,
                  child: user?.photoURL == null
                      ? Text(
                          displayName.isNotEmpty
                              ? displayName[0].toUpperCase()
                              : 'C',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        email,
                        style: TextStyle(fontSize: 13, color: subtext),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified, size: 13, color: AppColors.success),
                      SizedBox(width: 4),
                      Text(
                        'Verified',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.success,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Section 2: Notifications
          _buildSectionTitle('NOTIFICATIONS & ALERTS', subtext),
          Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  title: Text(
                    'Complaint Status Updates',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  subtitle: Text(
                    'Instant alert when officer accepts or resolves issue',
                    style: TextStyle(fontSize: 12, color: subtext),
                  ),
                  secondary: const Icon(LucideIcons.bell, size: 20),
                  activeThumbColor: primary,
                  value: _pushNotifications,
                  onChanged: (val) => setState(() => _pushNotifications = val),
                ),
                Divider(color: border, height: 1, indent: 56),
                SwitchListTile.adaptive(
                  title: Text(
                    'Municipal & Emergency Alerts',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  subtitle: Text(
                    'Water shutdown, traffic detour & civic updates',
                    style: TextStyle(fontSize: 12, color: subtext),
                  ),
                  secondary: const Icon(LucideIcons.alertCircle, size: 20),
                  activeThumbColor: primary,
                  value: _municipalAlerts,
                  onChanged: (val) => setState(() => _municipalAlerts = val),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Section 3: Privacy & Location
          _buildSectionTitle('PRIVACY & GEO-SERVICES', subtext),
          Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  title: Text(
                    'Anonymous Reporting',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  subtitle: Text(
                    'Hide your name on public community feed reports',
                    style: TextStyle(fontSize: 12, color: subtext),
                  ),
                  secondary: const Icon(LucideIcons.shield, size: 20),
                  activeThumbColor: primary,
                  value: _anonymousReporting,
                  onChanged: (val) => setState(() => _anonymousReporting = val),
                ),
                Divider(color: border, height: 1, indent: 56),
                SwitchListTile.adaptive(
                  title: Text(
                    'High Accuracy GPS',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  subtitle: Text(
                    'Auto-fetch precise street coordinates during issue filing',
                    style: TextStyle(fontSize: 12, color: subtext),
                  ),
                  secondary: const Icon(LucideIcons.mapPin, size: 20),
                  activeThumbColor: primary,
                  value: _highAccuracyGps,
                  onChanged: (val) => setState(() => _highAccuracyGps = val),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Section 4: Preferences & Language
          _buildSectionTitle('PREFERENCES', subtext),
          Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.language, size: 20),
                  title: Text(
                    'Language',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  subtitle: Text(
                    _selectedLanguage,
                    style: TextStyle(fontSize: 12, color: subtext),
                  ),
                  trailing: const Icon(LucideIcons.chevronRight, size: 18),
                  onTap: () => _showLanguageDialog(context),
                ),
                Divider(color: border, height: 1, indent: 56),
                ValueListenableBuilder<bool>(
                  valueListenable: isOfficerMode,
                  builder: (context, isOfficer, _) {
                    return SwitchListTile.adaptive(
                      title: Text(
                        'Officer Mode',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: text,
                        ),
                      ),
                      subtitle: Text(
                        isOfficer
                            ? 'Government Officer tools enabled'
                            : 'Standard citizen view',
                        style: TextStyle(fontSize: 12, color: subtext),
                      ),
                      secondary: const Icon(Icons.security, size: 20),
                      activeThumbColor: AppColors.govBlue,
                      value: isOfficer,
                      onChanged: (val) => isOfficerMode.value = val,
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Section 5: About & Legal
          _buildSectionTitle('ABOUT & SUPPORT', subtext),
          Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(LucideIcons.helpCircle, size: 20),
                  title: Text(
                    'Grievance Redressal Policy',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  trailing: const Icon(LucideIcons.chevronRight, size: 18),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Delhi Citizen Charter: Issues resolved within 48-72 hours.',
                        ),
                      ),
                    );
                  },
                ),
                Divider(color: border, height: 1, indent: 56),
                ListTile(
                  leading: const Icon(LucideIcons.fileText, size: 20),
                  title: Text(
                    'Terms & Citizen Privacy Policy',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  trailing: const Icon(LucideIcons.chevronRight, size: 18),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Under Delhi Open Governance Act 2026.'),
                      ),
                    );
                  },
                ),
                Divider(color: border, height: 1, indent: 56),
                ListTile(
                  leading: const Icon(LucideIcons.info, size: 20),
                  title: Text(
                    'App Version',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: text,
                    ),
                  ),
                  trailing: Text(
                    'v1.0.4 (Build 2026)',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: subtext,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color.withValues(alpha: 0.8),
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  void _showLanguageDialog(BuildContext context) {
    final languages = ['English', 'हिन्दी (Hindi)', 'ਪੰਜਾਬੀ (Punjabi)', 'اردو (Urdu)'];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Select Language'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: languages.map((lang) {
            final isSelected = _selectedLanguage.startsWith(lang.split(' ').first);
            return ListTile(
              title: Text(lang),
              trailing: isSelected
                  ? const Icon(Icons.check, color: AppColors.govBlue)
                  : null,
              onTap: () {
                setState(() => _selectedLanguage = lang);
                Navigator.pop(ctx);
              },
            );
          }).toList(),
        ),
      ),
    );
  }
}

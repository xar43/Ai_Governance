import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/issue_service.dart';
import '../../core/user_service.dart';
import '../../core/role_state.dart';
import '../../theme/app_colors.dart';
import '../../utils/dummy_data.dart';
import '../../utils/lucide_icons.dart';
import '../../widgets/gov_ui/gov_alert.dart';
import '../../widgets/status_badge.dart';
import '../officer_dashboard/officer_dashboard_screen.dart';
import '../issue_detail/issue_detail_screen.dart';
import '../rti/rti_submission_screen.dart';
import '../help/helplines_screen.dart';

/// Unified Citizen & User Profile Screen.
/// Seamlessly supports viewing own profile (from Bottom Nav / Drawer)
/// as well as viewing any citizen / officer profile tapped from the Issue Feed.
class ProfileScreen extends StatefulWidget {
  final String? userId;
  final String? initialName;
  final String? initialHandle;
  final String? initialAvatarUrl;
  final String? initialRole;
  final bool? isMe;
  final User? user; // For backward compatibility with legacy calls

  const ProfileScreen({
    super.key,
    this.userId,
    this.initialName,
    this.initialHandle,
    this.initialAvatarUrl,
    this.initialRole,
    this.isMe,
    this.user,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final UserService _userService = UserService();
  final IssueService _issueService = IssueService();

  bool _isFollowing = false;
  bool _isSavingProfile = false;

  String get _effectiveUserId {
    if (widget.userId != null && widget.userId!.isNotEmpty) {
      return widget.userId!;
    }
    if (widget.user != null && widget.user!.id.isNotEmpty) {
      return widget.user!.id;
    }
    return fb_auth.FirebaseAuth.instance.currentUser?.uid ?? '';
  }

  bool get _isSelf {
    if (widget.isMe != null) return widget.isMe!;
    final currentUid = fb_auth.FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null || currentUid.isEmpty) {
      return widget.userId == null && widget.user == null;
    }
    return _effectiveUserId == currentUid;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openEditProfileDialog(
      BuildContext context, AppUser user, bool isDark, Color text, Color bg) {
    final nameCtrl = TextEditingController(text: user.name);
    final bioCtrl = TextEditingController(
      text: user.bio ??
          'Active citizen committed to civic governance, public safety, and neighborhood hygiene. 🇮🇳',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              decoration: BoxDecoration(
                color: isDark ? AppColors.surfaceDark : Colors.white,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Edit Citizen Profile',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: text,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Full Name',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: text,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: nameCtrl,
                      style: TextStyle(fontSize: 14, color: text),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF161B22)
                            : const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Civic Bio',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: text,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: bioCtrl,
                      maxLines: 3,
                      maxLength: 180,
                      style: TextStyle(fontSize: 14, color: text),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: isDark
                            ? const Color(0xFF161B22)
                            : const Color(0xFFF1F5F9),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.all(14),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark
                              ? AppColors.govBlueSecondary
                              : AppColors.headerNavy,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _isSavingProfile
                            ? null
                            : () async {
                                final newName = nameCtrl.text.trim();
                                final newBio = bioCtrl.text.trim();
                                if (newName.isEmpty) return;

                                setModalState(() => _isSavingProfile = true);
                                try {
                                  final updated = AppUser(
                                    id: user.id,
                                    name: newName,
                                    handle: user.handle,
                                    avatarUrl: user.avatarUrl,
                                    role: user.role,
                                    civicScore: user.civicScore,
                                    assignedDepartment:
                                        user.assignedDepartment,
                                    bio: newBio,
                                    email: user.email,
                                    phone: user.phone,
                                  );
                                  await _userService.saveUser(updated);

                                  // Update Firebase Auth user display name if self
                                  final authUser = fb_auth
                                      .FirebaseAuth.instance.currentUser;
                                  if (authUser != null &&
                                      authUser.uid == user.id) {
                                    await authUser.updateDisplayName(newName);
                                  }

                                  if (mounted) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            'Profile updated successfully!'),
                                        backgroundColor: Color(0xFF10B981),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content:
                                            Text('Failed to save profile: $e'),
                                        backgroundColor: Colors.redAccent,
                                      ),
                                    );
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() => _isSavingProfile = false);
                                  }
                                }
                              },
                        child: _isSavingProfile
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                'Save Profile',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _shareProfile(AppUser user) {
    Share.share(
      'Check out ${user.name} (${user.handle}) on AI Govern Civic Portal! Dedicated to active civic resolutions and citizen reporting: https://ai-govern.gov.in/citizen/${user.id}',
    );
  }

  String _resolveCivicBadge(int score) {
    if (score >= 1000) return 'LEVEL 4 CIVIC CHAMPION';
    if (score >= 500) return 'LEVEL 3 GUARDIAN';
    if (score >= 200) return 'LEVEL 2 CONTRIBUTOR';
    return 'LEVEL 1 CITIZEN';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? Colors.black : AppColors.headerNavy;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final bg = isDark ? const Color(0xFF0D1117) : AppColors.bgLight;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext =
        isDark ? AppColors.darkModeSecondaryText : AppColors.secondaryText;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;

    final targetId = _effectiveUserId;
    final authUser = fb_auth.FirebaseAuth.instance.currentUser;

    return StreamBuilder<AppUser?>(
      stream: targetId.isNotEmpty
          ? _userService.getUserStream(targetId)
          : Stream.value(null),
      builder: (context, userSnap) {
        // Fallback user construction from Firebase Auth or initial props
        final dbUser = userSnap.data;
        final String displayName = dbUser?.name ??
            widget.initialName ??
            widget.user?.name ??
            authUser?.displayName ??
            'Citizen';
        final String handle = dbUser?.handle ??
            widget.initialHandle ??
            widget.user?.handle ??
            (authUser?.email != null
                ? '@${authUser!.email!.split('@').first}'
                : '@citizen_${targetId.length >= 4 ? targetId.substring(0, 4) : 'user'}');
        final String avatarUrl = dbUser?.avatarUrl ??
            widget.initialAvatarUrl ??
            widget.user?.avatarUrl ??
            authUser?.photoURL ??
            'https://i.pravatar.cc/150?u=$targetId';
        final String role =
            dbUser?.role ?? widget.initialRole ?? widget.user?.type ?? 'Citizen';
        final String bio = dbUser?.bio ??
            'Active citizen committed to civic governance, public safety, and neighborhood hygiene. 🇮🇳';

        final effectiveUser = AppUser(
          id: targetId,
          name: displayName,
          handle: handle,
          avatarUrl: avatarUrl,
          role: role,
          civicScore: dbUser?.civicScore ?? 0,
          assignedDepartment: dbUser?.assignedDepartment,
          bio: bio,
        );

        return StreamBuilder<List<Issue>>(
          stream: _issueService.getIssuesStream(),
          builder: (context, issuesSnap) {
            final allIssues = issuesSnap.data ?? [];
            final userIssues = allIssues.where((issue) {
              return issue.reporter.id == targetId ||
                  (_isSelf &&
                      authUser != null &&
                      issue.reporter.id == authUser.uid);
            }).toList();

            final totalReports = userIssues.length;
            final resolvedReports = userIssues
                .where((i) =>
                    i.status.toLowerCase() == 'resolved' ||
                    i.status.toLowerCase() == 'solved')
                .length;
            final pendingReports = userIssues
                .where((i) => i.status.toLowerCase() == 'pending')
                .length;
            final upvotesCount =
                userIssues.fold<int>(0, (sum, i) => sum + i.upvotes);
            final computedScore = effectiveUser.civicScore > 0
                ? effectiveUser.civicScore
                : (totalReports * 50) +
                    (resolvedReports * 100) +
                    (upvotesCount * 10);
            final impactRate = totalReports > 0
                ? ((resolvedReports / totalReports) * 100).toInt()
                : 94;

            return Scaffold(
              backgroundColor: bg,
              appBar: AppBar(
                backgroundColor: primary,
                elevation: 0,
                centerTitle: false,
                leading: Navigator.canPop(context)
                    ? IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new,
                            color: Colors.white, size: 20),
                        tooltip: 'Back',
                        onPressed: () => Navigator.pop(context),
                      )
                    : null,
                title: Row(
                  children: [
                    Text(
                      handle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.verified_rounded,
                      size: 16,
                      color: Color(0xFF38BDF8),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    icon: const Icon(LucideIcons.share2,
                        color: Colors.white, size: 19),
                    tooltip: 'Share Profile',
                    onPressed: () => _shareProfile(effectiveUser),
                  ),
                  if (_isSelf) ...[
                    IconButton(
                      icon: const Icon(LucideIcons.shieldCheck,
                          color: Colors.white, size: 20),
                      tooltip: 'Officer Portal',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const OfficerDashboardScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
              body: NestedScrollView(
                headerSliverBuilder: (context, innerBoxIsScrolled) {
                  return [
                    SliverToBoxAdapter(
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              primary,
                              isDark
                                  ? const Color(0xFF0D1117)
                                  : AppColors.headerNavyGradientEnd,
                            ],
                          ),
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                              child: Row(
                                children: [
                                  // Profile Avatar with dynamic ring
                                  Container(
                                    width: 76,
                                    height: 76,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.9),
                                        width: 2.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black
                                              .withValues(alpha: 0.35),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: ClipOval(
                                      child: CachedNetworkImage(
                                        imageUrl: avatarUrl,
                                        fit: BoxFit.cover,
                                        placeholder: (_, __) => Container(
                                          color: Colors.grey.shade300,
                                          alignment: Alignment.center,
                                          child: Text(
                                            displayName.isNotEmpty
                                                ? displayName[0].toUpperCase()
                                                : 'C',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 24,
                                            ),
                                          ),
                                        ),
                                        errorWidget: (_, __, ___) => Container(
                                          color: const Color(0xFF1E293B),
                                          alignment: Alignment.center,
                                          child: Text(
                                            displayName.isNotEmpty
                                                ? displayName[0].toUpperCase()
                                                : 'C',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 24,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),

                                  // Name, Handle & Official Badges
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          displayName,
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.white,
                                            letterSpacing: -0.3,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          handle,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.white
                                                .withValues(alpha: 0.78),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 9,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.white
                                                    .withValues(alpha: 0.16),
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                border: Border.all(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.3),
                                                  width: 0.8,
                                                ),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  const Icon(
                                                    LucideIcons.checkCircle,
                                                    size: 11,
                                                    color: Color(0xFF38BDF8),
                                                  ),
                                                  const SizedBox(width: 5),
                                                  Text(
                                                    role == 'Officer'
                                                        ? 'Govt Officer'
                                                        : 'Verified Citizen',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF10B981)
                                                    .withValues(alpha: 0.22),
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                                border: Border.all(
                                                  color: const Color(0xFF10B981)
                                                      .withValues(alpha: 0.5),
                                                  width: 0.8,
                                                ),
                                              ),
                                              child: const Text(
                                                '🇮🇳 Active',
                                                style: TextStyle(
                                                  color: Color(0xFF6EE7B7),
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Citizen Bio
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(18, 0, 18, 16),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  bio,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.4,
                                    color:
                                        Colors.white.withValues(alpha: 0.88),
                                  ),
                                ),
                              ),
                            ),

                            // Action buttons row (Edit Profile / Follow / Officer)
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(18, 0, 18, 20),
                              child: Row(
                                children: [
                                  if (_isSelf) ...[
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.white,
                                          foregroundColor:
                                              AppColors.headerNavy,
                                          elevation: 2,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                        icon: const Icon(LucideIcons.edit3,
                                            size: 15),
                                        label: const Text(
                                          'Edit Profile',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        onPressed: () => _openEditProfileDialog(
                                          context,
                                          effectiveUser,
                                          isDark,
                                          text,
                                          bg,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.white,
                                          side: BorderSide(
                                            color: Colors.white
                                                .withValues(alpha: 0.6),
                                            width: 1.2,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                        icon: const Icon(LucideIcons.award,
                                            size: 15),
                                        label: const Text(
                                          'Karma Rewards',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        onPressed: () {
                                          _tabController.animateTo(2);
                                        },
                                      ),
                                    ),
                                  ] else ...[
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: _isFollowing
                                              ? Colors.grey.shade700
                                              : Colors.white,
                                          foregroundColor: _isFollowing
                                              ? Colors.white
                                              : AppColors.headerNavy,
                                          elevation: 2,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                        icon: Icon(
                                          _isFollowing
                                              ? Icons.check
                                              : Icons.person_add,
                                          size: 16,
                                        ),
                                        label: Text(
                                          _isFollowing
                                              ? 'Connected'
                                              : 'Connect Citizen',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        onPressed: () {
                                          setState(() =>
                                              _isFollowing = !_isFollowing);
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(_isFollowing
                                                  ? 'Connected with ${effectiveUser.name}'
                                                  : 'Disconnected from ${effectiveUser.name}'),
                                              duration:
                                                  const Duration(seconds: 2),
                                              behavior:
                                                  SnackBarBehavior.floating,
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.white,
                                          side: BorderSide(
                                            color: Colors.white
                                                .withValues(alpha: 0.6),
                                            width: 1.2,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 12),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                        icon: const Icon(LucideIcons.share2,
                                            size: 15),
                                        label: const Text(
                                          'Share',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        onPressed: () =>
                                            _shareProfile(effectiveUser),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Official Citizen ID Card (Sleek Glassmorphic Emblem Card)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color(0xFF1E293B),
                                Color(0xFF0F172A),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFF38BDF8)
                                  .withValues(alpha: 0.4),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF0F172A)
                                    .withValues(alpha: 0.4),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'CIVIC IDENTITY CARD',
                                        style: TextStyle(
                                          color: Color(0xFF38BDF8),
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.4,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Government of India • Civic Portal',
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.85),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Icon(
                                    LucideIcons.landmark,
                                    color: Color(0xFF38BDF8),
                                    size: 26,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  Container(
                                    width: 54,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: Colors.white24,
                                        width: 1.5,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(7),
                                      child: CachedNetworkImage(
                                        imageUrl: avatarUrl,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          displayName,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'ID: AIG-${targetId.length >= 8 ? targetId.substring(0, 8).toUpperCase() : 'CITIZEN'}',
                                          style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: 0.65),
                                            fontSize: 11,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF38BDF8)
                                                .withValues(alpha: 0.18),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: const Color(0xFF38BDF8)
                                                  .withValues(alpha: 0.5),
                                              width: 0.7,
                                            ),
                                          ),
                                          child: Text(
                                            _resolveCivicBadge(computedScore),
                                            style: const TextStyle(
                                              color: Color(0xFF7DD3FC),
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    width: 44,
                                    height: 44,
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Icon(
                                      LucideIcons.qrCode,
                                      color: Colors.black,
                                      size: 36,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Live Stats Dashboard Strip
                    SliverToBoxAdapter(
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: border),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black
                                  .withValues(alpha: isDark ? 0.3 : 0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            _buildStatCell(
                              label: 'Reports',
                              value: '$totalReports',
                              color: const Color(0xFF3B82F6),
                              text: text,
                              subtext: subtext,
                            ),
                            Container(width: 1, height: 48, color: border),
                            _buildStatCell(
                              label: 'Resolved',
                              value: '$resolvedReports',
                              color: const Color(0xFF10B981),
                              text: text,
                              subtext: subtext,
                            ),
                            Container(width: 1, height: 48, color: border),
                            _buildStatCell(
                              label: 'Pending',
                              value: '$pendingReports',
                              color: const Color(0xFFF59E0B),
                              text: text,
                              subtext: subtext,
                            ),
                            Container(width: 1, height: 48, color: border),
                            _buildStatCell(
                              label: 'Score',
                              value: '$computedScore',
                              color: const Color(0xFF8B5CF6),
                              text: text,
                              subtext: subtext,
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Tab Bar
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _ProfileTabBarDelegate(
                        TabBar(
                          controller: _tabController,
                          indicatorColor: isDark
                              ? AppColors.govBlueSecondary
                              : AppColors.headerNavy,
                          indicatorWeight: 3,
                          labelColor: isDark
                              ? Colors.white
                              : AppColors.headerNavy,
                          unselectedLabelColor: subtext,
                          labelStyle: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                          tabs: const [
                            Tab(text: 'Reports'),
                            Tab(text: 'Civic Badges'),
                            Tab(text: 'Official Info'),
                          ],
                        ),
                        surface,
                        border,
                      ),
                    ),
                  ];
                },
                body: TabBarView(
                  controller: _tabController,
                  children: [
                    // Tab 1: Live User Reported Issues
                    _buildUserReportsTab(
                      issues: userIssues,
                      isDark: isDark,
                      surface: surface,
                      border: border,
                      text: text,
                      subtext: subtext,
                    ),

                    // Tab 2: Achievements & Civic Badges
                    _buildBadgesTab(
                      score: computedScore,
                      resolvedCount: resolvedReports,
                      isDark: isDark,
                      surface: surface,
                      border: border,
                      text: text,
                      subtext: subtext,
                    ),

                    // Tab 3: Official Verification & Details
                    _buildOfficialInfoTab(
                      user: effectiveUser,
                      impactRate: impactRate,
                      isDark: isDark,
                      surface: surface,
                      border: border,
                      text: text,
                      subtext: subtext,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatCell({
    required String label,
    required String value,
    required Color color,
    required Color text,
    required Color subtext,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: subtext,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserReportsTab({
    required List<Issue> issues,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color text,
    required Color subtext,
  }) {
    if (issues.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.fileText,
                size: 52,
                color: subtext.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 14),
              Text(
                'No Civic Reports Yet',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _isSelf
                    ? 'Report civic problems in your neighborhood to track resolution progress here.'
                    : 'This citizen has not published any public civic reports yet.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: subtext),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: issues.length,
      itemBuilder: (context, idx) {
        final issue = issues[idx];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => IssueDetailScreen(issue: issue),
                ),
              );
            },
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF38BDF8)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          issue.category,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0284C7),
                          ),
                        ),
                      ),
                      const Spacer(),
                      StatusBadge(status: issue.status),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    issue.title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: text,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    issue.description,
                    style: TextStyle(fontSize: 12.5, color: subtext),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(LucideIcons.mapPin, size: 13, color: subtext),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          issue.location,
                          style: TextStyle(fontSize: 11.5, color: subtext),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(LucideIcons.thumbsUp,
                          size: 13, color: const Color(0xFF3B82F6)),
                      const SizedBox(width: 4),
                      Text(
                        '${issue.upvotes}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: text,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(LucideIcons.messageSquare,
                          size: 13, color: subtext),
                      const SizedBox(width: 4),
                      Text(
                        '${issue.commentsCount}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: text,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBadgesTab({
    required int score,
    required int resolvedCount,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color text,
    required Color subtext,
  }) {
    final badges = [
      {
        'title': 'DigiLocker Verified Citizen',
        'desc': 'Digital signature identity verified on Government of India civic records.',
        'icon': LucideIcons.shieldCheck,
        'unlocked': true,
        'color': const Color(0xFF10B981),
      },
      {
        'title': 'Civic Pioneer',
        'desc': 'Reported and authenticated first neighborhood civic problem.',
        'icon': LucideIcons.flag,
        'unlocked': score >= 50,
        'color': const Color(0xFF3B82F6),
      },
      {
        'title': 'Rapid Resolver',
        'desc': 'Assisted in verification and resolution of community grievances.',
        'icon': LucideIcons.checkCircle,
        'unlocked': resolvedCount >= 1,
        'color': const Color(0xFF8B5CF6),
      },
      {
        'title': 'Community Sentinel',
        'desc': 'Achieved top 5% civic score with high community support and upvotes.',
        'icon': LucideIcons.award,
        'unlocked': score >= 500,
        'color': const Color(0xFFF59E0B),
      },
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: badges.length,
      itemBuilder: (context, idx) {
        final b = badges[idx];
        final bool unlocked = b['unlocked'] as bool;
        final Color iconColor = b['color'] as Color;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: unlocked ? border : border.withValues(alpha: 0.5),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: unlocked
                      ? iconColor.withValues(alpha: 0.15)
                      : Colors.grey.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  b['icon'] as IconData,
                  color: unlocked ? iconColor : Colors.grey,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          b['title'] as String,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: unlocked
                                ? text
                                : subtext.withValues(alpha: 0.7),
                          ),
                        ),
                        if (unlocked) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.check_circle,
                            size: 14,
                            color: Color(0xFF10B981),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      b['desc'] as String,
                      style: TextStyle(
                        fontSize: 12,
                        color: subtext,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOfficialInfoTab({
    required AppUser user,
    required int impactRate,
    required bool isDark,
    required Color surface,
    required Color border,
    required Color text,
    required Color subtext,
  }) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const GovAlert(
          title: 'Official Civic Record',
          subtitle:
              'Citizen profile is synced with municipal data registries. All actions comply with the Digital Personal Data Protection Act.',
          type: GovAlertType.info,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Column(
            children: [
              _buildInfoRow('Portal Identifier', user.id, text, subtext),
              const Divider(height: 20),
              _buildInfoRow('Account Classification', user.role, text, subtext),
              const Divider(height: 20),
              _buildInfoRow('Impact Rating', '$impactRate% Resolution Rate',
                  const Color(0xFF10B981), subtext),
              const Divider(height: 20),
              _buildInfoRow('Jurisdiction', 'Central Delhi Municipal Corp',
                  text, subtext),
              const Divider(height: 20),
              _buildInfoRow('Digital Certificate', 'Active (SHA-256 Validated)',
                  const Color(0xFF38BDF8), subtext),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: surface,
                  foregroundColor: text,
                  elevation: 0,
                  side: BorderSide(color: border),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(LucideIcons.fileQuestion, size: 16),
                label: const Text('File RTI'),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const RTISubmissionScreen(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: surface,
                  foregroundColor: text,
                  elevation: 0,
                  side: BorderSide(color: border),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(LucideIcons.phoneCall, size: 16),
                label: const Text('Helplines'),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const HelplinesScreen(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInfoRow(
      String label, String value, Color valueColor, Color subtext) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: subtext,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              color: valueColor,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _ProfileTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  final Color backgroundColor;
  final Color borderColor;

  _ProfileTabBarDelegate(this.tabBar, this.backgroundColor, this.borderColor);

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border(bottom: BorderSide(color: borderColor)),
      ),
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(_ProfileTabBarDelegate oldDelegate) {
    return false;
  }
}

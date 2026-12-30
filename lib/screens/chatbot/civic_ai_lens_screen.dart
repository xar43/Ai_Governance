import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../theme/app_colors.dart';
import '../../utils/lucide_icons.dart';

// Live Cloud Backend (Render) with local fallback support
const String kApiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'https://ai-governance-si4m.onrender.com',
);

const String kSample =
    'An uncovered manhole on a busy road poses a serious threat to public safety, '
    'especially for pedestrians, children, cyclists, and two-wheeler riders. During '
    'nighttime or heavy rainfall, the open manhole may become difficult to notice, '
    'increasing the risk of severe accidents and injuries. The surrounding area should '
    'be secured immediately with proper barricades and warning signs, followed by urgent '
    'replacement of the missing manhole cover to prevent further incidents.';

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

// ---------------------------------------------------------------------------
// MODEL + API
// ---------------------------------------------------------------------------
class IssueReport {
  final String issue, category, severity, summary;
  final String? location;
  final List<String> affectedGroups,
      riskConditions,
      consequences,
      immediate,
      permanent;
  final Map<String, dynamic> raw;

  IssueReport({
    required this.issue,
    required this.category,
    required this.severity,
    required this.summary,
    required this.location,
    required this.affectedGroups,
    required this.riskConditions,
    required this.consequences,
    required this.immediate,
    required this.permanent,
    required this.raw,
  });

  factory IssueReport.fromJson(Map<String, dynamic> j) {
    List<String> list(dynamic v) =>
        v is List ? v.map((e) => e.toString()).toList() : <String>[];
    final loc = j['location']?.toString();
    return IssueReport(
      issue: (j['issue'] ?? 'Reported Civic Grievance').toString(),
      category: (j['category'] ?? 'other').toString().toLowerCase(),
      severity: (j['severity'] ?? 'medium').toString().toLowerCase(),
      summary: (j['summary'] ?? '').toString(),
      location: (loc == null || loc.isEmpty || loc == 'null') ? null : loc,
      affectedGroups: list(j['affected_groups']),
      riskConditions: list(j['risk_conditions']),
      consequences: list(j['potential_consequences']),
      immediate: list(j['immediate_actions']),
      permanent: list(j['permanent_actions']),
      raw: j,
    );
  }
}

class Severity {
  final int level;
  final Color color;
  final String sla;
  const Severity(this.level, this.color, this.sla);

  static Severity of(String s) {
    switch (s.toLowerCase()) {
      case 'critical':
        return const Severity(4, AppColors.error, '< 12 Hours');
      case 'high':
        return const Severity(3, AppColors.warning, '< 24 Hours');
      case 'medium':
        return const Severity(2, Color(0xFFF59E0B), '< 48 Hours');
      default:
        return const Severity(1, AppColors.success, '< 5 Days');
    }
  }
}

String getDepartmentRouting(String category) {
  switch (category.toLowerCase()) {
    case 'roads':
      return 'Public Works Department (PWD)';
    case 'drainage':
    case 'water':
      return 'Water Supply & Sewerage Board (Jal Board)';
    case 'electricity':
      return 'State Electricity Distribution Corp (Discom)';
    case 'sanitation':
      return 'Municipal Solid Waste & Sanitation Dept';
    case 'safety':
      return 'Civic Police & Public Safety Directorate';
    default:
      return 'Municipal Corporation Grievance Cell';
  }
}

IconData categoryIcon(String c) {
  switch (c.toLowerCase()) {
    case 'roads':
      return LucideIcons.truck;
    case 'drainage':
      return Icons.water;
    case 'water':
      return Icons.water_drop;
    case 'electricity':
      return Icons.bolt;
    case 'sanitation':
      return Icons.cleaning_services;
    case 'safety':
      return LucideIcons.shield;
    default:
      return LucideIcons.landmark;
  }
}

class ApiService {
  Future<IssueReport> extract(String text) async {
    final res = await http
        .post(
          Uri.parse('$kApiUrl/extract'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'text': text}),
        )
        .timeout(const Duration(seconds: 90));

    if (res.statusCode != 200) {
      throw Exception('Server error ${res.statusCode}: ${res.body}');
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    return IssueReport.fromJson(Map<String, dynamic>.from(data as Map));
  }
}

// ---------------------------------------------------------------------------
// XARN INPUT SCREEN (ENHANCED)
// ---------------------------------------------------------------------------
class CivicAiLensScreen extends StatefulWidget {
  final String? initialPrompt;
  const CivicAiLensScreen({super.key, this.initialPrompt});

  @override
  State<CivicAiLensScreen> createState() => _CivicAiLensScreenState();
}

class _CivicAiLensScreenState extends State<CivicAiLensScreen> {
  late final TextEditingController _controller;
  final _api = ApiService();
  bool _loading = false;
  String? _error;
  String _loadingStage = 'Connecting to XARN Cloud...';

  final List<Map<String, String>> _templates = [
    {
      'label': '🚧 Roads & Potholes',
      'text':
          'An uncovered manhole on a busy road poses a serious hazard for pedestrians, children, and two-wheeler riders. Immediate barricades and cover replacement needed.',
    },
    {
      'label': '💧 Pipeline Burst',
      'text':
          'A high-pressure water transmission pipeline has fractured, flooding the adjacent roadway and causing severe potable water shortage for local residents.',
    },
    {
      'label': '⚡ Live Wire Hazard',
      'text':
          'Exposed overhead electrical cables are dangling into the sidewalk near a residential market, presenting an acute risk of electrocution during rains.',
    },
    {
      'label': '🗑️ Garbage Overflow',
      'text':
          'Commercial and domestic waste has been overflowing at the municipal dump site for 6 days, completely blocking pedestrian pathways and creating disease risks.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialPrompt ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _friendly(Object e) {
    final s = e.toString();
    if (s.contains('SocketException') ||
        s.contains('Failed host lookup') ||
        s.contains('Connection') ||
        s.contains('TimeoutException')) {
      return 'Cannot reach the cloud server at $kApiUrl.\n'
          'Please ensure internet connectivity is active.';
    }
    return s.replaceFirst('Exception: ', '');
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (d?.text != null) setState(() => _controller.text = d!.text!);
  }

  Future<void> _extract() async {
    final text = _controller.text.trim();
    if (text.length < 15) {
      setState(
        () => _error =
            'Please enter a detailed description (at least 15 characters).',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    HapticFeedback.lightImpact();
    setState(() {
      _loading = true;
      _error = null;
      _loadingStage = 'Connecting to XARN Cloud...';
    });

    // Animate stage messages
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted && _loading) {
        setState(() => _loadingStage = 'Evaluating risks & citizen impact...');
      }
    });
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted && _loading) {
        setState(() => _loadingStage = 'Synthesizing official action plan...');
      }
    });

    try {
      final rep = await _api.extract(text);
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ResultScreen(report: rep)),
      );
    } catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext =
        isDark ? AppColors.darkModeSecondaryText : AppColors.secondaryText;
    final primary = isDark ? Colors.indigoAccent : AppColors.headerNavy;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.headerNavy,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(LucideIcons.arrowLeft, size: 20, color: Colors.white),
          tooltip: 'Back',
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.18),
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.bot, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'XARN',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                Text(
                  'eXplainable AI for Resolution & Navigation',
                  style: TextStyle(fontSize: 10.5, color: Colors.white70),
                ),
              ],
            ),
          ],
        ),
        actions: [
          Center(
            child: Container(
              margin: const EdgeInsets.only(right: 14),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.success.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.success.withOpacity(0.5)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.circle, size: 7, color: AppColors.success),
                  SizedBox(width: 5),
                  Text(
                    'Online',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero Banner Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [AppColors.surfaceDark, const Color(0xFF1E293B)]
                        : [AppColors.headerNavy, AppColors.headerNavyGradientEnd],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: (isDark ? Colors.black : AppColors.headerNavy)
                          .withOpacity(0.28),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.auto_awesome,
                                  size: 13, color: Colors.amberAccent),
                              SizedBox(width: 6),
                              Text(
                                'CIVIC RISK EVALUATOR',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  letterSpacing: 0.9,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'XARN',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Describe any community problem or incident. XARN evaluates risk severity, identifies affected demographics, and formulates official remediation work orders.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Colors.white.withOpacity(0.88),
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              // Quick Templates Selector
              Text(
                'QUICK INCIDENT TEMPLATES',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.9,
                  fontWeight: FontWeight.bold,
                  color: subtext,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: _templates.map((tpl) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        backgroundColor: surface,
                        side: BorderSide(color: border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        label: Text(
                          tpl['label']!,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: text,
                          ),
                        ),
                        onPressed: () {
                          setState(() {
                            _controller.text = tpl['text']!;
                            _error = null;
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 18),

              // Text Input Card
              Container(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: TextField(
                        controller: _controller,
                        minLines: 5,
                        maxLines: 10,
                        maxLength: 3000,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.45,
                          color: text,
                        ),
                        decoration: InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          disabledBorder: InputBorder.none,
                          hintText:
                              'Describe the civic grievance here (location, hazard, street details)...',
                          hintStyle: TextStyle(
                            color: subtext.withOpacity(0.7),
                            fontSize: 13.5,
                          ),
                          counterStyle: TextStyle(
                            color: subtext,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                    Divider(height: 1, color: border),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      child: Row(
                        children: [
                          TextButton.icon(
                            onPressed: _paste,
                            icon: Icon(LucideIcons.clipboard,
                                size: 16, color: primary),
                            label: Text(
                              'Paste',
                              style: TextStyle(
                                  color: primary, fontWeight: FontWeight.w600),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                setState(() => _controller.text = kSample),
                            icon: Icon(Icons.auto_awesome,
                                size: 16, color: primary),
                            label: Text(
                              'Sample',
                              style: TextStyle(
                                  color: primary, fontWeight: FontWeight.w600),
                            ),
                          ),
                          const Spacer(),
                          if (_controller.text.isNotEmpty)
                            IconButton(
                              tooltip: 'Clear input',
                              onPressed: () => setState(() {
                                _controller.clear();
                                _error = null;
                              }),
                              icon: Icon(LucideIcons.x, size: 16, color: subtext),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Error banner
              if (_error != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(isDark ? 0.2 : 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.error.withOpacity(0.4),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        LucideIcons.alertCircle,
                        color: AppColors.error,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _error!,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: isDark ? Colors.red.shade200 : AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),

              // Primary Action Button
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _loading ? null : _extract,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: primary.withOpacity(0.7),
                    elevation: 3,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_loading) ...[
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          _loadingStage,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ] else ...[
                        const Icon(LucideIcons.sparkles,
                            size: 18, color: Colors.white),
                        const SizedBox(width: 10),
                        const Text(
                          'Analyze with XARN',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 28),

              // Workflow Steps (Gov Portal Style)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _StepItem(
                      icon: LucideIcons.fileText,
                      label: 'Describe',
                      sublabel: 'Input Incident',
                      isDark: isDark,
                      primary: primary,
                    ),
                    Icon(LucideIcons.chevronRight,
                        size: 18, color: subtext.withOpacity(0.4)),
                    _StepItem(
                      icon: LucideIcons.cpu,
                      label: 'XARN AI',
                      sublabel: 'Risk Scored',
                      isDark: isDark,
                      primary: primary,
                    ),
                    Icon(LucideIcons.chevronRight,
                        size: 18, color: subtext.withOpacity(0.4)),
                    _StepItem(
                      icon: LucideIcons.shieldCheck,
                      label: 'Action Plan',
                      sublabel: 'Work Order',
                      isDark: isDark,
                      primary: primary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepItem extends StatelessWidget {
  final IconData icon;
  final String label, sublabel;
  final bool isDark;
  final Color primary;

  const _StepItem({
    required this.icon,
    required this.label,
    required this.sublabel,
    required this.isDark,
    required this.primary,
  });

  @override
  Widget build(BuildContext context) {
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext =
        isDark ? AppColors.darkModeSecondaryText : AppColors.secondaryText;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: primary),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.bold,
            color: text,
          ),
        ),
        Text(
          sublabel,
          style: TextStyle(
            fontSize: 10.5,
            color: subtext,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// RESULT SCREEN (ENHANCED XARN SCORECARD)
// ---------------------------------------------------------------------------
class ResultScreen extends StatelessWidget {
  final IssueReport report;
  const ResultScreen({super.key, required this.report});

  String get _pretty => const JsonEncoder.withIndent('  ').convert(report.raw);

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: _pretty));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('XARN Incident Report copied to clipboard'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showRaw(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;

    showModalBottomSheet(
      context: context,
      backgroundColor: surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        builder: (_, sc) => ListView(
          controller: sc,
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Raw Incident JSON',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: text,
                  ),
                ),
                IconButton(
                  icon: const Icon(LucideIcons.x, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(),
            SelectableText(
              _pretty,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 12.5,
                height: 1.5,
                color: isDark ? Colors.indigoAccent : AppColors.govBlueSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final surface = isDark ? AppColors.surfaceDark : Colors.white;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext =
        isDark ? AppColors.darkModeSecondaryText : AppColors.secondaryText;
    final primary = isDark ? Colors.indigoAccent : AppColors.headerNavy;

    final sev = Severity.of(report.severity);
    final assignedDept = getDepartmentRouting(report.category);

    final cards = <Widget>[
      // Executive Scorecard Hero Card
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.35 : 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Pill(
                  icon: categoryIcon(report.category),
                  text: _cap(report.category),
                  color: isDark ? Colors.indigoAccent : AppColors.govBlueSecondary,
                  isDark: isDark,
                ),
                const Spacer(),
                _Pill(
                  icon: LucideIcons.alertTriangle,
                  text: '${_cap(report.severity)} Severity',
                  color: sev.color,
                  isDark: isDark,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              _cap(report.issue),
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w900,
                height: 1.25,
                color: text,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(LucideIcons.mapPin, size: 16, color: subtext),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    report.location ?? 'Location not specified in incident report',
                    style: TextStyle(color: subtext, fontSize: 13.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Divider(color: border, height: 1),
            const SizedBox(height: 14),

            // Official Department Routing & SLA Row
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.building2, size: 18, color: primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ASSIGNED DEPARTMENT',
                          style: TextStyle(
                            fontSize: 10,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.bold,
                            color: subtext,
                          ),
                        ),
                        Text(
                          assignedDept,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: text,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: sev.color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'SLA: ${sev.sla}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: sev.color,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),
            _SeverityMeter(sev: sev, label: _cap(report.severity), isDark: isDark),
          ],
        ),
      ),

      // Summary Card
      if (report.summary.isNotEmpty)
        _ThemedSection(
          title: 'Executive Summary',
          icon: LucideIcons.fileText,
          color: isDark ? Colors.indigoAccent : AppColors.govBlueSecondary,
          surface: surface,
          border: border,
          text: text,
          child: Text(
            report.summary,
            style: TextStyle(fontSize: 14.5, height: 1.5, color: text),
          ),
        ),

      // Who is at Risk Card
      _ThemedSection(
        title: 'Affected Demographics',
        icon: LucideIcons.users,
        color: const Color(0xFFE11D48),
        surface: surface,
        border: border,
        text: text,
        child: _ThemedChips(
          items: report.affectedGroups,
          color: const Color(0xFFE11D48),
          isDark: isDark,
        ),
      ),

      // Risk Factors & Consequences
      _ThemedSection(
        title: 'Hazard Conditions & Consequences',
        icon: LucideIcons.alertOctagon,
        color: AppColors.warning,
        surface: surface,
        border: border,
        text: text,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SubLabel('Aggravating Environmental Factors', subtext),
            _ThemedChips(
              items: report.riskConditions,
              color: AppColors.warning,
              isDark: isDark,
            ),
            const SizedBox(height: 16),
            _SubLabel('Projected Damage if Unaddressed', subtext),
            _ThemedChips(
              items: report.consequences,
              color: AppColors.error,
              isDark: isDark,
            ),
          ],
        ),
      ),

      // Action Plan Card
      _ThemedSection(
        title: 'Official Resolution Plan',
        icon: LucideIcons.checkSquare,
        color: AppColors.success,
        surface: surface,
        border: border,
        text: text,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ThemedActionList(
              label: 'IMMEDIATE CONTAINMENT (WITHIN 24 HOURS)',
              items: report.immediate,
              color: AppColors.warning,
              icon: LucideIcons.zap,
              text: text,
              subtext: subtext,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Divider(color: border, height: 1),
            ),
            _ThemedActionList(
              label: 'PERMANENT STRUCTURAL RESOLUTION',
              items: report.permanent,
              color: AppColors.success,
              icon: LucideIcons.checkCircle,
              text: text,
              subtext: subtext,
            ),
          ],
        ),
      ),

      // Bottom Action Buttons
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _copy(context),
              icon: const Icon(LucideIcons.copy, size: 16),
              label: const Text('Copy JSON'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                foregroundColor: text,
                side: BorderSide(color: border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(LucideIcons.refreshCw, size: 16, color: Colors.white),
              label: const Text('New Analysis', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    ];

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.headerNavy,
        foregroundColor: Colors.white,
        title: const Text(
          'XARN',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Colors.white),
        ),
        actions: [
          IconButton(
            tooltip: 'View Raw JSON',
            icon: const Icon(LucideIcons.code, color: Colors.white),
            onPressed: () => _showRaw(context),
          ),
          IconButton(
            tooltip: 'Copy JSON',
            icon: const Icon(LucideIcons.copy, color: Colors.white),
            onPressed: () => _copy(context),
          ),
        ],
      ),
      body: ListView.separated(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        itemCount: cards.length,
        separatorBuilder: (context, index) => const SizedBox(height: 14),
        itemBuilder: (context, i) => _FadeSlide(index: i, child: cards[i]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// REUSABLE UI COMPONENTS (THEMED)
// ---------------------------------------------------------------------------
class _FadeSlide extends StatelessWidget {
  final int index;
  final Widget child;
  const _FadeSlide({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 350 + index * 90),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: c),
      ),
      child: child,
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final bool isDark;

  const _Pill({
    required this.icon,
    required this.text,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(isDark ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _SeverityMeter extends StatelessWidget {
  final Severity sev;
  final String label;
  final bool isDark;

  const _SeverityMeter({
    required this.sev,
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final subtext =
        isDark ? AppColors.darkModeSecondaryText : AppColors.secondaryText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(4, (i) {
            final filled = i < sev.level;
            return Expanded(
              child: Container(
                height: 6,
                margin: EdgeInsets.only(right: i == 3 ? 0 : 5),
                decoration: BoxDecoration(
                  color: filled
                      ? sev.color
                      : (isDark ? Colors.white12 : Colors.grey.shade200),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 6),
        Text(
          'Severity Index: ${sev.level}/4  •  $label Priority',
          style: TextStyle(
            color: subtext,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ThemedSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Color surface, border, text;
  final Widget child;

  const _ThemedSection({
    required this.title,
    required this.icon,
    required this.color,
    required this.surface,
    required this.border,
    required this.text,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                  color: text,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _SubLabel extends StatelessWidget {
  final String text;
  final Color color;
  const _SubLabel(this.text, this.color);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 0.8,
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}

class _ThemedChips extends StatelessWidget {
  final List<String> items;
  final Color color;
  final bool isDark;

  const _ThemedChips({
    required this.items,
    required this.color,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Text(
        'None identified',
        style: TextStyle(
          color: isDark
              ? AppColors.darkModeSecondaryText
              : AppColors.secondaryText,
          fontSize: 13,
        ),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final s in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: color.withOpacity(isDark ? 0.2 : 0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: Text(
              _cap(s),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isDark ? color : color.withOpacity(0.95),
              ),
            ),
          ),
      ],
    );
  }
}

class _ThemedActionList extends StatelessWidget {
  final String label;
  final List<String> items;
  final Color color;
  final IconData icon;
  final Color text, subtext;

  const _ThemedActionList({
    required this.label,
    required this.items,
    required this.color,
    required this.icon,
    required this.text,
    required this.subtext,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 0.9,
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          Text(
            'No actions registered',
            style: TextStyle(color: subtext, fontSize: 13),
          )
        else
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(icon, size: 16, color: color),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _cap(s),
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.4,
                        color: text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

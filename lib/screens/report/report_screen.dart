import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../theme/app_colors.dart';
import '../../widgets/gov_ui/gov_button.dart';
import '../../widgets/gov_ui/gov_alert.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  int _currentStep = 0;
  String? _selectedCategory;
  String? _selectedPriority;
  bool _agreed = false;
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _wardCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();

  static const _categories = [
    'Roads & Infrastructure',
    'Water Supply',
    'Sanitation',
    'Parks & Recreation',
    'Street Lighting',
    'Other',
  ];
  static const _priorities = ['Low', 'Medium', 'High', 'Critical'];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    _wardCtrl.dispose();
    _pincodeCtrl.dispose();
    super.dispose();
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
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.govBlue,
        title: const Text('Report a Civic Issue'),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Step indicator
          Container(
            color: surface,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Row(
              children: List.generate(3, (i) {
                final done = i < _currentStep;
                final active = i == _currentStep;
                return Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: done
                              ? AppColors.success
                              : active
                              ? primary
                              : (isDark
                                    ? AppColors.surfaceDark2
                                    : AppColors.lightGrey),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: done
                                ? AppColors.success
                                : active
                                ? primary
                                : border,
                          ),
                        ),
                        child: Center(
                          child: done
                              ? const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                )
                              : Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: active ? Colors.white : subtext,
                                  ),
                                ),
                        ),
                      ),
                      if (i < 2)
                        Expanded(
                          child: Container(
                            height: 2,
                            color: done ? AppColors.success : border,
                          ),
                        ),
                    ],
                  ),
                );
              }),
            ),
          ),
          Container(
            color: surface,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _stepLabel('Issue Details', 0, _currentStep, primary, subtext),
                _stepLabel('Location', 1, _currentStep, primary, subtext),
                _stepLabel('Evidence', 2, _currentStep, primary, subtext),
              ],
            ),
          ),
          Container(height: 1, color: border),

          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _buildCurrentStep(
                isDark,
                primary,
                border,
                text,
                subtext,
                surface,
              ),
            ),
          ),

          // Action buttons
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              border: Border(top: BorderSide(color: border)),
            ),
            child: Row(
              children: [
                if (_currentStep > 0)
                  Expanded(
                    child: GovButton(
                      label: 'Previous',
                      style: GovButtonStyle.outline,
                      onPressed: () => setState(() => _currentStep--),
                    ),
                  ),
                if (_currentStep > 0) const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: GovButton(
                    label: _currentStep < 2 ? 'Next Step' : 'Submit Report',
                    style: GovButtonStyle.primary,
                    onPressed: () {
                      if (_currentStep < 2) {
                        setState(() => _currentStep++);
                      } else {
                        _submit(context);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepLabel(
    String label,
    int step,
    int current,
    Color active,
    Color idle,
  ) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: current == step ? FontWeight.w600 : FontWeight.normal,
        color: current == step ? active : idle,
      ),
    );
  }

  Widget _buildCurrentStep(
    bool isDark,
    Color primary,
    Color border,
    Color text,
    Color subtext,
    Color surface,
  ) {
    switch (_currentStep) {
      case 0:
        return _step1(isDark, primary, border, text, subtext, surface);
      case 1:
        return _step2(isDark, primary, border, text, subtext);
      case 2:
        return _step3(isDark, primary, border, text, subtext);
      default:
        return const SizedBox();
    }
  }

  Widget _step1(
    bool isDark,
    Color primary,
    Color border,
    Color text,
    Color subtext,
    Color surface,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Issue Details',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: text,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Provide a clear description of the civic issue.',
          style: TextStyle(fontSize: 14, color: subtext),
        ),
        const SizedBox(height: 24),

        _label('Issue Title *', text),
        const SizedBox(height: 6),
        TextField(
          controller: _titleCtrl,
          style: TextStyle(fontSize: 15, color: text),
          decoration: const InputDecoration(
            hintText: 'e.g. Large pothole blocking main road',
          ),
        ),
        const SizedBox(height: 16),

        _label('Category *', text),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _categories.map((cat) {
            final sel = _selectedCategory == cat;
            return GestureDetector(
              onTap: () => setState(() => _selectedCategory = cat),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: sel
                      ? primary
                      : (isDark
                            ? AppColors.surfaceDark2
                            : AppColors.surfaceLight),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: sel ? primary : border),
                ),
                child: Text(
                  cat,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: sel ? Colors.white : subtext,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        _label('Priority Level *', text),
        const SizedBox(height: 8),
        Row(
          children: _priorities.map((p) {
            final sel = _selectedPriority == p;
            final c = p == 'Critical'
                ? AppColors.error
                : p == 'High'
                ? AppColors.warning
                : p == 'Medium'
                ? AppColors.govBlueSecondary
                : AppColors.success;
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: p != 'Critical' ? 6 : 0),
                child: GestureDetector(
                  onTap: () => setState(() => _selectedPriority = p),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: sel
                          ? c.withOpacity(0.1)
                          : (isDark
                                ? AppColors.surfaceDark2
                                : AppColors.surfaceLight),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: sel ? c : border),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          p,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: sel ? c : subtext,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        _label('Description *', text),
        const SizedBox(height: 6),
        TextField(
          controller: _descCtrl,
          maxLines: 5,
          style: TextStyle(fontSize: 15, color: text),
          decoration: const InputDecoration(
            hintText:
                'Describe the issue in detail. Include extent of damage and impact on citizens...',
          ),
        ),
      ],
    );
  }

  Widget _step2(
    bool isDark,
    Color primary,
    Color border,
    Color text,
    Color subtext,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Location Details',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: text,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Help department officials locate the issue precisely.',
          style: TextStyle(fontSize: 14, color: subtext),
        ),
        const SizedBox(height: 24),

        _label('Address / Landmark *', text),
        const SizedBox(height: 6),
        TextField(
          controller: _locationCtrl,
          style: TextStyle(fontSize: 15, color: text),
          decoration: const InputDecoration(
            hintText: 'e.g. Near Sector 12 Market, Anna Salai',
          ),
        ),
        const SizedBox(height: 16),

        _label('Ward / Colony', text),
        const SizedBox(height: 6),
        TextField(
          controller: _wardCtrl,
          style: TextStyle(fontSize: 15, color: text),
          decoration: const InputDecoration(
            hintText: 'e.g. Ward 42, Lajpat Nagar',
          ),
        ),
        const SizedBox(height: 16),

        _label('PIN Code', text),
        const SizedBox(height: 6),
        TextField(
          controller: _pincodeCtrl,
          keyboardType: TextInputType.number,
          style: TextStyle(fontSize: 15, color: text),
          decoration: const InputDecoration(hintText: 'e.g. 110001'),
        ),
        const SizedBox(height: 24),

        // Map placeholder
        Container(
          width: double.infinity,
          height: 160,
          decoration: BoxDecoration(
            color: isDark ? AppColors.surfaceDark2 : AppColors.lightGrey,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                LucideIcons.map,
                size: 32,
                color: isDark
                    ? AppColors.darkModeSecondaryText
                    : AppColors.neutralGrey,
              ),
              const SizedBox(height: 8),
              Text(
                'Map view',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark
                      ? AppColors.darkModeSecondaryText
                      : AppColors.neutralGrey,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(LucideIcons.locate, size: 16),
                label: const Text(
                  'Use Current Location',
                  style: TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _step3(
    bool isDark,
    Color primary,
    Color border,
    Color text,
    Color subtext,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Evidence & Declaration',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: text,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Attach photos or documents to strengthen your report.',
          style: TextStyle(fontSize: 14, color: subtext),
        ),
        const SizedBox(height: 24),

        GestureDetector(
          onTap: () {},
          child: Container(
            width: double.infinity,
            height: 160,
            decoration: BoxDecoration(
              color: isDark ? AppColors.surfaceDark2 : AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: primary, width: 1.5),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.upload, size: 32, color: primary),
                const SizedBox(height: 10),
                Text(
                  'Tap to upload photos',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'JPEG or PNG · Max 10 MB each · Up to 5 photos',
                  style: TextStyle(fontSize: 12, color: subtext),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),

        // Declaration box
        GovAlert(
          title: 'Declaration',
          subtitle:
              'I hereby confirm that the information provided is accurate to the best of my knowledge. False reporting is an offence under Section 182 of the Indian Penal Code.',
          type: GovAlertType.warning,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: Checkbox(
                value: _agreed,
                onChanged: (v) => setState(() => _agreed = v ?? false),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'I agree to the above declaration',
                style: TextStyle(fontSize: 13, color: text),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _label(String t, Color textColor) => Text(
    t,
    style: TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: textColor,
    ),
  );

  void _submit(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Report #2451 submitted. You will receive updates via SMS & app.',
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.success,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
    );
    setState(() {
      _currentStep = 0;
      _agreed = false;
      _selectedCategory = null;
      _selectedPriority = null;
    });
  }
}

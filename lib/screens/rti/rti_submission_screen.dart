import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../widgets/gov_ui/gov_button.dart';
import '../../widgets/gov_ui/gov_alert.dart';

class RTISubmissionScreen extends StatefulWidget {
  const RTISubmissionScreen({super.key});

  @override
  State<RTISubmissionScreen> createState() => _RTISubmissionScreenState();
}

class _RTISubmissionScreenState extends State<RTISubmissionScreen> {
  int _currentStep = 0;
  final _nameCtrl = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  String? _selectedDept;
  bool _underBPL = false;
  bool _agreed = false;

  final List<String> _depts = ['PWD', 'DJB', 'MCD', 'Traffic Police', 'Other'];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _subjectCtrl.dispose();
    _descriptionCtrl.dispose();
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
        title: const Text('File an RTI Request'),
        backgroundColor: isDark ? AppColors.surfaceDark : AppColors.govBlue,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _buildStepper(isDark, primary, border, subtext),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: _buildStepContent(
                isDark,
                primary,
                border,
                text,
                subtext,
                surface,
              ),
            ),
          ),
          _buildBottomBar(surface, border, primary),
        ],
      ),
    );
  }

  Widget _buildStepper(
    bool isDark,
    Color primary,
    Color border,
    Color subtext,
  ) {
    return Container(
      color: isDark ? AppColors.surfaceDark : AppColors.surfaceLight,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      child: Row(
        children: List.generate(3, (i) {
          final active = _currentStep == i;
          final done = _currentStep > i;
          return Expanded(
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: done
                        ? AppColors.success
                        : (active ? primary : Colors.transparent),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: done
                          ? AppColors.success
                          : (active ? primary : border),
                    ),
                  ),
                  child: Center(
                    child: done
                        ? const Icon(Icons.check, color: Colors.white, size: 16)
                        : Text(
                            '${i + 1}',
                            style: TextStyle(
                              color: active ? Colors.white : subtext,
                              fontWeight: FontWeight.bold,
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
    );
  }

  Widget _buildStepContent(
    bool isDark,
    Color primary,
    Color border,
    Color text,
    Color subtext,
    Color surface,
  ) {
    switch (_currentStep) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GovAlert(
              title: 'RTI Act 2005',
              subtitle:
                  'Ensure your request is specific and directed to the correct Public Information Officer (PIO).',
            ),
            const SizedBox(height: 24),
            _label('Applicant Name', text),
            const SizedBox(height: 8),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(hintText: 'Enter full name'),
            ),
            const SizedBox(height: 20),
            _label('Target Department', text),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _selectedDept,
              items: _depts
                  .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedDept = v),
              decoration: const InputDecoration(
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label('Subject line', text),
            const SizedBox(height: 8),
            TextField(
              controller: _subjectCtrl,
              decoration: const InputDecoration(
                hintText: 'e.g. Information regarding road budget 2024',
              ),
            ),
            const SizedBox(height: 20),
            _label('Description of Information Required', text),
            const SizedBox(height: 8),
            TextField(
              controller: _descriptionCtrl,
              maxLines: 8,
              decoration: const InputDecoration(
                hintText: 'Enter specific details of the info you need...',
              ),
            ),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const GovAlert(
              title: 'Processing Fee',
              subtitle:
                  'A standard fee of ₹10 applies. Citizens below Poverty Line (BPL) are exempt.',
              type: GovAlertType.info,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Checkbox(
                  value: _underBPL,
                  onChanged: (v) => setState(() => _underBPL = v ?? false),
                ),
                Text(
                  'I belong to the BPL category',
                  style: TextStyle(color: text),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const GovAlert(
              title: 'Declaration',
              subtitle:
                  'I declare that I am a citizen of India and the information provided is true.',
              type: GovAlertType.warning,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Checkbox(
                  value: _agreed,
                  onChanged: (v) => setState(() => _agreed = v ?? false),
                ),
                const Expanded(
                  child: Text('I agree to the RTI terms and conditions'),
                ),
              ],
            ),
          ],
        );
      default:
        return const SizedBox();
    }
  }

  Widget _buildBottomBar(Color surface, Color border, Color primary) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: border)),
      ),
      child: Row(
        children: [
          if (_currentStep > 0) ...[
            Expanded(
              child: GovButton(
                label: 'Back',
                style: GovButtonStyle.outline,
                onPressed: () => setState(() => _currentStep--),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            flex: 2,
            child: GovButton(
              label: _currentStep == 2 ? 'Submit Application' : 'Next Step',
              onPressed: () {
                if (_currentStep < 2) {
                  setState(() => _currentStep++);
                } else {
                  _submit();
                }
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(String t, Color textColor) => Text(
    t,
    style: TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.bold,
      color: textColor,
    ),
  );

  void _submit() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'RTI Application submitted successfully! Application ID: RTI-2026-X92',
        ),
        backgroundColor: AppColors.success,
      ),
    );
    Navigator.pop(context);
  }
}

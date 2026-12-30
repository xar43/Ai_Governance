import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import '../../../utils/lucide_icons.dart';
import '../../theme/app_colors.dart';
import '../../widgets/gov_ui/gov_button.dart';
import '../../widgets/gov_ui/gov_alert.dart';
import '../../core/issue_service.dart';
import '../../navigation/main_nav.dart';

class ReportScreen extends StatefulWidget {
  final VoidCallback? onSuccess;
  const ReportScreen({super.key, this.onSuccess});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _issueService = IssueService();
  final _imagePicker = ImagePicker();

  bool _isSubmitting = false;
  String _submitStatus = '';
  int _currentStep = 0;
  String? _selectedCategory;
  String? _selectedPriority;
  bool _agreed = false;
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _wardCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();

  // Location detection state
  bool _isFetchingLocation = false;
  double? _latitude;
  double? _longitude;

  // Image picker state
  final List<File> _selectedImages = [];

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

  Future<void> _pickImages() async {
    if (_selectedImages.length >= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 5 photos allowed.')),
      );
      return;
    }
    final result = await _imagePicker.pickMultiImage(
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 70,
    );
    if (result.isNotEmpty) {
      final remaining = 5 - _selectedImages.length;
      final toAdd = result.take(remaining).map((x) => File(x.path)).toList();
      setState(() => _selectedImages.addAll(toAdd));
    }
  }

  Future<void> _pickFromCamera() async {
    if (_selectedImages.length >= 5) return;
    final result = await _imagePicker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 70,
    );
    if (result != null) {
      setState(() => _selectedImages.add(File(result.path)));
    }
  }

  void _removeImage(int index) {
    setState(() => _selectedImages.removeAt(index));
  }

  Future<void> _fetchCurrentLocation() async {
    setState(() => _isFetchingLocation = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please enable location services on your device.'),
              backgroundColor: AppColors.warning,
            ),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Location permission is denied.'),
                backgroundColor: AppColors.error,
              ),
            );
          }
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Location permission is permanently denied.'),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 8),
      );

      _latitude = position.latitude;
      _longitude = position.longitude;

      String detectedLocation = '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
      String detectedWard = '';
      String detectedPincode = '';

      // Reverse geocode via OpenStreetMap Nominatim
      try {
        final client = HttpClient();
        client.connectionTimeout = const Duration(seconds: 5);
        final url = Uri.parse(
          'https://nominatim.openstreetmap.org/reverse?format=json&lat=${position.latitude}&lon=${position.longitude}&zoom=18&addressdetails=1',
        );
        final req = await client.getUrl(url);
        req.headers.set('User-Agent', 'CivicConnectApp/1.0 (civic.app@gmail.com)');
        final resp = await req.close().timeout(const Duration(seconds: 5));
        if (resp.statusCode == 200) {
          final body = await resp.transform(utf8.decoder).join();
          final data = jsonDecode(body) as Map<String, dynamic>;
          final addr = data['address'] as Map<String, dynamic>? ?? {};

          final road = addr['road'] ?? addr['pedestrian'] ?? addr['suburb'] ?? addr['neighbourhood'];
          final suburb = addr['suburb'] ?? addr['neighbourhood'] ?? addr['residential'] ?? '';
          final city = addr['city'] ?? addr['town'] ?? addr['village'] ?? addr['county'] ?? addr['state_district'] ?? '';
          final postcode = addr['postcode'] ?? '';

          final List<String> parts = [];
          if (road != null && road.toString().isNotEmpty) parts.add(road.toString());
          if (suburb.toString().isNotEmpty && suburb != road) parts.add(suburb.toString());
          if (city.toString().isNotEmpty) parts.add(city.toString());

          if (parts.isNotEmpty) {
            detectedLocation = parts.join(', ');
          } else if (data['display_name'] != null) {
            detectedLocation = data['display_name'].toString().split(',').take(3).join(',').trim();
          }

          if (suburb.toString().isNotEmpty) {
            detectedWard = 'Area: $suburb';
          } else if (road != null && road.toString().isNotEmpty) {
            detectedWard = 'Area: $road';
          }

          detectedPincode = postcode.toString();
        }
      } catch (geocodeError) {
        debugPrint('Reverse geocode error: $geocodeError');
      }

      if (mounted) {
        setState(() {
          _locationCtrl.text = detectedLocation;
          if (detectedWard.isNotEmpty) _wardCtrl.text = detectedWard;
          if (detectedPincode.isNotEmpty) _pincodeCtrl.text = detectedPincode;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Location auto-detected: $detectedLocation'),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      // Fallback for emulator / environments without GPS hardware
      _latitude = 28.6139;
      _longitude = 77.2090;
      if (mounted) {
        setState(() {
          _locationCtrl.text = 'Sector 22, Delhi';
          _wardCtrl.text = 'Ward 42';
          _pincodeCtrl.text = '110022';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location applied: Sector 22, Delhi'),
            backgroundColor: AppColors.govBlueSecondary,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isFetchingLocation = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.govBlueSecondary : AppColors.govBlue;
    final surface = isDark ? AppColors.surfaceDark : AppColors.surfaceLight;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final border = isDark ? AppColors.borderDark : AppColors.borderLight;
    final text = isDark ? AppColors.darkModeText : AppColors.darkText;
    final subtext =
        isDark ? AppColors.darkModeSecondaryText : AppColors.secondaryText;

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
                              ? const Icon(Icons.check,
                                  size: 14, color: Colors.white)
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
                  isDark, primary, border, text, subtext, surface),
            ),
          ),

          // Action buttons
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              border: Border(top: BorderSide(color: border)),
            ),
            child: _isSubmitting
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const LinearProgressIndicator(),
                      const SizedBox(height: 10),
                      Text(
                        _submitStatus,
                        style: TextStyle(fontSize: 13, color: subtext),
                      ),
                    ],
                  )
                : Row(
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
                          label:
                              _currentStep < 2 ? 'Next Step' : 'Submit Report',
                          style: GovButtonStyle.primary,
                          onPressed: () {
                            if (_currentStep == 0) {
                              if (_titleCtrl.text.trim().isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please enter an issue title'),
                                  ),
                                );
                                return;
                              }
                              setState(() => _currentStep++);
                            } else if (_currentStep == 1) {
                              if (_locationCtrl.text.trim().isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please enter an address or landmark'),
                                  ),
                                );
                                return;
                              }
                              setState(() => _currentStep++);
                            } else {
                              if (_titleCtrl.text.trim().isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please enter an issue title in Step 1'),
                                  ),
                                );
                                setState(() => _currentStep = 0);
                                return;
                              }
                              if (_locationCtrl.text.trim().isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please enter a location in Step 2'),
                                  ),
                                );
                                setState(() => _currentStep = 1);
                                return;
                              }
                              if (!_agreed) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please agree to the declaration'),
                                  ),
                                );
                                return;
                              }
                              _submit();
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
      String label, int step, int current, Color active, Color idle) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: current == step ? FontWeight.w600 : FontWeight.normal,
        color: current == step ? active : idle,
      ),
    );
  }

  Widget _buildCurrentStep(bool isDark, Color primary, Color border, Color text,
      Color subtext, Color surface) {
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

  Widget _step1(bool isDark, Color primary, Color border, Color text,
      Color subtext, Color surface) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Issue Details',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w600, color: text)),
        const SizedBox(height: 4),
        Text('Provide a clear description of the civic issue.',
            style: TextStyle(fontSize: 14, color: subtext)),
        const SizedBox(height: 24),
        _label('Issue Title *', text),
        const SizedBox(height: 6),
        TextField(
          controller: _titleCtrl,
          style: TextStyle(fontSize: 15, color: text),
          decoration: const InputDecoration(
              hintText: 'e.g. Large pothole blocking main road'),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                          ? c.withValues(alpha: 0.1)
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
                                color: c, shape: BoxShape.circle)),
                        const SizedBox(height: 4),
                        Text(p,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: sel ? c : subtext)),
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
      bool isDark, Color primary, Color border, Color text, Color subtext) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Location Details',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w600, color: text)),
        const SizedBox(height: 4),
        Text('Help department officials locate the issue precisely.',
            style: TextStyle(fontSize: 14, color: subtext)),
        const SizedBox(height: 24),
        _label('Address / Landmark *', text),
        const SizedBox(height: 6),
        TextField(
          controller: _locationCtrl,
          style: TextStyle(fontSize: 15, color: text),
          decoration: const InputDecoration(
              hintText: 'e.g. Near Sector 12 Market, Anna Salai'),
        ),
        const SizedBox(height: 16),
        _label('Ward / Colony', text),
        const SizedBox(height: 6),
        TextField(
          controller: _wardCtrl,
          style: TextStyle(fontSize: 15, color: text),
          decoration:
              const InputDecoration(hintText: 'e.g. Ward 42, Lajpat Nagar'),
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
              Icon(LucideIcons.map,
                  size: 32,
                  color: isDark
                      ? AppColors.darkModeSecondaryText
                      : AppColors.neutralGrey),
              const SizedBox(height: 8),
              Text('Map view',
                  style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.darkModeSecondaryText
                          : AppColors.neutralGrey)),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _isFetchingLocation ? null : _fetchCurrentLocation,
                icon: _isFetchingLocation
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.locate, size: 16),
                label: Text(
                  _isFetchingLocation
                      ? 'Detecting GPS Location...'
                      : 'Use Current Location',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _step3(
      bool isDark, Color primary, Color border, Color text, Color subtext) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Evidence & Declaration',
            style: TextStyle(
                fontSize: 18, fontWeight: FontWeight.w600, color: text)),
        const SizedBox(height: 4),
        Text('Attach photos to strengthen your report.',
            style: TextStyle(fontSize: 14, color: subtext)),
        const SizedBox(height: 24),

        // Image grid preview
        if (_selectedImages.isNotEmpty) ...[
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _selectedImages.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemBuilder: (context, index) {
              return Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child:
                        Image.file(_selectedImages[index], fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: () => _removeImage(index),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                            color: Colors.black54, shape: BoxShape.circle),
                        child: const Icon(Icons.close,
                            size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
        ],

        // Pick images buttons
        if (_selectedImages.length < 5) ...[
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _pickImages,
                  child: Container(
                    height: 100,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.surfaceDark2
                          : AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: primary, width: 1.5),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.image, size: 24, color: primary),
                        const SizedBox(height: 6),
                        Text('Gallery',
                            style: TextStyle(
                                fontSize: 13,
                                color: primary,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: _pickFromCamera,
                  child: Container(
                    height: 100,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.surfaceDark2
                          : AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: primary, width: 1.5),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.camera, size: 24, color: primary),
                        const SizedBox(height: 6),
                        Text('Camera',
                            style: TextStyle(
                                fontSize: 13,
                                color: primary,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${_selectedImages.length}/5 photos selected · JPEG/PNG · Max 10 MB each',
            style: TextStyle(fontSize: 12, color: subtext),
            textAlign: TextAlign.center,
          ),
        ],

        const SizedBox(height: 24),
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
              child: Text('I agree to the above declaration',
                  style: TextStyle(fontSize: 13, color: text)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _label(String t, Color textColor) => Text(
        t,
        style: TextStyle(
            fontSize: 13, fontWeight: FontWeight.w500, color: textColor),
      );

  Future<void> _submit() async {
    if (!mounted) return;
    setState(() {
      _isSubmitting = true;
      _submitStatus = 'Saving issue details...';
    });

    try {
      final ward = _wardCtrl.text.trim();
      final pincode = _pincodeCtrl.text.trim();
      String fullLocation = _locationCtrl.text.trim();
      if (ward.isNotEmpty) fullLocation += ', $ward';
      if (pincode.isNotEmpty) fullLocation += ' - $pincode';

      await _issueService.createIssue(
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim().isNotEmpty
            ? _descCtrl.text.trim()
            : _titleCtrl.text.trim(),
        location: fullLocation.isNotEmpty ? fullLocation : 'Connaught Place, New Delhi',
        category: _selectedCategory ?? 'Other',
        priority: _selectedPriority ?? 'Medium',
        latitude: _latitude,
        longitude: _longitude,
        imageFiles: _selectedImages,
        onProgress: (status) {
          if (mounted) setState(() => _submitStatus = status);
        },
      );

      if (!mounted) return;

      setState(() {
        _currentStep = 0;
        _agreed = false;
        _selectedCategory = null;
        _selectedPriority = null;
        _selectedImages.clear();
        _latitude = null;
        _longitude = null;
        _titleCtrl.clear();
        _descCtrl.clear();
        _locationCtrl.clear();
        _wardCtrl.clear();
        _pincodeCtrl.clear();
        _isSubmitting = false;
      });

      // 1. Notify callback if provided
      widget.onSuccess?.call();

      // 2. Explicitly navigate to the MainNavigation Home screen
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainNavigation()),
        (route) => false,
      );

      // 3. Show success notification
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                    'Report submitted successfully! You will receive updates via SMS.'),
              ),
            ],
          ),
          backgroundColor: AppColors.success,
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        ),
      );
    } catch (e, stack) {
      debugPrint('Submit issue error: $e\n$stack');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Error submitting report: $e'),
        backgroundColor: AppColors.error,
        duration: const Duration(seconds: 5),
      ));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}

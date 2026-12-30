import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import '../../core/auth_service.dart';
import '../../navigation/main_nav.dart';
import '../../theme/app_colors.dart';
import '../officer_dashboard/officer_dashboard_screen.dart';

class OtpScreen extends StatefulWidget {
  final String identifier; // Phone number ya Email
  final bool isPhone; // Phone hai ya email
  final String? verificationId; // Sirf phone ke liye
  final String role; // Role of the user (Citizen or Officer)

  const OtpScreen({
    super.key,
    required this.identifier,
    required this.isPhone,
    required this.role,
    this.verificationId,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen>
    with SingleTickerProviderStateMixin {
  final _authService = AuthService();
  final _otpController = TextEditingController();
  bool _isLoading = false;
  String _errorText = '';
  int _resendTimer = 30;
  bool _canResend = false;
  Timer? _countdownTimer;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOut,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));

    _animController.forward();
    _startResendTimer();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _animController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _startResendTimer() {
    _countdownTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _resendTimer = 30;
      _canResend = false;
    });
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_resendTimer > 1) {
          _resendTimer--;
        } else {
          _resendTimer = 0;
          _canResend = true;
          timer.cancel();
        }
      });
    });
  }

  Future<void> _verifyOtp(String otp) async {
    if (otp.length < 6) {
      setState(() => _errorText = 'Poora 6-digit OTP daalen.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorText = '';
    });

    try {
      if (widget.isPhone && widget.verificationId != null) {
        // Phone OTP verify karo
        final result = await _authService.verifyPhoneOtp(
          verificationId: widget.verificationId!,
          otp: otp,
        );

        if (result != null && mounted) {
          _goToHome();
        }
      } else {
        // Email ke liye (Magic Link) — yahan OTP nahi hota, sirf confirm karo
        setState(() => _errorText = 'Email link aapke inbox mein hai. Wahan se click karein.');
        setState(() => _isLoading = false);
        return;
      }
    } on FirebaseAuthException catch (e) {
      setState(() {
        _errorText = e.code == 'invalid-verification-code'
            ? 'OTP galat hai. Dobara check karein.'
            : e.code == 'session-expired'
                ? 'OTP expire ho gaya. Dobara bhejein.'
                : e.message ?? 'Kuch error hua. Try karein.';
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorText = 'Unexpected error: $e';
        _isLoading = false;
      });
    }
  }

  void _goToHome() {
    if (widget.role == 'Officer') {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const OfficerDashboardScreen()),
        (route) => false,
      );
    } else {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainNavigation()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primary = Color(0xFF191B66);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0D1117) : const Color(0xFFF5F7FA),
      body: Stack(
        children: [
          // --- Background gradient blobs ---
          Positioned(
            top: -80,
            right: -60,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    primary.withValues(alpha: 0.2),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            left: -80,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.saffron.withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // --- Main Content ---
          SafeArea(
            child: Column(
              children: [
                // Back button
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF161B22)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: isDark ? Colors.white : primary,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),

                // Scrollable content
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: FadeTransition(
                      opacity: _fadeAnim,
                      child: SlideTransition(
                        position: _slideAnim,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const SizedBox(height: 20),

                            // OTP Icon with glow
                            Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [primary, const Color(0xFF3949AB)],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: primary.withValues(alpha: 0.4),
                                    blurRadius: 30,
                                    spreadRadius: 5,
                                  ),
                                ],
                              ),
                              child: Icon(
                                widget.isPhone
                                    ? Icons.phone_android_rounded
                                    : Icons.mark_email_read_rounded,
                                size: 48,
                                color: Colors.white,
                              ),
                            ),

                            const SizedBox(height: 32),

                            Text(
                              widget.isPhone
                                  ? 'Phone Verify Karein'
                                  : 'Email Check Karein',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : primary,
                                letterSpacing: -0.5,
                              ),
                            ),

                            const SizedBox(height: 10),

                            RichText(
                              textAlign: TextAlign.center,
                              text: TextSpan(
                                style: TextStyle(
                                  fontSize: 15,
                                  color: isDark
                                      ? Colors.white54
                                      : AppColors.secondaryText,
                                  height: 1.5,
                                ),
                                children: [
                                  TextSpan(
                                    text: widget.isPhone
                                        ? 'Humne aapke '
                                        : 'Humne aapki ',
                                  ),
                                  TextSpan(
                                    text: widget.identifier,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: isDark ? Colors.white : primary,
                                    ),
                                  ),
                                  TextSpan(
                                    text: widget.isPhone
                                        ? ' par 6-digit OTP bheja hai.'
                                        : ' par login link bheja hai.',
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 44),

                            // OTP Input (sirf phone ke liye)
                            if (widget.isPhone) ...[
                              PinCodeTextField(
                                appContext: context,
                                length: 6,
                                controller: _otpController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                animationType: AnimationType.scale,
                                animationDuration:
                                    const Duration(milliseconds: 200),
                                pinTheme: PinTheme(
                                  shape: PinCodeFieldShape.box,
                                  borderRadius: BorderRadius.circular(14),
                                  fieldHeight: 58,
                                  fieldWidth: 48,
                                  activeFillColor: isDark
                                      ? const Color(0xFF21262D)
                                      : Colors.white,
                                  inactiveFillColor: isDark
                                      ? const Color(0xFF161B22)
                                      : const Color(0xFFF0F2F8),
                                  selectedFillColor: isDark
                                      ? const Color(0xFF21262D)
                                      : Colors.white,
                                  activeColor: primary,
                                  inactiveColor: isDark
                                      ? const Color(0xFF30363D)
                                      : AppColors.borderLight,
                                  selectedColor: primary,
                                  borderWidth: 2,
                                ),
                                enableActiveFill: true,
                                onCompleted: (otp) => _verifyOtp(otp),
                                onChanged: (value) {
                                  if (_errorText.isNotEmpty) {
                                    setState(() => _errorText = '');
                                  }
                                },
                              ),

                              if (_errorText.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.errorLight,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        color: AppColors.error,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _errorText,
                                          style: const TextStyle(
                                            color: AppColors.error,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              const SizedBox(height: 32),

                              // Verify Button
                              SizedBox(
                                width: double.infinity,
                                height: 56,
                                child: ElevatedButton(
                                  onPressed: _isLoading
                                      ? null
                                      : () => _verifyOtp(_otpController.text),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primary,
                                    disabledBackgroundColor:
                                        primary.withValues(alpha: 0.5),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    elevation: 4,
                                    shadowColor:
                                        primary.withValues(alpha: 0.4),
                                  ),
                                  child: _isLoading
                                      ? const SizedBox(
                                          width: 24,
                                          height: 24,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      : const Text(
                                          'OTP Verify Karein',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                ),
                              ),
                            ] else ...[
                              // Email ke liye info box
                              Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF161B22)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: primary.withValues(alpha: 0.3),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.05),
                                      blurRadius: 15,
                                    ),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    const Icon(
                                      Icons.inbox_rounded,
                                      size: 48,
                                      color: Color(0xFF191B66),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Inbox Khol Kar Login Karein',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                        color: isDark
                                            ? Colors.white
                                            : const Color(0xFF191B66),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Aapki email mein ek secure login link bheja gaya hai. '
                                      'Woh email khol kar link par click karein — aap automatically login ho jayenge.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: isDark
                                            ? Colors.white54
                                            : AppColors.secondaryText,
                                        height: 1.6,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.govBlueLight,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.info_outline_rounded,
                                            size: 16,
                                            color: AppColors.govBlue,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Spam/Junk folder bhi check karein',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppColors.govBlue,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            const SizedBox(height: 28),

                            // Resend OTP
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'OTP nahi aaya? ',
                                  style: TextStyle(
                                    color: isDark
                                        ? Colors.white54
                                        : AppColors.secondaryText,
                                    fontSize: 14,
                                  ),
                                ),
                                GestureDetector(
                                  onTap: _canResend
                                      ? () {
                                          Navigator.pop(context);
                                        }
                                      : null,
                                  child: Text(
                                    _canResend
                                        ? 'Dobara Bhejein'
                                        : 'Dobara bhejein (${_resendTimer}s)',
                                    style: TextStyle(
                                      color: _canResend
                                          ? primary
                                          : AppColors.mutedText,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

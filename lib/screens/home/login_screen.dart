import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/auth_service.dart';
import '../../navigation/main_nav.dart';
import '../../theme/app_colors.dart';
import '../../core/role_state.dart';
import 'otp_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _authService = AuthService();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  // Toggle: Phone ya Email
  bool _isPhoneMode = true;
  bool _isLoading = false;
  String _errorText = '';
  String _selectedRole = 'Citizen'; // Added role state

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {
        _isPhoneMode = _tabController.index == 0;
        _errorText = '';
      });
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  // ============================================================
  // PHONE OTP SEND
  // ============================================================
  Future<void> _sendPhoneOtp() async {
    final phone = _phoneController.text.trim();

    if (phone.isEmpty) {
      setState(() => _errorText = 'Phone number daalen.');
      return;
    }
    if (phone.length < 10) {
      setState(() => _errorText = 'Valid 10-digit phone number daalen.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorText = '';
    });

    final fullPhone = '+91$phone'; // India ke liye +91 prefix

    await _authService.sendPhoneOtp(
      phoneNumber: fullPhone,
      onCodeSent: (verificationId) {
        setState(() => _isLoading = false);
        if (mounted) {
          Navigator.push(
            context,
            _slideRoute(
              OtpScreen(
                identifier: fullPhone,
                isPhone: true,
                verificationId: verificationId,
                role: _selectedRole, // Passing role to OtpScreen
              ),
            ),
          );
        }
      },
      onError: (error) {
        setState(() {
          _isLoading = false;
          _errorText = error;
        });
      },
      onAutoVerified: (credential) async {
        // Android auto-verify
        final result = await _authService.signInWithPhoneCredential(credential);
        if (result != null && mounted) {
          _goToHome();
        }
      },
    );
  }

  // ============================================================
  // EMAIL MAGIC LINK SEND
  // ============================================================
  Future<void> _sendEmailLink() async {
    final email = _emailController.text.trim();

    if (email.isEmpty) {
      setState(() => _errorText = 'Email address daalen.');
      return;
    }
    if (!RegExp(r'^[\w-.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
      setState(() => _errorText = 'Valid email daalen.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorText = '';
    });

    await _authService.sendEmailLink(
      email: email,
      onSuccess: () {
        setState(() => _isLoading = false);
        if (mounted) {
          Navigator.push(
            context,
            _slideRoute(
              OtpScreen(
                identifier: email,
                isPhone: false,
                role: _selectedRole, // Passing role to OtpScreen
              ),
            ),
          );
        }
      },
      onError: (error) {
        setState(() {
          _isLoading = false;
          _errorText = error;
        });
      },
    );
  }

  void _goToHome() {
    isOfficerMode.value = _selectedRole == 'Officer';
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainNavigation()),
      (route) => false,
    );
  }

  // Custom slide page route
  PageRoute _slideRoute(Widget page) {
    return PageRouteBuilder(
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, animation, __, child) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1.0, 0.0),
            end: Offset.zero,
          ).animate(
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
          ),
          child: child,
        );
      },
      transitionDuration: const Duration(milliseconds: 400),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primary = Color(0xFF191B66);
    const primaryLight = Color(0xFF3949AB);

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0D1117) : const Color(0xFFF5F7FA),
      body: Stack(
        children: [
          // ========== DECORATIVE BACKGROUND ==========
          Positioned(
            top: -120,
            left: -80,
            child: Container(
              width: 350,
              height: 350,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    primary.withValues(alpha: isDark ? 0.25 : 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 80,
            right: -100,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.saffron.withValues(alpha: 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -80,
            right: -50,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.indiaGreen.withValues(alpha: 0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // ========== MAIN CONTENT ==========
          SafeArea(
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(height: 48),

                      // --- LOGO + APP NAME ---
                      _buildLogoSection(isDark, primary)
                          .animate()
                          .fadeIn(duration: 500.ms)
                          .slideY(begin: -0.2, end: 0),

                      const SizedBox(height: 48),

                      // --- CARD CONTAINER ---
                      Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF161B22)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: primary.withValues(
                                alpha: isDark ? 0.15 : 0.08,
                              ),
                              blurRadius: 40,
                              spreadRadius: 0,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Title
                              Text(
                                'Login Karein',
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white : primary,
                                  letterSpacing: -0.5,
                                ),
                              ).animate().fadeIn(delay: 200.ms).slideX(
                                    begin: -0.1,
                                    end: 0,
                                  ),
                              const SizedBox(height: 4),
                              Text(
                                'Phone ya Email se OTP se secure login',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark
                                      ? Colors.white54
                                      : AppColors.secondaryText,
                                ),
                              ).animate().fadeIn(delay: 300.ms),

                              const SizedBox(height: 20),

                              // --- ROLE SELECTOR ---
                              _buildRoleSelector(isDark, primary),
                              const SizedBox(height: 20),

                              // --- TAB BAR (Phone / Email) ---
                              _buildTabBar(isDark, primary, primaryLight),

                              const SizedBox(height: 20),

                              // --- INPUT FIELD ---
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 300),
                                transitionBuilder: (child, animation) =>
                                    FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0.05, 0),
                                      end: Offset.zero,
                                    ).animate(animation),
                                    child: child,
                                  ),
                                ),
                                child: _isPhoneMode
                                    ? _buildPhoneField(isDark, primary)
                                    : _buildEmailField(isDark, primary),
                              ),

                              // --- ERROR MESSAGE ---
                              if (_errorText.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                _buildErrorBox(),
                              ],

                              const SizedBox(height: 24),

                              // --- SEND OTP BUTTON ---
                              _buildSendButton(
                                isDark,
                                primary,
                                primaryLight,
                              ),

                              const SizedBox(height: 20),

                              // --- DIVIDER ---
                              Row(
                                children: [
                                  Expanded(
                                    child: Divider(
                                      color: isDark
                                          ? Colors.white12
                                          : Colors.grey.shade200,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                    ),
                                    child: Text(
                                      'ya seedha',
                                      style: TextStyle(
                                        color: isDark
                                            ? Colors.white38
                                            : Colors.grey.shade400,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(
                                      color: isDark
                                          ? Colors.white12
                                          : Colors.grey.shade200,
                                    ),
                                  ),
                                ],
                              ),

                              const SizedBox(height: 20),

                              // --- SKIP BUTTON (Dev mode) ---
                              _buildSkipButton(isDark, primary),
                            ],
                          ),
                        ),
                      )
                          .animate()
                          .fadeIn(delay: 150.ms, duration: 500.ms)
                          .slideY(begin: 0.15, end: 0),

                      const SizedBox(height: 28),

                      // --- FOOTER ---
                      _buildFooter(isDark),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // HELPER WIDGETS
  // ============================================================

  Widget _buildLogoSection(bool isDark, Color primary) {
    return Column(
      children: [
        // Ashoka Chakra-inspired logo
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 90,
              height: 90,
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
                    blurRadius: 25,
                    spreadRadius: 3,
                  ),
                ],
              ),
              child: const Icon(
                Icons.shield_rounded,
                size: 44,
                color: Colors.white,
              ),
            ),
            Positioned(
              bottom: 2,
              right: 2,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: AppColors.saffron,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.verified_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ShaderMask(
          shaderCallback: (bounds) => LinearGradient(
            colors: [primary, const Color(0xFF3949AB)],
          ).createShader(bounds),
          child: const Text(
            'AI Govern',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -1,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Nagrik Empowerment Platform',
          style: TextStyle(
            fontSize: 13,
            color: isDark ? Colors.white54 : AppColors.secondaryText,
            letterSpacing: 0.3,
          ),
        ),
        const SizedBox(height: 12),
        // India flag strip
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 32, height: 4, color: AppColors.saffron),
            Container(width: 32, height: 4, color: Colors.white),
            Container(width: 32, height: 4, color: AppColors.indiaGreen),
          ],
        ),
      ],
    );
  }

  Widget _buildRoleSelector(bool isDark, Color primary) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF21262D) : const Color(0xFFF0F2F8),
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          _buildRoleOption('Citizen', Icons.person_rounded, isDark, primary),
          _buildRoleOption('Officer', Icons.admin_panel_settings_rounded, isDark, primary),
        ],
      ),
    );
  }

  Widget _buildRoleOption(String role, IconData icon, bool isDark, Color primary) {
    final isSelected = _selectedRole == role;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedRole = role),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    )
                  ]
                : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? Colors.white : (isDark ? Colors.white54 : AppColors.secondaryText),
              ),
              const SizedBox(width: 6),
              Text(
                role,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: isSelected ? Colors.white : (isDark ? Colors.white54 : AppColors.secondaryText),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabBar(bool isDark, Color primary, Color primaryLight) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF21262D) : const Color(0xFFF0F2F8),
        borderRadius: BorderRadius.circular(14),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: primary,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: primary.withValues(alpha: 0.35),
              blurRadius: 10,
              spreadRadius: 0,
            ),
          ],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor:
            isDark ? Colors.white54 : AppColors.secondaryText,
        labelStyle:
            const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        tabs: const [
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.phone_android_rounded, size: 16),
                SizedBox(width: 6),
                Text('Phone'),
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.email_rounded, size: 16),
                SizedBox(width: 6),
                Text('Email'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneField(bool isDark, Color primary) {
    return Column(
      key: const ValueKey('phone'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Phone Number',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white70 : AppColors.secondaryText,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF21262D) : const Color(0xFFF5F7FA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? const Color(0xFF30363D) : AppColors.borderLight,
            ),
          ),
          child: Row(
            children: [
              // Country code
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 16,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(
                      color: isDark
                          ? const Color(0xFF30363D)
                          : AppColors.borderLight,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    const Text('🇮🇳', style: TextStyle(fontSize: 18)),
                    const SizedBox(width: 6),
                    Text(
                      '+91',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : primary,
                        fontSize: 15,
                      ),
                    ),
                    Icon(
                      Icons.arrow_drop_down,
                      size: 18,
                      color: isDark ? Colors.white54 : AppColors.mutedText,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 10,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: '9876543210',
                    hintStyle: TextStyle(
                      color: isDark ? Colors.white30 : Colors.grey.shade400,
                      fontWeight: FontWeight.normal,
                    ),
                    border: InputBorder.none,
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '📱 OTP aapke number par SMS se aayega',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? Colors.white38 : AppColors.mutedText,
          ),
        ),
      ],
    );
  }

  Widget _buildEmailField(bool isDark, Color primary) {
    return Column(
      key: const ValueKey('email'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Email Address',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white70 : AppColors.secondaryText,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF21262D) : const Color(0xFFF5F7FA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark ? const Color(0xFF30363D) : AppColors.borderLight,
            ),
          ),
          child: TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black87,
              fontSize: 16,
            ),
            decoration: InputDecoration(
              hintText: 'aapki@email.com',
              hintStyle: TextStyle(
                color: isDark ? Colors.white30 : Colors.grey.shade400,
              ),
              prefixIcon: Icon(
                Icons.email_outlined,
                color: isDark ? Colors.white38 : AppColors.mutedText,
                size: 20,
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 16,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '📧 Ek secure magic link aapki email par bheja jayega',
          style: TextStyle(
            fontSize: 12,
            color: isDark ? Colors.white38 : AppColors.mutedText,
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBox() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.errorLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.error,
            size: 18,
          ),
          const SizedBox(width: 10),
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
    ).animate().shake(hz: 3, offset: const Offset(4, 0));
  }

  Widget _buildSendButton(bool isDark, Color primary, Color primaryLight) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _isLoading
                ? [Colors.grey.shade400, Colors.grey.shade400]
                : [primary, primaryLight],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: _isLoading
              ? []
              : [
                  BoxShadow(
                    color: primary.withValues(alpha: 0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: ElevatedButton(
          onPressed: _isLoading
              ? null
              : () {
                  if (_isPhoneMode) {
                    _sendPhoneOtp();
                  } else {
                    _sendEmailLink();
                  }
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2.5,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _isPhoneMode
                          ? Icons.send_to_mobile_rounded
                          : Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _isPhoneMode ? 'OTP Bhejein' : 'Magic Link Bhejein',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildSkipButton(bool isDark, Color primary) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: OutlinedButton.icon(
        onPressed: _goToHome,
        style: OutlinedButton.styleFrom(
          side: BorderSide(
            color: isDark ? Colors.white24 : AppColors.borderLight,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        icon: Icon(
          Icons.explore_rounded,
          size: 18,
          color: isDark ? Colors.white54 : AppColors.secondaryText,
        ),
        label: Text(
          'Guest ke taur par dekhein',
          style: TextStyle(
            color: isDark ? Colors.white54 : AppColors.secondaryText,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildFooter(bool isDark) {
    return Column(
      children: [
        // Security badges
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildBadge(Icons.security_rounded, 'OTP Secured', isDark),
            const SizedBox(width: 12),
            _buildBadge(Icons.verified_user_rounded, 'Govt Verified', isDark),
            const SizedBox(width: 12),
            _buildBadge(Icons.lock_rounded, 'End-to-End', isDark),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Login karke aap hamare Terms of Service aur\nPrivacy Policy se agree karte hain.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            color: isDark ? Colors.white30 : Colors.grey.shade400,
            height: 1.5,
          ),
        ),
      ],
    )
        .animate()
        .fadeIn(delay: 400.ms);
  }

  Widget _buildBadge(IconData icon, String label, bool isDark) {
    return Row(
      children: [
        Icon(
          icon,
          size: 13,
          color: isDark ? Colors.white38 : AppColors.mutedText,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: isDark ? Colors.white38 : AppColors.mutedText,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

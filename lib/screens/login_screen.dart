import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/providers.dart';
import '../theme/app_theme.dart';

enum AuthMode { login, registerStudent, registerAdmin }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen>
    with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _libraryIdController = TextEditingController();

  AuthMode _mode = AuthMode.login;
  String? _errorMessage;
  bool _isLoading = false;
  bool _obscurePassword = true;

  late AnimationController _heroAnimController;
  late AnimationController _formAnimController;
  late Animation<double> _heroScale;
  late Animation<double> _formSlide;
  late Animation<double> _formFade;

  @override
  void initState() {
    super.initState();
    _heroAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _formAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _heroScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _heroAnimController, curve: Curves.easeOutCubic),
    );
    _formSlide = Tween<double>(begin: 40, end: 0).animate(
      CurvedAnimation(parent: _formAnimController, curve: Curves.easeOutCubic),
    );
    _formFade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _formAnimController, curve: Curves.easeOut),
    );

    _heroAnimController.forward();
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _formAnimController.forward();
    });

    try {
      final uri = Uri.base;
      if (uri.queryParameters.containsKey('libraryId')) {
        _mode = AuthMode.registerStudent;
        _libraryIdController.text = uri.queryParameters['libraryId']!;
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _libraryIdController.dispose();
    _heroAnimController.dispose();
    _formAnimController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() { _isLoading = true; _errorMessage = null; });

    try {
      final authNotifier = ref.read(authProvider.notifier);
      if (_mode == AuthMode.login) {
        await authNotifier.login(
          _emailController.text.trim(), _passwordController.text,
        );
      } else if (_mode == AuthMode.registerStudent) {
        final libId = _libraryIdController.text.trim();
        if (libId.isEmpty) throw Exception("No library selected. Please enter the Library ID first.");
        await authNotifier.register(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          libraryId: libId,
          isAdmin: false,
        );
      } else if (_mode == AuthMode.registerAdmin) {
        await authNotifier.register(
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          email: _emailController.text.trim(),
          password: _passwordController.text,
          libraryId: null,
          isAdmin: true,
        );
      }
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setBool('has_logged_in_before', true);
    } catch (e) {
      final msg = e is AuthException ? e.message : e.toString().replaceAll('Exception: ', '');
      
      if (msg.contains('Registration successful!')) {
        if (mounted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text('Check your email'),
              content: Text(msg),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    if (mounted) {
                      setState(() {
                        _mode = AuthMode.login;
                        _errorMessage = null;
                      });
                    }
                  },
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
      } else if (mounted) {
        if (msg.toLowerCase().contains('email not confirmed')) {
          setState(() {
            _errorMessage = 'Please check your email and click the confirmation link before logging in.';
          });
        } else {
          setState(() {
            _errorMessage = msg;
          });
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
  String get _title {
    switch (_mode) {
      case AuthMode.login: return 'Welcome back';
      case AuthMode.registerStudent: return 'Join Library';
      case AuthMode.registerAdmin: return 'Create Workspace';
    }
  }

  String get _subtitle {
    switch (_mode) {
      case AuthMode.login: return 'Sign in to access your dashboard';
      case AuthMode.registerStudent: return 'Create your student account to book seats';
      case AuthMode.registerAdmin: return 'Register as a library administrator';
    }
  }

  String get _buttonText {
    switch (_mode) {
      case AuthMode.login: return 'Sign In';
      case AuthMode.registerStudent: return 'Create Account';
      case AuthMode.registerAdmin: return 'Create Workspace';
    }
  }

  void _switchMode(AuthMode mode) {
    _formAnimController.reverse().then((_) {
      setState(() { _mode = mode; _errorMessage = null; });
      _formAnimController.forward();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // ── Hero Section ──
            ScaleTransition(
              scale: _heroScale,
              child: _buildHeroSection(),
            ),
            // ── Form Section ──
            AnimatedBuilder(
              animation: _formAnimController,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, _formSlide.value),
                child: Opacity(
                  opacity: _formFade.value,
                  child: child,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                child: Column(
                  children: [
                    _buildFormCard(),
                    const SizedBox(height: 20),
                    _buildModeSwitcher(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(28, 56, 28, 40),
      decoration: const BoxDecoration(
        color: AppTheme.brandDeep,
      ),
      child: Stack(
        children: [
          // Decorative circles
          Positioned(
            right: -20,
            top: -20,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            right: 40,
            bottom: -30,
            child: Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Logo
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                    ),
                    child: const Icon(Icons.local_library_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'LIBRASpace',
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 36),
              Text(
                'Study Smarter,\nManage Better.',
                style: GoogleFonts.inter(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -1.0,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(AppTheme.radiusFull),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                ),
                child: Text(
                  '✦  Enterprise Library Management Platform',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: Colors.white.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // Stats chips
              Row(
                children: [
                  _buildHeroChip(Icons.chair_alt_rounded, 'Seat Booking'),
                  const SizedBox(width: 8),
                  _buildHeroChip(Icons.analytics_rounded, 'Analytics'),
                  const SizedBox(width: 8),
                  _buildHeroChip(Icons.payments_rounded, 'Fee Mgmt'),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppTheme.radiusFull),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 12),
          const SizedBox(width: 5),
          Text(label, style: GoogleFonts.inter(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  Widget _buildFormCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        boxShadow: AppTheme.cardShadow,
        border: Border.all(color: AppTheme.border, width: 1),
      ),
      padding: const EdgeInsets.all(28),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              children: [
                if (_mode != AuthMode.login)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Material(
                      color: AppTheme.surfaceVariant,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.hardEdge,
                      child: InkWell(
                        onTap: () => _switchMode(AuthMode.login),
                        child: const Padding(
                          padding: EdgeInsets.all(8.0),
                          child: Icon(Icons.arrow_back_rounded, size: 20, color: AppTheme.textSecondary),
                        ),
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.brandColor,
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                  ),
                  child: Icon(
                    _mode == AuthMode.login
                        ? Icons.login_rounded
                        : _mode == AuthMode.registerStudent
                            ? Icons.school_rounded
                            : Icons.business_center_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_title, style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700, color: AppTheme.textPrimary, letterSpacing: -0.3)),
                      Text(_subtitle, style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),

            if (_mode != AuthMode.login) ...[
              _buildFieldGroup('Full Name', _nameController, 'John Doe', Icons.person_outline_rounded,
                  validator: (v) => (v == null || v.isEmpty) ? 'Name required' : null),
              const SizedBox(height: 16),
              _buildFieldGroup('Phone Number', _phoneController, '+91 98765 43210', Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (v) => (v == null || v.isEmpty) ? 'Phone required' : null),
              const SizedBox(height: 16),
              if (_mode == AuthMode.registerStudent) ...[
                _buildFieldGroup('Library ID', _libraryIdController, 'e.g. LIB-5B4CYZ', Icons.domain_rounded,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Library ID required' : null),
                const SizedBox(height: 16),
              ],
            ],

            _buildFieldGroup('Email Address', _emailController, 'name@example.com', Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                validator: (v) => (v == null || !v.contains('@')) ? 'Valid email required' : null),
            const SizedBox(height: 16),

            // Password field with forgot
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Password', style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                if (_mode == AuthMode.login)
                  TextButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          title: const Text('Forgot Password?'),
                          content: const Text('Please contact your library administrator to reset your password.'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('OK'),
                            ),
                          ],
                        ),
                      );
                    },
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                    child: Text('Forgot password?', style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.brandColor)),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _buildPasswordField(),
            const SizedBox(height: 24),

            // Error Banner
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppTheme.errorLight,
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  border: Border.all(color: AppTheme.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: AppTheme.error, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(_errorMessage!, style: GoogleFonts.inter(fontSize: 13, color: AppTheme.errorDark, fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              ),
            ],

            // Primary CTA
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.brandColor,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppTheme.brandMid,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusMd)),
                  elevation: 0,
                ),
                child: _isLoading
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(_buttonText, style: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700)),
                          const SizedBox(width: 8),
                          const Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeSwitcher() {
    if (_mode == AuthMode.login) {
      return Column(
        children: [
          _buildSwitchLink(
            'New student?',
            'Create account →',
            () => _switchMode(AuthMode.registerStudent),
          ),
          const SizedBox(height: 8),
          _buildSwitchLink(
            'Library owner?',
            'Register workspace →',
            () => _switchMode(AuthMode.registerAdmin),
          ),
        ],
      );
    } else {
      return _buildSwitchLink(
        'Already have an account?',
        'Sign in →',
        () => _switchMode(AuthMode.login),
      );
    }
  }

  Widget _buildSwitchLink(String prefix, String action, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: AppTheme.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(prefix, style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textSecondary)),
            const SizedBox(width: 6),
            Text(action, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.brandColor)),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldGroup(
    String label,
    TextEditingController controller,
    String hint,
    IconData icon, {
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          validator: validator,
          style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textPrimary, fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, size: 18, color: AppTheme.textTertiary),
            filled: true,
            fillColor: AppTheme.surfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField() {
    return TextFormField(
      controller: _passwordController,
      obscureText: _obscurePassword,
      validator: (v) => (v == null || v.length < 6) ? 'Password must be 6+ characters' : null,
      style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textPrimary, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        hintText: '••••••••',
        prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18, color: AppTheme.textTertiary),
        suffixIcon: IconButton(
          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
          icon: Icon(
            _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            size: 18, color: AppTheme.textTertiary,
          ),
        ),
        filled: true,
        fillColor: AppTheme.surfaceVariant,
      ),
    );
  }
}

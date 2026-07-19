import 'dart:async';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

enum AuthBrandingStyle { standard, forgotPassword, otp, resetPassword, signup }

class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.child,
    this.branding = AuthBrandingStyle.standard,
  });

  final Widget child;
  final AuthBrandingStyle branding;

  bool get _showSlider =>
      branding == AuthBrandingStyle.standard ||
      branding == AuthBrandingStyle.signup ||
      branding == AuthBrandingStyle.forgotPassword ||
      branding == AuthBrandingStyle.resetPassword ||
      branding == AuthBrandingStyle.otp;

  String? get _rightIllustration {
    switch (branding) {
      case AuthBrandingStyle.forgotPassword:
        return 'assets/images/forgotpassword.png';
      case AuthBrandingStyle.otp:
        return null;
      case AuthBrandingStyle.resetPassword:
        return 'assets/images/otp.png';
      case AuthBrandingStyle.standard:
      case AuthBrandingStyle.signup:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 900) {
            return _buildCompactLayout();
          }

          final illustration = _rightIllustration;

          return Row(
            children: [
              Expanded(
                child: _LeftBrandingPanel(
                  branding: branding,
                  showSlider: _showSlider,
                ),
              ),
              Expanded(
                child: ColoredBox(
                  color: AppColors.background,
                  child: SafeArea(
                    child: illustration != null
                        ? SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(56, 28, 56, 32),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Image.asset(
                                  illustration,
                                  height: 280,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(height: 12),
                                Center(
                                  child: ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 380),
                                    child: child,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 72,
                                vertical: 48,
                              ),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 380),
                                child: child,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCompactLayout() {
    final illustration = _rightIllustration;

    return ColoredBox(
      color: AppColors.background,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
          child: Column(
            children: [
              _CompactBrandingHeader(
                branding: branding,
                showSlider: _showSlider,
              ),
              if (illustration != null) ...[
                const SizedBox(height: 16),
                Image.asset(
                  illustration,
                  height: 220,
                  fit: BoxFit.contain,
                ),
              ],
              const SizedBox(height: 36),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _LeftBrandingPanel extends StatelessWidget {
  const _LeftBrandingPanel({
    required this.branding,
    required this.showSlider,
  });

  final AuthBrandingStyle branding;
  final bool showSlider;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary,
            Color(0xFFAA1527),
          ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -100,
            right: -80,
            child: _DecorativeCircle(size: 260, opacity: 0.07),
          ),
          Positioned(
            bottom: -120,
            left: -100,
            child: _DecorativeCircle(size: 300, opacity: 0.05),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
              child: Column(
                children: [
                  const _LogoHeader(onDark: true),
                  if (showSlider) ...[
                    const SizedBox(height: 20),
                    _BrandingBody(branding: branding),
                    const SizedBox(height: 16),
                    const Expanded(child: _AuthSlideCarousel()),
                    const SizedBox(height: 16),
                    const _BrandQuote(),
                  ] else ...[
                    const SizedBox(height: 32),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: _BrandingBody(branding: branding),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DecorativeCircle extends StatelessWidget {
  const _DecorativeCircle({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacity),
      ),
    );
  }
}

class _LogoHeader extends StatelessWidget {
  const _LogoHeader({this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.3),
              width: 2,
            ),
          ),
          child: Center(
            child: Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(10),
              child: Image.asset(
                'assets/images/logo.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'BloodBuddy',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: onDark ? Colors.white : AppColors.primary,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: BoxDecoration(
            color: onDark
                ? Colors.white.withValues(alpha: 0.12)
                : AppColors.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'Organization Portal',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: onDark
                  ? Colors.white.withValues(alpha: 0.8)
                  : AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _BrandingBody extends StatelessWidget {
  const _BrandingBody({required this.branding});

  final AuthBrandingStyle branding;

  @override
  Widget build(BuildContext context) {
    switch (branding) {
      case AuthBrandingStyle.forgotPassword:
        return const _TextOnlyBranding(
          title: 'Forgot your password?',
          description:
              "We'll send a verification code to your email so you can reset it securely.",
        );
      case AuthBrandingStyle.otp:
        return const _TextOnlyBranding(
          title: 'Verify your email',
          description:
              'Enter the 5-digit code sent to your inbox to activate your account.',
        );
      case AuthBrandingStyle.resetPassword:
        return const _TextOnlyBranding(
          title: 'Reset your password',
          description:
              'Enter the code from your email and choose a new secure password.',
        );
      case AuthBrandingStyle.signup:
        return const _TextBranding(headline: 'Join BloodBuddy');
      case AuthBrandingStyle.standard:
        return const _TextBranding(headline: 'Welcome back!!');
    }
  }
}

class _TextBranding extends StatelessWidget {
  const _TextBranding({required this.headline});

  final String headline;

  @override
  Widget build(BuildContext context) {
    return Text(
      headline,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        color: Colors.white,
        letterSpacing: -0.3,
      ),
    );
  }
}

class _TextOnlyBranding extends StatelessWidget {
  const _TextOnlyBranding({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: -0.5,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          description,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            height: 1.6,
            color: Colors.white.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}

class _AuthSlideCarousel extends StatefulWidget {
  const _AuthSlideCarousel();

  static const _slides = [
    'assets/images/slide1.png',
    'assets/images/slide2.png',
    'assets/images/slide3.png',
    'assets/images/slide4.png',
    'assets/images/slide5.png',
    'assets/images/slide6.png',
  ];

  @override
  State<_AuthSlideCarousel> createState() => _AuthSlideCarouselState();
}

class _AuthSlideCarouselState extends State<_AuthSlideCarousel> {
  late final PageController _pageController;
  Timer? _timer;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _nextSlide());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _nextSlide() {
    if (!mounted) return;
    final next = (_currentPage + 1) % _AuthSlideCarousel._slides.length;
    _pageController.animateToPage(
      next,
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (index) => setState(() => _currentPage = index),
            itemCount: _AuthSlideCarousel._slides.length,
            itemBuilder: (context, index) {
              return Image.asset(
                _AuthSlideCarousel._slides[index],
                fit: BoxFit.contain,
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            _AuthSlideCarousel._slides.length,
            (index) => AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: _currentPage == index ? 20 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: _currentPage == index
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BrandQuote extends StatelessWidget {
  const _BrandQuote();

  @override
  Widget build(BuildContext context) {
    return Text(
      '"Every login brings hope to someone in need."',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 12,
        height: 1.5,
        fontStyle: FontStyle.italic,
        color: Colors.white.withValues(alpha: 0.55),
      ),
    );
  }
}

class _CompactBrandingHeader extends StatelessWidget {
  const _CompactBrandingHeader({
    required this.branding,
    required this.showSlider,
  });

  final AuthBrandingStyle branding;
  final bool showSlider;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, Color(0xFFAA1527)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const _LogoHeader(onDark: true),
          const SizedBox(height: 24),
          _BrandingBody(branding: branding),
          if (showSlider) ...[
            const SizedBox(height: 24),
            const SizedBox(
              height: 200,
              child: _AuthSlideCarousel(),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shared auth form header used on the right panel.
class AuthFormHeader extends StatelessWidget {
  const AuthFormHeader({
    super.key,
    required this.title,
    this.subtitle,
  });

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            letterSpacing: -0.5,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.textSecondary.withValues(alpha: 0.85),
            ),
          ),
        ],
        const SizedBox(height: 28),
      ],
    );
  }
}

/// Error banner for auth forms.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.15)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.error,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Labeled text field helper for auth forms.
class AuthTextField extends StatelessWidget {
  const AuthTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hintText,
    this.obscureText = false,
    this.keyboardType,
    this.prefixIcon,
    this.suffixIcon,
    this.validator,
    this.onFieldSubmitted,
    this.maxLength,
  });

  final String label;
  final TextEditingController controller;
  final String? hintText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          maxLength: maxLength,
          style: const TextStyle(
            fontSize: 14,
            color: AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            counterText: '',
            filled: true,
            fillColor: AppColors.inputBackground,
            prefixIcon: prefixIcon != null
                ? Icon(
                    prefixIcon,
                    size: 20,
                    color: AppColors.textSecondary.withValues(alpha: 0.5),
                  )
                : null,
            suffixIcon: suffixIcon,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: AppColors.textSecondary.withValues(alpha: 0.15),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.error),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
          validator: validator,
          onFieldSubmitted: onFieldSubmitted,
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Primary auth action button.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 0,
        ),
        child: isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
              ),
      ),
    );
  }
}

/// Footer link row e.g. "Don't have an account? Sign up"
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.prefix,
    required this.linkText,
    required this.onTap,
  });

  final String prefix;
  final String linkText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          prefix,
          style: TextStyle(
            fontSize: 14,
            color: AppColors.textSecondary.withValues(alpha: 0.8),
          ),
        ),
        GestureDetector(
          onTap: onTap,
          child: Text(
            linkText,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

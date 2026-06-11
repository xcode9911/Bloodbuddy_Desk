import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_colors.dart';
import '../config/api_config.dart';
import '../widgets/auth_shell.dart';
import 'login_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _isOtpStage = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  String? _successMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleSendOtp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final email = _emailController.text.trim().toLowerCase();
      await ApiConfig.sendForgotPasswordOtp(email: email);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('resetEmail', email);

      setState(() {
        _isOtpStage = true;
        _successMessage = 'OTP sent to your email. Enter it below to reset.';
        _emailController.clear();
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleResetPassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final email = prefs.getString('resetEmail');

      if (email == null || email.isEmpty) {
        throw Exception('Email not found. Please restart the reset flow.');
      }

      await ApiConfig.resetPasswordWithOtp(
        email: email,
        code: _otpController.text.trim(),
        newPassword: _passwordController.text,
      );

      await prefs.remove('resetEmail');

      if (!mounted) return;

      setState(() {
        _successMessage = 'Password reset successful. Redirecting to login...';
      });

      await Future.delayed(const Duration(milliseconds: 1200));

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      branding: _isOtpStage
          ? AuthBrandingStyle.resetPassword
          : AuthBrandingStyle.forgotPassword,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthFormHeader(
              title: _isOtpStage ? 'Reset Password' : 'Forgot Password',
              subtitle: _isOtpStage
                  ? 'Enter the OTP from your email and choose a new password.'
                  : 'Enter your email and we\'ll send you a verification code.',
            ),
            if (_errorMessage != null) AuthErrorBanner(message: _errorMessage!),
            if (_successMessage != null) _SuccessBanner(message: _successMessage!),
            if (!_isOtpStage) ...[
              AuthTextField(
                label: 'Email',
                controller: _emailController,
                hintText: 'Enter your organization email',
                keyboardType: TextInputType.emailAddress,
                prefixIcon: Icons.mail_outline_rounded,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Email is required';
                  }
                  final emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
                  if (!emailRegex.hasMatch(value.trim())) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
              AuthPrimaryButton(
                label: 'Send OTP',
                isLoading: _isLoading,
                onPressed: _handleSendOtp,
              ),
            ] else ...[
              AuthTextField(
                label: 'OTP Code',
                controller: _otpController,
                hintText: 'Enter 5-digit OTP',
                keyboardType: TextInputType.number,
                maxLength: 5,
                prefixIcon: Icons.pin_outlined,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'OTP is required';
                  }
                  if (!RegExp(r'^\d{5}$').hasMatch(value.trim())) {
                    return 'OTP must be 5 digits';
                  }
                  return null;
                },
              ),
              AuthTextField(
                label: 'New Password',
                controller: _passwordController,
                hintText: 'Enter new password',
                obscureText: _obscurePassword,
                prefixIcon: Icons.lock_outline_rounded,
                suffixIcon: GestureDetector(
                  onTap: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                  child: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 20,
                    color: AppColors.textSecondary.withValues(alpha: 0.6),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Password is required';
                  }
                  if (value.length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
              ),
              AuthPrimaryButton(
                label: 'Reset Password',
                isLoading: _isLoading,
                onPressed: _handleResetPassword,
              ),
            ],
            const SizedBox(height: 24),
            AuthFooterLink(
              prefix: 'Remember your password? ',
              linkText: 'Sign in',
              onTap: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SuccessBanner extends StatelessWidget {
  const _SuccessBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.success.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            size: 18,
            color: AppColors.success,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.success,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

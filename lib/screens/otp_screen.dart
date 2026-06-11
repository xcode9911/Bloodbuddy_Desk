import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../constants/app_colors.dart';
import '../config/api_config.dart';
import '../widgets/auth_shell.dart';
import 'login_screen.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({
    super.key,
    required this.email,
    this.logoPath,
  });

  final String email;
  final String? logoPath;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _otpControllers = List.generate(5, (_) => TextEditingController());
  final _focusNodes = List.generate(5, (_) => FocusNode());

  bool _isVerifying = false;
  bool _isResending = false;
  String? _errorMessage;

  @override
  void dispose() {
    for (final controller in _otpControllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  String get _otpValue => _otpControllers.map((c) => c.text).join();

  void _onOtpChanged(String value, int index) {
    if (value.length > 1) {
      final digits = value.replaceAll(RegExp(r'\D'), '').split('');
      for (var i = 0; i < digits.length && index + i < 5; i++) {
        _otpControllers[index + i].text = digits[i];
      }
      final nextIndex = (index + digits.length).clamp(0, 4);
      _focusNodes[nextIndex].requestFocus();
    } else if (value.isNotEmpty && index < 4) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }

    if (_errorMessage != null) {
      setState(() => _errorMessage = null);
    }
  }

  String? _validateOtp() {
    if (_otpValue.isEmpty) return 'OTP is required';
    if (_otpValue.length != 5) return 'OTP must be 5 digits';
    if (!RegExp(r'^\d{5}$').hasMatch(_otpValue)) {
      return 'OTP must contain only numbers';
    }
    return null;
  }

  Future<void> _handleVerify() async {
    final otpError = _validateOtp();
    if (otpError != null) {
      setState(() => _errorMessage = otpError);
      return;
    }

    setState(() {
      _isVerifying = true;
      _errorMessage = null;
    });

    try {
      final data = await ApiConfig.verifyOtpCode(
        email: widget.email,
        code: _otpValue,
      );

      if (!mounted) return;

      var successMessage = 'Account verified successfully. Please sign in.';

      if (widget.logoPath != null) {
        final token = data['token'] as String?;
        final user = data['user'] as Map<String, dynamic>?;
        final userId = user?['userId'] ?? user?['id'];

        if (token != null && userId != null) {
          try {
            await ApiConfig.uploadOrganizationLogo(
              userId: userId.toString(),
              token: token,
              filePath: widget.logoPath!,
            );
            successMessage =
                'Account verified and logo uploaded. Please sign in.';
          } catch (_) {
            successMessage =
                'Account verified. Logo upload failed — you can add it later in profile.';
          }
        }
      }

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(successMessage),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _handleResend() async {
    setState(() {
      _isResending = true;
      _errorMessage = null;
    });

    try {
      await ApiConfig.resendOtpCode(email: widget.email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('OTP has been resent to your email'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      branding: AuthBrandingStyle.otp,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthFormHeader(
            title: 'Enter OTP',
            subtitle: widget.email.isNotEmpty
                ? 'We sent a 5-digit code to ${widget.email}'
                : 'Enter the verification code sent to your email.',
          ),
          if (_errorMessage != null) AuthErrorBanner(message: _errorMessage!),
          _OtpInputRow(
            controllers: _otpControllers,
            focusNodes: _focusNodes,
            onChanged: _onOtpChanged,
          ),
          const SizedBox(height: 28),
          AuthPrimaryButton(
            label: 'Verify OTP',
            isLoading: _isVerifying,
            onPressed: _handleVerify,
          ),
          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onTap: _isResending ? null : _handleResend,
              child: Text(
                _isResending ? 'Sending...' : 'Resend OTP',
                style: TextStyle(
                  fontSize: 14,
                  color: _isResending
                      ? AppColors.textSecondary.withValues(alpha: 0.5)
                      : AppColors.primary,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtpInputRow extends StatefulWidget {
  const _OtpInputRow({
    required this.controllers,
    required this.focusNodes,
    required this.onChanged,
  });

  final List<TextEditingController> controllers;
  final List<FocusNode> focusNodes;
  final void Function(String value, int index) onChanged;

  @override
  State<_OtpInputRow> createState() => _OtpInputRowState();
}

class _OtpInputRowState extends State<_OtpInputRow> {
  @override
  void initState() {
    super.initState();
    for (final node in widget.focusNodes) {
      node.addListener(_rebuild);
    }
    for (final controller in widget.controllers) {
      controller.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    for (final node in widget.focusNodes) {
      node.removeListener(_rebuild);
    }
    for (final controller in widget.controllers) {
      controller.removeListener(_rebuild);
    }
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(5, (index) {
        final isFocused = widget.focusNodes[index].hasFocus;
        final hasValue = widget.controllers[index].text.isNotEmpty;

        return Padding(
          padding: EdgeInsets.only(right: index < 4 ? 10 : 0),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAFA),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isFocused
                    ? AppColors.primary
                    : hasValue
                        ? AppColors.primary.withValues(alpha: 0.4)
                        : AppColors.textSecondary.withValues(alpha: 0.15),
                width: isFocused ? 1.5 : 1,
              ),
            ),
            child: TextFormField(
              controller: widget.controllers[index],
              focusNode: widget.focusNodes[index],
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              maxLength: 1,
              autofocus: index == 0,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                counterText: '',
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (value) => widget.onChanged(value, index),
            ),
          ),
        );
      }),
    );
  }
}

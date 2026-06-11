import 'dart:io';
import '../utils/image_upload.dart';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../config/api_config.dart';
import '../widgets/auth_shell.dart';
import '../widgets/location_picker_dialog.dart';
import 'login_screen.dart';
import 'otp_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _organizationNameController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _contactController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  String? _locationLabel;
  double? _latitude;
  double? _longitude;
  String? _logoPath;

  @override
  void dispose() {
    _organizationNameController.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _pickOrganizationLogo() async {
    final path = await ImageUploadHelper.pickImagePath();
    if (path != null && mounted) {
      setState(() => _logoPath = path);
    }
  }

  Future<void> _openLocationPicker() async {
    final result = await LocationPickerDialog.show(
      context,
      initialLatitude: _latitude,
      initialLongitude: _longitude,
      initialLabel: _locationLabel,
    );

    if (result != null && mounted) {
      setState(() {
        _locationLabel = result.label;
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
    }
  }

  String? _validatePhone(String? value, {required String fieldName}) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    if (!RegExp(r'^\d{10,15}$')
        .hasMatch(value.trim().replaceAll(RegExp(r'[-()\s]'), ''))) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  String? _validateLocation() {
    if (_locationLabel == null || _locationLabel!.trim().isEmpty) {
      return 'Location is required';
    }
    if (_latitude == null || _longitude == null) {
      return 'Pick a location on the map';
    }
    return null;
  }

  Future<void> _handleSignup() async {
    final locationError = _validateLocation();
    if (!_formKey.currentState!.validate() || locationError != null) {
      if (locationError != null) {
        setState(() => _errorMessage = locationError);
      }
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await ApiConfig.registerOrganization(
        fullName: _fullNameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        phone: _phoneController.text.trim(),
        organizationName: _organizationNameController.text.trim(),
        location: _locationLabel!.trim(),
        contact: _contactController.text.trim(),
        latitude: _latitude,
        longitude: _longitude,
      );

      if (!mounted) return;

      final email = _emailController.text.trim();
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OtpScreen(
            email: email,
            logoPath: _logoPath,
          ),
        ),
      );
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
      branding: AuthBrandingStyle.signup,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthFormHeader(
              title: 'Create Account',
              subtitle:
                  'Register your organization to access the BloodBuddy portal.',
            ),
            if (_errorMessage != null) AuthErrorBanner(message: _errorMessage!),
            AuthTextField(
              label: 'Organization Name',
              controller: _organizationNameController,
              hintText: 'Enter organization name',
              prefixIcon: Icons.business_outlined,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Organization name is required';
                }
                return null;
              },
            ),
            _OrganizationLogoPicker(
              logoPath: _logoPath,
              onPick: _pickOrganizationLogo,
              onRemove: () => setState(() => _logoPath = null),
            ),
            AuthTextField(
              label: 'Contact Person',
              controller: _fullNameController,
              hintText: 'Enter full name',
              prefixIcon: Icons.person_outline_rounded,
              validator: (value) {
                if (value == null || value.trim().length < 2) {
                  return 'Full name is required';
                }
                return null;
              },
            ),
            AuthTextField(
              label: 'Email',
              controller: _emailController,
              hintText: 'Enter organization email',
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
            AuthTextField(
              label: 'Password',
              controller: _passwordController,
              hintText: 'Create a password',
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
            AuthTextField(
              label: 'Phone Number',
              controller: _phoneController,
              hintText: 'Enter your phone number',
              keyboardType: TextInputType.phone,
              prefixIcon: Icons.phone_outlined,
              validator: (value) => _validatePhone(value, fieldName: 'Phone number'),
            ),
            _LocationPickerField(
              label: _locationLabel,
              latitude: _latitude,
              longitude: _longitude,
              onTap: _openLocationPicker,
            ),
            AuthTextField(
              label: 'Organization Contact',
              controller: _contactController,
              hintText: 'Enter organization contact number',
              keyboardType: TextInputType.phone,
              prefixIcon: Icons.contact_phone_outlined,
              validator: (value) =>
                  _validatePhone(value, fieldName: 'Contact number'),
            ),
            AuthPrimaryButton(
              label: 'Register Now',
              isLoading: _isLoading,
              onPressed: _handleSignup,
            ),
            const SizedBox(height: 24),
            AuthFooterLink(
              prefix: 'Already registered? ',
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

class _OrganizationLogoPicker extends StatelessWidget {
  const _OrganizationLogoPicker({
    required this.logoPath,
    required this.onPick,
    required this.onRemove,
  });

  final String? logoPath;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Organization Logo',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Optional — shown on your organization profile',
          style: TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary.withValues(alpha: 0.8),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            GestureDetector(
              onTap: onPick,
              child: Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAFA),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.textSecondary.withValues(alpha: 0.2),
                  ),
                  image: logoPath != null
                      ? DecorationImage(
                          image: FileImage(File(logoPath!)),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: logoPath == null
                    ? Icon(
                        Icons.add_a_photo_outlined,
                        color: AppColors.textSecondary.withValues(alpha: 0.5),
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  OutlinedButton.icon(
                    onPressed: onPick,
                    icon: const Icon(Icons.upload_rounded, size: 18),
                    label: Text(logoPath == null ? 'Upload Logo' : 'Change Logo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      side: BorderSide(
                        color: AppColors.primary.withValues(alpha: 0.4),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  if (logoPath != null) ...[
                    const SizedBox(height: 6),
                    GestureDetector(
                      onTap: onRemove,
                      child: const Text(
                        'Remove',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.error,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _LocationPickerField extends StatelessWidget {
  const _LocationPickerField({
    required this.label,
    required this.latitude,
    required this.longitude,
    required this.onTap,
  });

  final String? label;
  final double? latitude;
  final double? longitude;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasLocation = label != null && latitude != null && longitude != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Location',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.textSecondary.withValues(alpha: 0.15),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 20,
                    color: AppColors.textSecondary.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label ?? 'Tap to pick organization location on map',
                      style: TextStyle(
                        fontSize: 14,
                        color: hasLocation
                            ? AppColors.textPrimary
                            : AppColors.textHint,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Icons.map_outlined,
                    size: 20,
                    color: AppColors.primary.withValues(alpha: 0.8),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (hasLocation) ...[
          const SizedBox(height: 6),
          Text(
            'Lat ${latitude!.toStringAsFixed(6)} · Lng ${longitude!.toStringAsFixed(6)}',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary.withValues(alpha: 0.8),
            ),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }
}

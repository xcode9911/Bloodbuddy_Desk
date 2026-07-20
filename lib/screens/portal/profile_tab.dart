import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../utils/image_upload.dart';
import '../../utils/image_url.dart';
import '../../widgets/location_picker_dialog.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key, required this.userId});

  final String userId;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  bool _loading = true;
  Map<String, dynamic> _profile = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final userId = widget.userId.isNotEmpty
        ? widget.userId
        : await ApiConfig.currentUserId();
    if (userId.isEmpty) return;
    setState(() => _loading = true);
    try {
      final profile = await ApiConfig.getProfile(userId);
      if (mounted) setState(() => _profile = profile);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _showEditDialog() async {
    final resolvedUserId = widget.userId.isNotEmpty
        ? widget.userId
        : await ApiConfig.currentUserId();
    if (resolvedUserId.isEmpty) return;

    final org = _profile['organization'] as Map<String, dynamic>? ?? {};
    final nameController = TextEditingController(
      text: org['organizationName']?.toString() ??
          _profile['fullName']?.toString() ??
          '',
    );
    final phoneController = TextEditingController(
      text: _profile['phone']?.toString() ?? '',
    );
    final contactController = TextEditingController(
      text: org['contact']?.toString() ?? '',
    );
    final locationController = TextEditingController(
      text: org['location']?.toString() ?? '',
    );
    var latitude = double.tryParse('${org['latitude'] ?? ''}');
    var longitude = double.tryParse('${org['longitude'] ?? ''}');
    String? logoPath;
    var saving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Organization Profile'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Organization Name',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneController,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: contactController,
                    decoration: const InputDecoration(
                      labelText: 'Organization Contact',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: locationController,
                    readOnly: true,
                    onTap: () async {
                      final result = await LocationPickerDialog.show(
                        context,
                        initialLatitude: latitude,
                        initialLongitude: longitude,
                        initialLabel: locationController.text.isEmpty
                            ? null
                            : locationController.text,
                      );
                      if (result == null) return;
                      setDialogState(() {
                        latitude = result.latitude;
                        longitude = result.longitude;
                        locationController.text = result.label;
                      });
                    },
                    decoration: const InputDecoration(
                      labelText: 'Location',
                      suffixIcon: Icon(Icons.map_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final path = await ImageUploadHelper.pickImagePath();
                      if (path == null) return;
                      setDialogState(() => logoPath = path);
                    },
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text(
                      logoPath == null ? 'Change Logo' : 'Logo selected',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving
                  ? null
                  : () async {
                      setDialogState(() => saving = true);
                      try {
                        await ApiConfig.updateOrganizationProfile(
                          userId: resolvedUserId,
                          fullName: nameController.text.trim(),
                          phone: phoneController.text.trim(),
                          organizationName: nameController.text.trim(),
                          location: locationController.text.trim(),
                          contact: contactController.text.trim(),
                          latitude: latitude,
                          longitude: longitude,
                          logoPath: logoPath,
                        );
                        final prefs = await SharedPreferences.getInstance();
                        final userDataStr = prefs.getString('userData');
                        if (userDataStr != null) {
                          final userData =
                              jsonDecode(userDataStr) as Map<String, dynamic>;
                          userData['organizationName'] =
                              nameController.text.trim();
                          userData['fullName'] = nameController.text.trim();
                          await prefs.setString(
                            'userData',
                            jsonEncode(userData),
                          );
                        }
                        if (context.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                e.toString().replaceFirst('Exception: ', ''),
                              ),
                            ),
                          );
                        }
                      } finally {
                        if (context.mounted) {
                          setDialogState(() => saving = false);
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
              child: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );

    if (saved == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    final org = _profile['organization'] as Map<String, dynamic>? ?? {};
    final imageUrl = resolveImageUrl(
      _profile['profileImage']?.toString() ??
          _profile['ProfileImage']?.toString(),
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.background),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 600;
                
                final leftColumn = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 54,
                      backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                      backgroundImage:
                          imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
                      child: imageUrl.isEmpty
                          ? const Icon(Icons.business, color: AppColors.primary, size: 48)
                          : null,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      org['organizationName']?.toString() ??
                          _profile['fullName']?.toString() ??
                          'Organization',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Blood Bank',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: _showEditDialog,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit Profile'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                );
                
                final rightColumn = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _InfoRow(label: 'Email', value: '${_profile['email'] ?? '-'}'),
                    _InfoRow(label: 'Phone', value: '${_profile['phone'] ?? '-'}'),
                    _InfoRow(label: 'Location', value: '${org['location'] ?? '-'}'),
                    _InfoRow(label: 'Contact', value: '${org['contact'] ?? '-'}'),
                    if (org['latitude'] != null && org['longitude'] != null)
                      _InfoRow(
                        label: 'Coordinates',
                        value: '${org['latitude']}, ${org['longitude']}',
                      ),
                  ],
                );
                
                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 240,
                        child: leftColumn,
                      ),
                      const SizedBox(width: 40),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: rightColumn,
                        ),
                      ),
                    ],
                  );
                } else {
                  return Column(
                    children: [
                      leftColumn,
                      const SizedBox(height: 32),
                      const Divider(height: 1, color: AppColors.background),
                      const SizedBox(height: 24),
                      rightColumn,
                    ],
                  );
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.textSecondary.withValues(alpha: 0.9),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

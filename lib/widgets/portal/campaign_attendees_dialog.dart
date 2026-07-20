import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import 'portal_ui.dart';

class CampaignAttendeesDialog extends StatefulWidget {
  const CampaignAttendeesDialog({
    super.key,
    required this.campaignId,
    required this.title,
  });

  final String campaignId;
  final String title;

  static Future<void> show(BuildContext context, {
    required String campaignId,
    required String title,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => CampaignAttendeesDialog(campaignId: campaignId, title: title),
    );
  }

  @override
  State<CampaignAttendeesDialog> createState() => _CampaignAttendeesDialogState();
}

class _CampaignAttendeesDialogState extends State<CampaignAttendeesDialog> {
  List<Map<String, dynamic>> _attendees = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final data = await ApiConfig.getCampaignAttendees(widget.campaignId);
      if (mounted) setState(() => _attendees = data);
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.cardBackground,
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.people_rounded, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Campaign Attendees',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                Text(
                  widget.title,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary.withValues(alpha: 0.8),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: _loading
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : _attendees.isEmpty
                ? const PortalEmptyState(
                    icon: Icons.people_outline,
                    title: 'No attendees yet',
                    subtitle: 'Attendees will appear once donors participate',
                  )
                : ListView.separated(
                    itemCount: _attendees.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final a = _attendees[index];
                      final name = a['donorName']?.toString() ??
                          a['fullName']?.toString() ??
                          a['name']?.toString() ??
                          'Donor ${index + 1}';
                      final blood = a['bloodType']?.toString() ?? '';
                      final units = a['units']?.toString() ?? '';
                      final phone = a['phone']?.toString() ?? '';
                      final email = a['email']?.toString() ?? '';
                      final donatedAt = a['donatedAt']?.toString() ?? a['createdAt']?.toString() ?? '';

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            PortalAvatar(label: name),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      if (blood.isNotEmpty) ...[
                                        Icon(Icons.bloodtype_outlined, size: 13,
                                            color: AppColors.primary.withValues(alpha: 0.7)),
                                        const SizedBox(width: 3),
                                        Text(blood,
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textSecondary.withValues(alpha: 0.9))),
                                        const SizedBox(width: 12),
                                      ],
                                      if (units.isNotEmpty) ...[
                                        Icon(Icons.science_outlined, size: 13,
                                            color: AppColors.textSecondary.withValues(alpha: 0.7)),
                                        const SizedBox(width: 3),
                                        Text('$units units',
                                            style: TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textSecondary.withValues(alpha: 0.9))),
                                      ],
                                    ],
                                  ),
                                  if (phone.isNotEmpty || email.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Text(
                                        [phone, email].where((s) => s.isNotEmpty).join(' · '),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary.withValues(alpha: 0.7),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (donatedAt.isNotEmpty)
                              Text(
                                donatedAt.length >= 10 ? donatedAt.substring(0, 10) : donatedAt,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary.withValues(alpha: 0.7),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

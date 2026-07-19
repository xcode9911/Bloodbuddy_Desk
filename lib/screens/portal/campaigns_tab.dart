import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../utils/image_url.dart';
import '../../widgets/portal/create_campaign_dialog.dart';
import '../../widgets/portal/portal_ui.dart';

class CampaignsTab extends StatefulWidget {
  const CampaignsTab({super.key});

  @override
  State<CampaignsTab> createState() => _CampaignsTabState();
}

class _CampaignsTabState extends State<CampaignsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _campaigns = [];
  List<Map<String, dynamic>> _invitations = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final campaigns = await ApiConfig.getMyCampaigns();
      final invitations = await ApiConfig.getCampaignInvitations();
      if (mounted) {
        setState(() {
          _campaigns = campaigns;
          _invitations = invitations;
        });
      }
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

  Future<void> _respondInvitation(String id, bool accept) async {
    try {
      await ApiConfig.respondInvitation(id, accept);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _showKpi(
    String campaignId,
    String title,
    Map<String, dynamic> campaign,
  ) async {
    try {
      final report = await ApiConfig.getCampaignReport(campaignId);
      if (!mounted) return;
      final attendees =
          int.tryParse('${report['totalAttendees'] ?? 0}') ?? 0;
      final units = int.tryParse('${report['totalUnits'] ?? 0}') ?? 0;
      final targetAttendees =
          int.tryParse('${campaign['targetAttendees'] ?? 0}') ?? 0;
      final targetUnits =
          int.tryParse('${campaign['targetUnits'] ?? 0}') ?? 0;
      final donorPct = targetAttendees > 0
          ? (attendees / targetAttendees * 100).clamp(0, 100)
          : 0.0;
      final unitPct = targetUnits > 0
          ? (units / targetUnits * 100).clamp(0, 100)
          : 0.0;

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: Text('KPI — $title'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _KpiRow(label: 'Attendees', value: '$attendees'),
                _KpiRow(label: 'Units Collected', value: '$units'),
                const SizedBox(height: 12),
                _KpiProgress(label: 'Donor Goal', percent: donorPct.toDouble()),
                const SizedBox(height: 8),
                _KpiProgress(label: 'Unit Goal', percent: unitPct.toDouble()),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    final now = DateTime.now();
    final current = _campaigns.where((c) {
      final end = DateTime.tryParse('${c['endDate'] ?? ''}');
      return end != null && !end.isBefore(now);
    }).toList();
    final previous = _campaigns.where((c) {
      final end = DateTime.tryParse('${c['endDate'] ?? ''}');
      return end == null || end.isBefore(now);
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(28),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Campaigns',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  final created = await CreateCampaignDialog.show(context);
                  if (created == true) await _load();
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Create Campaign'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_invitations.isNotEmpty) ...[
            const Text(
              'Collaboration Invitations',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            ..._invitations.map((inv) {
              final id = '${inv['invitationId'] ?? inv['id']}';
              final title = inv['campaign']?['title'] ?? 'Campaign';
              return PortalCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(title,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    OutlinedButton(
                      onPressed: () => _respondInvitation(id, false),
                      style: portalOutlinedButtonStyle(),
                      child: const Text('Decline'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => _respondInvitation(id, true),
                      style: portalPrimaryButtonStyle(),
                      child: const Text('Accept'),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 24),
          ],
          _CampaignSection(
            title: 'Current Campaigns',
            campaigns: current,
            onKpi: _showKpi,
          ),
          const SizedBox(height: 24),
          _CampaignSection(
            title: 'Previous Campaigns',
            campaigns: previous,
            onKpi: _showKpi,
          ),
        ],
      ),
    );
  }
}

class _KpiRow extends StatelessWidget {
  const _KpiRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(color: AppColors.textSecondary)),
          Text(value,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        ],
      ),
    );
  }
}

class _KpiProgress extends StatelessWidget {
  const _KpiProgress({required this.label, required this.percent});
  final String label;
  final double percent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label — ${percent.toStringAsFixed(1)}%',
            style: const TextStyle(
                fontSize: 13, color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: percent / 100,
            backgroundColor: AppColors.primary.withValues(alpha: 0.1),
            color: AppColors.primary,
            minHeight: 8,
          ),
        ),
      ],
    );
  }
}

class _CampaignSection extends StatelessWidget {
  const _CampaignSection({
    required this.title,
    required this.campaigns,
    required this.onKpi,
  });

  final String title;
  final List<Map<String, dynamic>> campaigns;
  final Future<void> Function(
    String id,
    String title,
    Map<String, dynamic> campaign,
  ) onKpi;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        if (campaigns.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text('No campaigns',
                  style: TextStyle(color: AppColors.textSecondary)),
            ),
          )
        else
          ...campaigns.map((c) {
            final id = '${c['id'] ?? c['campaignId']}';
            final poster = resolveImageUrl(
              c['posterUrl']?.toString() ?? c['poster']?.toString(),
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PortalCard(
                child: Row(
                  children: [
                    if (poster.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          poster,
                          width: 64,
                          height: 64,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _placeholderIcon(),
                        ),
                      )
                    else
                      _placeholderIcon(),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c['title']?.toString() ?? 'Campaign',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 4),
                          if (c['location']?.toString() != null &&
                              c['location'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: Row(
                                children: [
                                  Icon(Icons.location_on_outlined,
                                      size: 13,
                                      color: AppColors.textSecondary
                                          .withValues(alpha: 0.7)),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      c['location'].toString(),
                                      style: const TextStyle(fontSize: 12),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Text(
                            _formatDateRange(
                                c['startDate']?.toString(),
                                c['endDate']?.toString()),
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary
                                  .withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () =>
                          onKpi(id, c['title']?.toString() ?? 'Campaign', c),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: BorderSide(
                            color: AppColors.primary.withValues(alpha: 0.4)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text('KPI', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _placeholderIcon() {
    return Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(Icons.campaign_outlined,
          color: AppColors.primary.withValues(alpha: 0.5)),
    );
  }

  String _formatDateRange(String? start, String? end) {
    final s = start != null && start.length >= 10 ? start.substring(0, 10) : '?';
    final e = end != null && end.length >= 10 ? end.substring(0, 10) : '?';
    return '$s → $e';
  }
}

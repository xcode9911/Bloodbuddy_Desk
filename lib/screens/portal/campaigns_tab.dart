import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../utils/image_url.dart';
import '../../widgets/portal/create_campaign_dialog.dart';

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
                _KpiProgress(
                  label: 'Donor Goal',
                  percent: donorPct.toDouble(),
                ),
                const SizedBox(height: 8),
                _KpiProgress(
                  label: 'Unit Goal',
                  percent: unitPct.toDouble(),
                ),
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
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: () async {
                final created = await CreateCampaignDialog.show(context);
                if (created == true) await _load();
              },
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Create Campaign'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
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
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEEEEEE)),
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(title)),
                    TextButton(
                      onPressed: () => _respondInvitation(id, false),
                      child: const Text('Decline'),
                    ),
                    ElevatedButton(
                      onPressed: () => _respondInvitation(id, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                      ),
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
          Text(label),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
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
        Text('$label — ${percent.toStringAsFixed(1)}%'),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: percent / 100,
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          color: AppColors.primary,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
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
          const Text('No campaigns', style: TextStyle(color: AppColors.textSecondary))
        else
          ...campaigns.map((c) {
            final id = '${c['id'] ?? c['campaignId']}';
            final poster = resolveImageUrl(
              c['posterUrl']?.toString() ?? c['poster']?.toString(),
            );
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFEEEEEE)),
              ),
              child: Row(
                children: [
                  if (poster.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        poster,
                        width: 72,
                        height: 72,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox(
                          width: 72,
                          height: 72,
                          child: Icon(Icons.image_not_supported_outlined),
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.campaign_outlined),
                    ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c['title']?.toString() ?? 'Campaign',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          c['location']?.toString() ?? '',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          '${c['startDate'] ?? ''} → ${c['endDate'] ?? ''}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    onPressed: () => onKpi(
                      id,
                      c['title']?.toString() ?? 'Campaign',
                      c,
                    ),
                    child: const Text('KPI'),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

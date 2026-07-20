import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../services/socket_service.dart';
import '../../utils/image_url.dart';
import '../../widgets/portal/create_campaign_dialog.dart';
import '../../widgets/portal/campaign_qr_dialog.dart';
import '../../widgets/portal/campaign_attendees_dialog.dart';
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
  StreamSubscription<SocketEvent>? _socketSub;
  String _periodType = 'Monthly';
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _load();
    _socketSub = SocketService.instance.events.listen((event) {
      if (event.name == 'newCampaign') {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    super.dispose();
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

  Future<void> _showQr(String campaignId, String title) async {
    try {
      await CampaignQrDialog.show(context, campaignId: campaignId, title: title);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _showAttendees(String campaignId, String title) async {
    try {
      await CampaignAttendeesDialog.show(context, campaignId: campaignId, title: title);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  String _monthName(int m) {
    const names = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return names[m - 1];
  }

  List<Map<String, dynamic>> get _filteredCampaigns {
    return _campaigns.where((c) {
      final dateStr = c['startDate']?.toString();
      if (dateStr == null) return false;
      final dt = DateTime.tryParse(dateStr);
      if (dt == null) return false;
      if (_periodType == 'Monthly') {
        return dt.month == _selectedMonth && dt.year == _selectedYear;
      } else {
        return dt.year == _selectedYear;
      }
    }).toList();
  }

  Widget _buildAnalyticsCard() {
    final filtered = _filteredCampaigns;
    final now = DateTime.now();
    final total = filtered.length;
    final live = filtered.where((c) {
      final end = DateTime.tryParse('${c['endDate'] ?? ''}');
      return end != null && !end.isBefore(now);
    }).length;
    final ended = filtered.where((c) {
      final end = DateTime.tryParse('${c['endDate'] ?? ''}');
      return end == null || end.isBefore(now);
    }).length;

    final livePct = total > 0 ? (live / total * 100) : 0.0;
    final endedPct = total > 0 ? (ended / total * 100) : 0.0;

    final List<PieChartSectionData> chartSections = total == 0
        ? [
            PieChartSectionData(
              value: 1,
              color: AppColors.primary.withValues(alpha: 0.15),
              radius: 10,
              showTitle: false,
            ),
          ]
        : [
            if (live > 0)
              PieChartSectionData(
                value: live.toDouble(),
                color: AppColors.success,
                radius: 12,
                showTitle: false,
              ),
            if (ended > 0)
              PieChartSectionData(
                value: ended.toDouble(),
                color: AppColors.textSecondary,
                radius: 11,
                showTitle: false,
              ),
          ];

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.30),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.analytics_rounded, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Campaign Analytics',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Campaign stats for the selected period',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: DropdownButtonFormField<String>(
              initialValue: _periodType,
              decoration: const InputDecoration(
                labelText: 'Period',
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: ['Monthly', 'Yearly']
                  .map((t) => DropdownMenuItem(value: t, child: Text(t, style: const TextStyle(fontSize: 13))))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _periodType = v);
              },
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (_periodType == 'Monthly') ...[
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _selectedMonth,
                    decoration: const InputDecoration(
                      labelText: 'Month',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: List.generate(12, (i) => i + 1)
                        .map((m) => DropdownMenuItem(
                            value: m,
                            child: Text(_monthName(m),
                                style: const TextStyle(fontSize: 13),
                                overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedMonth = v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _selectedYear,
                  decoration: const InputDecoration(
                    labelText: 'Year',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [2025, 2026, 2027]
                      .map((y) => DropdownMenuItem(
                          value: y, child: Text('$y', style: const TextStyle(fontSize: 13))))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedYear = v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 70,
                    sections: chartSections,
                    startDegreeOffset: -90,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$total',
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      total == 1 ? 'Campaign' : 'Campaigns',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary.withValues(alpha: 0.8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          _CampaignAnalyticsLegendItem(
            color: AppColors.success,
            label: 'Live',
            count: live,
            percent: livePct,
          ),
          const Divider(height: 20),
          _CampaignAnalyticsLegendItem(
            color: AppColors.textSecondary,
            label: 'Ended',
            count: ended,
            percent: endedPct,
          ),
        ],
      ),
    );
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final useSplitLayout = constraints.maxWidth >= 1050;

        final analyticsCard = _buildAnalyticsCard();
        final campaignList = ListView(
          padding: EdgeInsets.zero,
          children: [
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
              onViewQr: _showQr,
              onViewAttendees: _showAttendees,
            ),
            const SizedBox(height: 24),
            _CampaignSection(
              title: 'Previous Campaigns',
              campaigns: previous,
              onKpi: _showKpi,
              onViewQr: _showQr,
              onViewAttendees: _showAttendees,
            ),
          ],
        );

        return Padding(
          padding: const EdgeInsets.all(28),
          child: useSplitLayout
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Campaigns',
                                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                                ),
                              ),
                              ElevatedButton(
                                onPressed: () async {
                                  final created = await CreateCampaignDialog.show(context);
                                  if (created == true) await _load();
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  padding: const EdgeInsets.all(10),
                                  minimumSize: const Size(38, 38),
                                ),
                                child: const Icon(Icons.add_rounded, size: 20),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Expanded(child: campaignList),
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    SizedBox(
                      width: 320,
                      child: analyticsCard,
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Campaigns',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () async {
                            final created = await CreateCampaignDialog.show(context);
                            if (created == true) await _load();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.all(10),
                            minimumSize: const Size(38, 38),
                          ),
                          child: const Icon(Icons.add_rounded, size: 20),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    analyticsCard,
                    const SizedBox(height: 20),
                    Expanded(child: campaignList),
                  ],
                ),
        );
      },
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
    required this.onViewQr,
    required this.onViewAttendees,
  });

  final String title;
  final List<Map<String, dynamic>> campaigns;
  final Future<void> Function(
    String id,
    String title,
    Map<String, dynamic> campaign,
  ) onKpi;
  final Future<void> Function(String id, String title) onViewQr;
  final Future<void> Function(String id, String title) onViewAttendees;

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
              padding: const EdgeInsets.only(bottom: 16),
              child: PortalCard(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                      child: poster.isNotEmpty
                          ? Image.network(
                              poster,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _bannerPlaceholder(c),
                            )
                          : _bannerPlaceholder(c),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c['title']?.toString() ?? 'Campaign',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                          const SizedBox(height: 8),
                          if (c['location']?.toString() != null &&
                              c['location'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Icon(Icons.location_on_outlined,
                                      size: 14,
                                      color: AppColors.textSecondary
                                          .withValues(alpha: 0.7)),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      c['location'].toString(),
                                      style: const TextStyle(fontSize: 13),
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
                              fontSize: 12,
                              color: AppColors.textSecondary
                                  .withValues(alpha: 0.8),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              _StatPill(
                                label: 'Target',
                                value: '${c['targetAttendees'] ?? 0}',
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 8),
                              _StatPill(
                                label: 'Units',
                                value: '${c['targetUnits'] ?? 0}',
                                color: const Color(0xFF7C3AED),
                              ),
                              const Spacer(),
                              OutlinedButton.icon(
                                onPressed: () => onViewQr(id, c['title']?.toString() ?? 'Campaign'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF7C3AED),
                                  side: BorderSide(color: const Color(0xFF7C3AED).withValues(alpha: 0.4)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                icon: const Icon(Icons.qr_code_rounded, size: 14),
                                label: const Text('QR', style: TextStyle(fontSize: 12)),
                              ),
                              const SizedBox(width: 6),
                              OutlinedButton.icon(
                                onPressed: () => onViewAttendees(id, c['title']?.toString() ?? 'Campaign'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.success,
                                  side: BorderSide(color: AppColors.success.withValues(alpha: 0.4)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                ),
                                icon: const Icon(Icons.people_rounded, size: 14),
                                label: const Text('Attendees', style: TextStyle(fontSize: 12)),
                              ),
                              const SizedBox(width: 6),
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
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _bannerPlaceholder(Map<String, dynamic> c) {
    return Container(
      height: 180,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.15),
            AppColors.primaryDark.withValues(alpha: 0.08),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.campaign_outlined,
          size: 48,
          color: AppColors.primary.withValues(alpha: 0.4),
        ),
      ),
    );
  }

  String _formatDateRange(String? start, String? end) {
    final s = start != null && start.length >= 10 ? start.substring(0, 10) : '?';
    final e = end != null && end.length >= 10 ? end.substring(0, 10) : '?';
    return '$s → $e';
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.9)),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CampaignAnalyticsLegendItem extends StatelessWidget {
  const _CampaignAnalyticsLegendItem({
    required this.color,
    required this.label,
    required this.count,
    required this.percent,
  });

  final Color color;
  final String label;
  final int count;
  final double percent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimary,
          ),
        ),
        const Spacer(),
        Text(
          '$count (${percent.toStringAsFixed(0)}%)',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary.withValues(alpha: 0.9),
          ),
        ),
      ],
    );
  }
}

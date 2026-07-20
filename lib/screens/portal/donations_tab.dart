import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../services/socket_service.dart';
import '../../widgets/portal/portal_ui.dart';

class DonationsTab extends StatefulWidget {
  const DonationsTab({super.key});

  @override
  State<DonationsTab> createState() => _DonationsTabState();
}

class _DonationsTabState extends State<DonationsTab>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _loading = true;
  List<Map<String, dynamic>> _requests = [];
  List<Map<String, dynamic>> _confirmed = [];
  StreamSubscription<SocketEvent>? _socketSub;

  String _periodType = 'Monthly';
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
    _socketSub = SocketService.instance.events.listen((event) {
      if (event.name == 'newDonationOffer' || event.name == 'donationStatusUpdated') {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _socketSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    var requests = <Map<String, dynamic>>[];
    var confirmed = <Map<String, dynamic>>[];

    try {
      requests = await ApiConfig.getDonationRequests();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Requests: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
          ),
        );
      }
    }

    try {
      confirmed = await ApiConfig.getConfirmedDonations();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Confirmed: ${e.toString().replaceFirst('Exception: ', '')}',
            ),
          ),
        );
      }
    }

    if (mounted) {
      setState(() {
        _requests = requests;
        _confirmed = confirmed;
        _loading = false;
      });
    }
  }

  Future<void> _updateStatus(
    Map<String, dynamic> item,
    String status,
  ) async {
    final offerId = int.tryParse(
      '${item['offerId'] ?? item['OfferId'] ?? item['id'] ?? item['DonationOfferId']}',
    );
    if (offerId == null) return;

    String? donationDate;
    if (status == 'accepted') {
      final picked = await showDatePicker(
        context: context,
        initialDate: DateTime.now().add(const Duration(days: 1)),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 365)),
      );
      if (picked == null) return;
      donationDate = picked.toIso8601String();
    }

    try {
      await ApiConfig.updateDonationStatus(
        offerId,
        status: status,
        donationDate: donationDate,
      );
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _allDonations {
    final all = <Map<String, dynamic>>[];
    for (final r in _requests) {
      all.add({...r, 'status': r['status'] ?? 'pending'});
    }
    for (final c in _confirmed) {
      all.add({...c, 'status': c['status'] ?? 'confirmed'});
    }
    return all;
  }

  String _monthName(int m) {
    const names = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return names[m - 1];
  }

  List<Map<String, dynamic>> get _filteredDonations {
    return _allDonations.where((d) {
      final dateStr = d['createdAt']?.toString();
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
    final filtered = _filteredDonations;
    final total = filtered.length;
    final pending = filtered.where((d) {
      final s = (d['status'] ?? '').toString().toLowerCase();
      return s == 'pending';
    }).length;
    final accepted = filtered.where((d) {
      final s = (d['status'] ?? '').toString().toLowerCase();
      return s == 'accepted' || s == 'confirmed';
    }).length;
    final rejected = filtered.where((d) {
      final s = (d['status'] ?? '').toString().toLowerCase();
      return s == 'rejected';
    }).length;

    final penPct = total > 0 ? (pending / total * 100) : 0.0;
    final accPct = total > 0 ? (accepted / total * 100) : 0.0;
    final rejPct = total > 0 ? (rejected / total * 100) : 0.0;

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
            if (pending > 0)
              PieChartSectionData(
                value: pending.toDouble(),
                color: const Color(0xFFF59E0B),
                radius: 12,
                showTitle: false,
              ),
            if (accepted > 0)
              PieChartSectionData(
                value: accepted.toDouble(),
                color: AppColors.success,
                radius: 11,
                showTitle: false,
              ),
            if (rejected > 0)
              PieChartSectionData(
                value: rejected.toDouble(),
                color: AppColors.error,
                radius: 10,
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
                      'Donation Analytics',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Donation stats for the selected period',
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
                      total == 1 ? 'Donation' : 'Donations',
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
          _DonationAnalyticsLegendItem(
            color: const Color(0xFFF59E0B),
            label: 'Pending',
            count: pending,
            percent: penPct,
          ),
          const Divider(height: 20),
          _DonationAnalyticsLegendItem(
            color: AppColors.success,
            label: 'Accepted',
            count: accepted,
            percent: accPct,
          ),
          const Divider(height: 20),
          _DonationAnalyticsLegendItem(
            color: AppColors.error,
            label: 'Rejected',
            count: rejected,
            percent: rejPct,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useSplitLayout = constraints.maxWidth >= 1050;

        final tabBar = PortalCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: TabBar(
                  controller: _tabs,
                  labelColor: AppColors.primary,
                  unselectedLabelColor: AppColors.textSecondary,
                  indicatorColor: AppColors.primary,
                  indicatorSize: TabBarIndicatorSize.label,
                  tabs: [
                    Tab(text: 'Requests (${_requests.length})'),
                    Tab(text: 'Confirmed (${_confirmed.length})'),
                  ],
                ),
              ),
            ],
          ),
        );

        final listContent = _loading
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : TabBarView(
                controller: _tabs,
                children: [
                  _DonationList(
                    items: _requests,
                    onAccept: (i) => _updateStatus(i, 'accepted'),
                    onReject: (i) => _updateStatus(i, 'rejected'),
                    showActions: true,
                    emptyTitle: 'No pending donation requests',
                  ),
                  _DonationList(
                    items: _confirmed,
                    showActions: false,
                    emptyTitle: 'No confirmed donations yet',
                  ),
                ],
              );

        final analyticsCard = _buildAnalyticsCard();

        if (useSplitLayout) {
          return Padding(
            padding: const EdgeInsets.all(28),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      tabBar,
                      const SizedBox(height: 20),
                      Expanded(child: listContent),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                SizedBox(
                  width: 320,
                  child: analyticsCard,
                ),
              ],
            ),
          );
        } else {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                tabBar,
                const SizedBox(height: 20),
                analyticsCard,
                const SizedBox(height: 20),
                SizedBox(
                  height: 500,
                  child: listContent,
                ),
              ],
            ),
          );
        }
      },
    );
  }
}

class _DonationList extends StatelessWidget {
  const _DonationList({
    required this.items,
    this.showActions = false,
    this.onAccept,
    this.onReject,
    required this.emptyTitle,
  });

  final List<Map<String, dynamic>> items;
  final bool showActions;
  final void Function(Map<String, dynamic>)? onAccept;
  final void Function(Map<String, dynamic>)? onReject;
  final String emptyTitle;

  Widget _buildCard(BuildContext context, Map<String, dynamic> item) {
    final name = item['donorName'] ??
        item['fullName'] ??
        item['donor']?['fullName'] ??
        'Donor';
    final blood =
        item['bloodType']?.toString() ?? item['donor']?['bloodType'] ?? '-';
    final phone = item['phone'] ?? item['donor']?['phone'] ?? '';
    final status = (item['status'] ?? 'pending').toString();
    final color = bloodTypeColor(blood);

    return PortalCard(
      accentColor: color,
      child: Row(
        children: [
          PortalAvatar(label: name, color: color),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    PortalStatusBadge(status: status),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Blood type: $blood',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary.withValues(alpha: 0.9),
                  ),
                ),
                if (phone.toString().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    phone.toString(),
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (showActions) ...[
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: () => onReject?.call(item),
              style: portalOutlinedButtonStyle(),
              child: const Text('Reject'),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () => onAccept?.call(item),
              style: portalPrimaryButtonStyle(),
              child: const Text('Accept'),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return PortalEmptyState(
        icon: Icons.bloodtype_outlined,
        title: emptyTitle,
        subtitle: 'Donation activity will show up here',
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 850;
        
        if (isWide) {
          return GridView.builder(
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 650,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 3.2,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) => _buildCard(context, items[index]),
          );
        } else {
          return ListView.separated(
            padding: EdgeInsets.zero,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _buildCard(context, items[index]),
          );
        }
      },
    );
  }
}

class _DonationAnalyticsLegendItem extends StatelessWidget {
  const _DonationAnalyticsLegendItem({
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

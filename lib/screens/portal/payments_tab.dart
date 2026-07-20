import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../services/socket_service.dart';
import '../../widgets/portal/portal_ui.dart';

class PaymentsTab extends StatefulWidget {
  const PaymentsTab({super.key});

  @override
  State<PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<PaymentsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _payments = [];
  StreamSubscription<SocketEvent>? _socketSub;

  // Pagination
  int _currentPage = 0;
  static const int _itemsPerPage = 7;

  List<Map<String, dynamic>> get _paginatedPayments {
    final start = _currentPage * _itemsPerPage;
    if (start >= _payments.length) return [];
    final end = (start + _itemsPerPage).clamp(0, _payments.length);
    return _payments.sublist(start, end);
  }

  int get _totalPages => (_payments.length / _itemsPerPage).ceil().clamp(1, 999);

  String _periodType = 'Monthly';
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _load();
    _socketSub = SocketService.instance.events.listen(_onSocketEvent);
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    super.dispose();
  }

  void _onSocketEvent(SocketEvent event) {
    if (event.name == 'paymentReceived') {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await ApiConfig.getPaymentHistory();
      if (mounted) {
        setState(() {
          _payments = items;
          _currentPage = 0;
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

  double get _totalRevenue {
    double total = 0;
    for (final p in _payments) {
      final amt = num.tryParse('${p['amount'] ?? p['Amount'] ?? 0}');
      if (amt != null) total += amt.toDouble();
    }
    return total;
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  String _monthName(int m) {
    const names = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return names[m - 1];
  }

  List<Map<String, dynamic>> get _filteredPayments {
    return _payments.where((p) {
      final dateStr = p['createdAt']?.toString();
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

  Map<String, List<Map<String, dynamic>>> get _groupedByProvider {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final p in _filteredPayments) {
      final provider = _normalizeProvider(
        '${p['Provider'] ?? p['provider'] ?? p['paymentProvider'] ?? 'other'}',
      );
      groups.putIfAbsent(provider, () => []);
      groups[provider]!.add(p);
    }
    return groups;
  }

  String _normalizeProvider(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('esewa')) return 'eSewa';
    if (lower.contains('khalti')) return 'Khalti';
    if (lower.contains('cash')) return 'Cash';
    return raw;
  }

  double _providerRevenue(List<Map<String, dynamic>> items) {
    double total = 0;
    for (final p in items) {
      final amt = num.tryParse('${p['amount'] ?? p['Amount'] ?? 0}');
      if (amt != null) total += amt.toDouble();
    }
    return total;
  }

  static const _providerColors = {
    'eSewa': Color(0xFF16A34A),
    'Khalti': Color(0xFF7C3AED),
    'Cash': Color(0xFFD4944A),
  };

  Color _colorForProvider(String provider) {
    return _providerColors[provider] ?? AppColors.textSecondary;
  }

  Widget _buildAnalyticsCard() {
    final grouped = _groupedByProvider;
    final total = _filteredPayments.length;
    final providerNames = grouped.keys.toList();
    final List<PieChartSectionData> chartSections = total == 0
        ? [
            PieChartSectionData(
              value: 1,
              color: AppColors.primary.withValues(alpha: 0.15),
              radius: 10,
              showTitle: false,
            ),
          ]
        : providerNames.map((name) {
            final count = grouped[name]!.length;
            return PieChartSectionData(
              value: count.toDouble(),
              color: _colorForProvider(name),
              radius: count == total ? 12 : 10,
              showTitle: false,
            );
          }).toList();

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
                      'Payment Analytics',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Payment breakdown by provider for the selected period',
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
                      total == 1 ? 'Payment' : 'Payments',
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
          ...providerNames.map((name) {
            final count = grouped[name]!.length;
            final revenue = _providerRevenue(grouped[name]!);
            final pct = total > 0 ? (count / total * 100) : 0.0;
            return Column(
              children: [
                _PaymentAnalyticsLegendItem(
                  color: _colorForProvider(name),
                  label: name,
                  count: count,
                  percent: pct,
                  revenue: revenue,
                ),
                const Divider(height: 20),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPagination() {
    final total = _payments.length;
    final start = _currentPage * _itemsPerPage + 1;
    final end = (start + _itemsPerPage - 1).clamp(1, total);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$start–$end of $total',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(width: 16),
          IconButton(
            onPressed: _currentPage > 0
                ? () => setState(() => _currentPage--)
                : null,
            icon: const Icon(Icons.chevron_left_rounded),
            iconSize: 22,
            visualDensity: VisualDensity.compact,
            tooltip: 'Previous',
          ),
          for (int i = 0; i < _totalPages; i++)
            GestureDetector(
              onTap: () => setState(() => _currentPage = i),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: _currentPage == i
                      ? AppColors.primary
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Center(
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: _currentPage == i ? FontWeight.w700 : FontWeight.w500,
                      color: _currentPage == i ? Colors.white : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          IconButton(
            onPressed: _currentPage < _totalPages - 1
                ? () => setState(() => _currentPage++)
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
            iconSize: 22,
            visualDensity: VisualDensity.compact,
            tooltip: 'Next',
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

        final listHeader = PortalToolbar(
          leading: Row(
            children: [
              _StatPill(
                label: 'Total payments',
                value: '${_payments.length}',
                color: AppColors.success,
              ),
              const SizedBox(width: 10),
              _StatPill(
                label: 'Revenue',
                value: 'Rs. ${_totalRevenue.toStringAsFixed(0)}',
                color: AppColors.primary,
              ),
            ],
          ),
          actions: [],
        );

        final listContent = _loading
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : _payments.isEmpty
                ? const PortalEmptyState(
                    icon: Icons.payments_outlined,
                    title: 'No payments received yet',
                    subtitle: 'Payment history will appear here',
                  )
                : ListView.separated(
                    itemCount: _paginatedPayments.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (index == _paginatedPayments.length) {
                        return _buildPagination();
                      }
                      final p = _paginatedPayments[index];
                      final amount = p['Amount'] ?? p['amount'] ?? '-';
                      final provider =
                          p['Provider'] ?? p['provider'] ?? p['paymentProvider'] ?? '-';
                      final payerName = p['payerName'] ?? p['PayerName'] ?? p['name'] ?? '';
                      final txn = p['TransactionId'] ?? p['transactionId'] ?? p['txnId'] ?? '';
                      final date = _formatDate(
                        p['PaymentDate']?.toString() ??
                            p['createdAt']?.toString() ??
                            p['date']?.toString(),
                      );
                      final status = (p['Status'] ?? p['status'] ?? 'confirmed')
                          .toString()
                          .toLowerCase();

                      return PortalCard(
                        accentColor: status == 'paid' || status == 'confirmed'
                            ? AppColors.success
                            : status == 'failed'
                                ? AppColors.error
                                : AppColors.textSecondary,
                        child: Row(
                          children: [
                            _ProviderLogo(provider: '$provider'),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Rs. $amount',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 18,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if (payerName.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 2),
                                      child: Text(
                                        payerName,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                  Text(
                                    '$provider${txn.isNotEmpty ? ' · $txn' : ''}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary
                                          .withValues(alpha: 0.9),
                                    ),
                                  ),
                                  if (date.isNotEmpty)
                                    Text(
                                      date,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textSecondary
                                            .withValues(alpha: 0.7),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            PortalStatusBadge(status: status),
                          ],
                        ),
                      );
                    },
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
                      listHeader,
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
                listHeader,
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: TextStyle(fontSize: 12, color: color.withValues(alpha: 0.9)),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProviderLogo extends StatelessWidget {
  const _ProviderLogo({required this.provider});

  final String provider;

  @override
  Widget build(BuildContext context) {
    final lower = provider.toLowerCase();
    final isEsewa = lower.contains('esewa');
    final isKhalti = lower.contains('khalti');
    final isCash = lower.contains('cash');

    if (isEsewa || isKhalti) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset(
          isEsewa ? 'assets/images/esewa.png' : 'assets/images/khalti.png',
          width: 48,
          height: 48,
          fit: BoxFit.contain,
        ),
      );
    }

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: isCash
            ? const Color(0xFFD4944A).withValues(alpha: 0.15)
            : AppColors.textSecondary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        isCash ? Icons.money_rounded : Icons.payments_outlined,
        color: isCash ? const Color(0xFFD4944A) : AppColors.textSecondary,
      ),
    );
  }
}

class _PaymentAnalyticsLegendItem extends StatelessWidget {
  const _PaymentAnalyticsLegendItem({
    required this.color,
    required this.label,
    required this.count,
    required this.percent,
    required this.revenue,
  });

  final Color color;
  final String label;
  final int count;
  final double percent;
  final double revenue;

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
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Rs. ${revenue.toStringAsFixed(0)}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary.withValues(alpha: 0.8),
              ),
            ),
          ],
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

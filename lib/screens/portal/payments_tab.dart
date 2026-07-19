import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../widgets/portal/portal_ui.dart';

class PaymentsTab extends StatefulWidget {
  const PaymentsTab({super.key});

  @override
  State<PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<PaymentsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _payments = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await ApiConfig.getPaymentHistory();
      if (mounted) setState(() => _payments = items);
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

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          PortalToolbar(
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
            actions: [
              OutlinedButton.icon(
                onPressed: _load,
                style: portalOutlinedButtonStyle(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Refresh'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _payments.isEmpty
                    ? const PortalEmptyState(
                        icon: Icons.payments_outlined,
                        title: 'No payments received yet',
                        subtitle: 'Payment history will appear here',
                      )
                    : ListView.separated(
                        itemCount: _payments.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final p = _payments[index];
                          final amount = p['amount'] ?? p['Amount'] ?? '-';
                          final provider =
                              p['provider'] ?? p['paymentProvider'] ?? '-';
                          final txn = p['transactionId'] ?? p['txnId'] ?? '';
                          final date = _formatDate(
                            p['createdAt']?.toString() ??
                                p['date']?.toString() ??
                                p['PaymentDate']?.toString(),
                          );
                          final status = (p['status'] ?? p['Status'] ?? 'confirmed')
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
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: (status == 'paid' || status == 'confirmed'
                                            ? AppColors.success
                                            : status == 'failed'
                                                ? AppColors.error
                                                : AppColors.textSecondary)
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    status == 'failed'
                                        ? Icons.cancel_outlined
                                        : Icons.payments_outlined,
                                    color: status == 'paid' || status == 'confirmed'
                                        ? AppColors.success
                                        : status == 'failed'
                                            ? AppColors.error
                                            : AppColors.textSecondary,
                                  ),
                                ),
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
                      ),
          ),
        ],
      ),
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

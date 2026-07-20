import 'dart:async';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../services/socket_service.dart';
import '../../widgets/portal/portal_ui.dart';

class BookingsTab extends StatefulWidget {
  const BookingsTab({super.key, required this.userId});

  final String userId;

  @override
  State<BookingsTab> createState() => _BookingsTabState();
}

class _BookingsTabState extends State<BookingsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _bookings = [];
  String _resolvedUserId = '';
  StreamSubscription<SocketEvent>? _socketSub;

  // Pagination
  int _currentPage = 0;
  static const int _itemsPerPage = 7;

  List<Map<String, dynamic>> get _paginatedBookings {
    final start = _currentPage * _itemsPerPage;
    if (start >= _bookings.length) return [];
    final end = (start + _itemsPerPage).clamp(0, _bookings.length);
    return _bookings.sublist(start, end);
  }

  int get _totalPages => (_bookings.length / _itemsPerPage).ceil().clamp(1, 999);

  // Analytics controls
  String _periodType = 'Monthly';
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  @override
  void initState() {
    super.initState();
    _load();
    _socketSub = SocketService.instance.events.listen((event) {
      if (event.name == 'newBookingRequest' || event.name == 'bookingApproved' || event.name == 'bookingRejected') {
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
    _resolvedUserId = widget.userId.isNotEmpty
        ? widget.userId
        : await ApiConfig.currentUserId();
    if (_resolvedUserId.isEmpty) return;
    setState(() => _loading = true);
    try {
      final data = await ApiConfig.getBookings(_resolvedUserId);
      if (mounted) {
        setState(() {
          _bookings = data;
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

  Future<bool> _confirmAction(String action, String name) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text('$action Booking'),
        content: Text('Are you sure you want to $action the booking request from $name?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: action == 'approve'
                  ? AppColors.success
                  : AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: Text(action == 'approve' ? 'Approve' : 'Reject'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _approve(int requestId, String name) async {
    final confirmed = await _confirmAction('approve', name);
    if (!confirmed) return;
    try {
      await ApiConfig.approveBooking(requestId);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Booking approved successfully'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _reject(int requestId, String name) async {
    final confirmed = await _confirmAction('reject', name);
    if (!confirmed) return;
    try {
      await ApiConfig.rejectBooking(requestId);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Booking rejected'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _markPaid(int requestId, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Confirm Cash Payment'),
        content: Text('Mark booking from $name as paid via cash?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.success,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm Paid'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ApiConfig.markBookingPaid(requestId);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Booking marked as paid via cash'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  int get _pendingCount => _bookings.where((b) {
        final status =
            (b['status'] ?? b['Status'] ?? '').toString().toLowerCase();
        return status == 'pending';
      }).length;

  String _monthName(int m) {
    const names = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return names[m - 1];
  }

  List<Map<String, dynamic>> get _filteredBookings {
    return _bookings.where((b) {
      final dateStr = b['createdAt']?.toString() ?? b['RequestDate']?.toString();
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
    final filtered = _filteredBookings;
    final total = filtered.length;
    final approved = filtered.where((b) {
      final status = b['status']?.toString().toLowerCase() ?? '';
      return status == 'approved' || status == 'confirmed' || status == 'paid';
    }).length;
    final pending = filtered.where((b) {
      return (b['status']?.toString().toLowerCase() ?? '') == 'pending';
    }).length;
    final rejected = filtered.where((b) {
      return (b['status']?.toString().toLowerCase() ?? '') == 'rejected';
    }).length;

    final appPct = total > 0 ? (approved / total * 100) : 0.0;
    final penPct = total > 0 ? (pending / total * 100) : 0.0;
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
            if (approved > 0)
              PieChartSectionData(
                value: approved.toDouble(),
                color: AppColors.success,
                radius: 12,
                showTitle: false,
              ),
            if (pending > 0)
              PieChartSectionData(
                value: pending.toDouble(),
                color: const Color(0xFFF59E0B),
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
                      'Bookings Analytics',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Booking stats for the selected period',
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
          // Period selector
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
          // Month + Year row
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
          // Donut Chart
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
                      total == 1 ? 'Booking' : 'Bookings',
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
          _AnalyticsLegendItem(
            color: AppColors.success,
            label: 'Approved',
            count: approved,
            percent: appPct,
          ),
          const Divider(height: 20),
          _AnalyticsLegendItem(
            color: const Color(0xFFF59E0B),
            label: 'Pending',
            count: pending,
            percent: penPct,
          ),
          const Divider(height: 20),
          _AnalyticsLegendItem(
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

        final toolbar = PortalToolbar(
          leading: Row(
            children: [
              _StatPill(
                label: 'Total',
                value: '${_bookings.length}',
                color: const Color(0xFF2563EB),
              ),
              const SizedBox(width: 10),
              _StatPill(
                label: 'Pending',
                value: '$_pendingCount',
                color: const Color(0xFFF59E0B),
              ),
            ],
          ),
          actions: [],
        );

        final listContent = _loading
            ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
            : _bookings.isEmpty
                ? const PortalEmptyState(
                    icon: Icons.calendar_month_outlined,
                    title: 'No booking requests',
                    subtitle: 'New appointment requests will appear here',
                  )
                : ListView.separated(
                    itemCount: _paginatedBookings.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      if (index == _paginatedBookings.length) {
                        return _buildPagination();
                      }
                      return _buildCard(context, _paginatedBookings[index]);
                    },
                  );

        final analyticsCard = _buildAnalyticsCard();

        if (useSplitLayout) {
          return Padding(
            padding: const EdgeInsets.all(28),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left column: Toolbar + Bookings List
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      toolbar,
                      const SizedBox(height: 20),
                      Expanded(child: listContent),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                // Right column: Analytics KPI Chart
                SizedBox(
                  width: 320,
                  child: analyticsCard,
                ),
              ],
            ),
          );
        } else {
          return Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                toolbar,
                const SizedBox(height: 20),
                analyticsCard,
                const SizedBox(height: 20),
                Expanded(child: listContent),
              ],
            ),
          );
        }
      },
    );
  }

  Widget _buildPagination() {
    final total = _bookings.length;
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

  Widget _buildCard(BuildContext context, Map<String, dynamic> item) {
    final requestId = int.tryParse(
      '${item['requestId'] ?? item['id'] ?? item['RequestId']}',
    );
    final status =
        (item['status'] ?? item['Status'] ?? 'pending')
            .toString();
    final name = item['gainerName'] ??
        item['fullName'] ??
        item['gainer']?['fullName'] ??
        'Gainer';
    final units =
        item['units'] ?? item['quantity'] ?? '-';
    final blood = item['bloodType']?.toString() ?? '-';
    final color = bloodTypeColor(blood);
    final statusLower = status.toLowerCase();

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
                  '$blood · $units units requested',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),
          if (statusLower == 'pending' && requestId != null) ...[
            const SizedBox(width: 12),
            OutlinedButton(
              onPressed: () => _reject(requestId, name),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: BorderSide(color: AppColors.error.withValues(alpha: 0.4)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Reject'),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () => _approve(requestId, name),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Approve'),
            ),
          ] else if ((statusLower == 'approved' || statusLower == 'confirmed') && requestId != null) ...[
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: () => _markPaid(requestId, name),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.payments_rounded, size: 18),
              label: const Text('Paid via Cash'),
            ),
          ],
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

class _AnalyticsLegendItem extends StatelessWidget {
  const _AnalyticsLegendItem({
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

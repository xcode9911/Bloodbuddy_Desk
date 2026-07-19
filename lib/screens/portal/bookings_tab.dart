import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _resolvedUserId = widget.userId.isNotEmpty
        ? widget.userId
        : await ApiConfig.currentUserId();
    if (_resolvedUserId.isEmpty) return;
    setState(() => _loading = true);
    try {
      final data = await ApiConfig.getBookings(_resolvedUserId);
      if (mounted) setState(() => _bookings = data);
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

  int get _pendingCount => _bookings.where((b) {
        final status =
            (b['status'] ?? b['Status'] ?? '').toString().toLowerCase();
        return status == 'pending';
      }).length;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PortalToolbar(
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
                : _bookings.isEmpty
                    ? const PortalEmptyState(
                        icon: Icons.calendar_month_outlined,
                        title: 'No booking requests',
                        subtitle: 'New appointment requests will appear here',
                      )
                    : ListView.separated(
                        itemCount: _bookings.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final item = _bookings[index];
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

                          return PortalCard(
                            accentColor: color,
                            child: Row(
                              children: [
                                PortalAvatar(label: name, color: color),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                                            ),
                                          ),
                                          PortalStatusBadge(status: status),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '$blood · $units units requested',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary
                                              .withValues(alpha: 0.9),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (status.toLowerCase() == 'pending' &&
                                    requestId != null) ...[
                                  const SizedBox(width: 12),
                                  OutlinedButton(
                                    onPressed: () =>
                                        _reject(requestId, name),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.error,
                                      side: BorderSide(
                                          color: AppColors.error
                                              .withValues(alpha: 0.4)),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text('Reject'),
                                  ),
                                  const SizedBox(width: 8),
                                  ElevatedButton(
                                    onPressed: () =>
                                        _approve(requestId, name),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.success,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Text('Approve'),
                                  ),
                                ],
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

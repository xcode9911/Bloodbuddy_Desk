import 'dart:async';
import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../services/socket_service.dart';
import '../../widgets/portal/portal_ui.dart';
import '../../widgets/portal/portal_sidebar.dart';

class NotificationsTab extends StatefulWidget {
  const NotificationsTab({
    super.key,
    required this.onCountsChanged,
    this.onNavigate,
  });

  final ValueChanged<Map<PortalSection, int>> onCountsChanged;
  final ValueChanged<PortalSection>? onNavigate;

  @override
  State<NotificationsTab> createState() => _NotificationsTabState();
}

class _NotificationsTabState extends State<NotificationsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];
  StreamSubscription<SocketEvent>? _socketSub;

  @override
  void initState() {
    super.initState();
    _load();
    _socketSub = SocketService.instance.events.listen((event) {
      if (event.name == 'newNotification') {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    super.dispose();
  }

  // Pagination
  int _currentPage = 0;
  static const int _itemsPerPage = 7;

  List<Map<String, dynamic>> get _paginatedItems {
    final start = _currentPage * _itemsPerPage;
    if (start >= _items.length) return [];
    final end = (start + _itemsPerPage).clamp(0, _items.length);
    return _items.sublist(start, end);
  }

  int get _totalPages => (_items.length / _itemsPerPage).ceil().clamp(1, 999);

  int get _unreadCount =>
      _items.where((n) => n['isRead'] != true).length;

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await ApiConfig.getNotifications();
      if (mounted) {
        setState(() {
          _items = items;
          _currentPage = 0;
        });
        _emitCounts();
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

  void _emitCounts() {
    final counts = <PortalSection, int>{};
    for (final n in _items) {
      if (n['isRead'] == true) continue;
      final section = _categorize(n);
      counts[section] = (counts[section] ?? 0) + 1;
    }
    widget.onCountsChanged(counts);
  }

  PortalSection _categorize(Map<String, dynamic> n) {
    final title = (n['title'] ?? '').toString().toLowerCase();
    final msg = (n['message'] ?? '').toString().toLowerCase();
    final text = '$title $msg';
    if (text.contains('booking')) return PortalSection.bookings;
    if (text.contains('donation')) return PortalSection.donations;
    if (text.contains('campaign')) return PortalSection.campaigns;
    if (text.contains('message') || text.contains('chat')) return PortalSection.chat;
    if (text.contains('payment')) return PortalSection.payments;
    return PortalSection.notifications;
  }

  PortalSection? _notificationSection(String? title, String? message) {
    final t = (title ?? '').toLowerCase();
    final m = (message ?? '').toLowerCase();
    final text = '$t $m';
    if (text.contains('booking')) return PortalSection.bookings;
    if (text.contains('donation')) return PortalSection.donations;
    if (text.contains('campaign')) return PortalSection.campaigns;
    if (text.contains('message') || text.contains('chat')) return PortalSection.chat;
    if (text.contains('payment')) return PortalSection.payments;
    return null;
  }

  Future<void> _markRead(Map<String, dynamic> item) async {
    final id = '${item['id'] ?? item['NotificationId']}';
    try {
      await ApiConfig.markNotificationRead(id);
      await _load();
    } catch (_) {}
  }

  Future<void> _markAllRead() async {
    final unread = _items.where((n) => n['isRead'] != true).toList();
    if (unread.isEmpty) return;
    for (final item in unread) {
      final id = '${item['id'] ?? item['NotificationId']}';
      try {
        await ApiConfig.markNotificationRead(id);
      } catch (_) {}
    }
    await _load();
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final id = '${item['NotificationId'] ?? item['id']}';
    try {
      await ApiConfig.deleteNotification(id);
      await _load();
    } catch (_) {}
  }

  void _handleTap(Map<String, dynamic> item) async {
    final id = '${item['id'] ?? item['NotificationId']}';
    if (item['isRead'] != true) {
      try {
        await ApiConfig.markNotificationRead(id);
      } catch (_) {}
    }
    final section = _notificationSection(
      item['title']?.toString(),
      item['message']?.toString(),
    );
    if (section != null && widget.onNavigate != null) {
      widget.onNavigate!(section);
    }
    await _load();
  }

  String _formatTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return raw;
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.month}/${dt.day}/${dt.year}';
  }

  Widget _buildPagination() {
    final total = _items.length;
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
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          PortalToolbar(
            leading: Row(
              children: [
                _StatPill(
                  label: 'Unread',
                  value: '$_unreadCount',
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                _StatPill(
                  label: 'Total',
                  value: '${_items.length}',
                  color: AppColors.textSecondary,
                ),
              ],
            ),
            actions: [
              if (_unreadCount > 0)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: OutlinedButton.icon(
                    onPressed: _markAllRead,
                    style: portalOutlinedButtonStyle(),
                    icon: const Icon(Icons.done_all_rounded, size: 18),
                    label: const Text('Mark all read'),
                  ),
                ),

            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : _items.isEmpty
                    ? const PortalEmptyState(
                        icon: Icons.notifications_outlined,
                        title: 'No notifications',
                        subtitle: 'You are all caught up',
                      )
                    : ListView.separated(
                        itemCount: _paginatedItems.length + 1,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          if (index == _paginatedItems.length) {
                            return _buildPagination();
                          }
                          final item = _paginatedItems[index];
                          final read = item['isRead'] == true;
                          final title = item['title'] ?? 'Notification';
                          final message = item['message'] ?? '';
                          final time = _formatTime(
                            item['createdAt']?.toString() ?? item['CreatedAt']?.toString(),
                          );
                          final section = _notificationSection(
                            item['title']?.toString(),
                            item['message']?.toString(),
                          );

                          IconData sectionIcon;
                          Color sectionColor;
                          switch (section) {
                            case PortalSection.bookings:
                              sectionIcon = Icons.calendar_month_outlined;
                              sectionColor = const Color(0xFF2563EB);
                              break;
                            case PortalSection.donations:
                              sectionIcon = Icons.bloodtype_outlined;
                              sectionColor = AppColors.primary;
                              break;
                            case PortalSection.campaigns:
                              sectionIcon = Icons.campaign_outlined;
                              sectionColor = const Color(0xFF7C3AED);
                              break;
                            case PortalSection.chat:
                              sectionIcon = Icons.chat_bubble_outline_rounded;
                              sectionColor = const Color(0xFF059669);
                              break;
                            case PortalSection.payments:
                              sectionIcon = Icons.payments_outlined;
                              sectionColor = const Color(0xFFF59E0B);
                              break;
                            default:
                              sectionIcon = Icons.notifications_outlined;
                              sectionColor = AppColors.primary;
                          }

                          return PortalCard(
                            accentColor: read ? null : sectionColor,
                            onTap: () => _handleTap(item),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: (read
                                            ? AppColors.textSecondary
                                            : sectionColor)
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    sectionIcon,
                                    color: read
                                        ? AppColors.textSecondary
                                        : sectionColor,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              title,
                                              style: TextStyle(
                                                fontWeight: read
                                                    ? FontWeight.w500
                                                    : FontWeight.w700,
                                                fontSize: 15,
                                              ),
                                            ),
                                          ),
                                          if (time.isNotEmpty)
                                            Text(
                                              time,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: AppColors.textSecondary
                                                    .withValues(alpha: 0.7),
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (message.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          message,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textSecondary
                                                .withValues(alpha: 0.9),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (!read)
                                  TextButton(
                                    onPressed: () => _markRead(item),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.primary,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8),
                                      minimumSize: const Size(0, 32),
                                    ),
                                    child: const Text('Mark read',
                                        style: TextStyle(fontSize: 12)),
                                  ),
                                IconButton(
                                  onPressed: () => _delete(item),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                  ),
                                  style: IconButton.styleFrom(
                                    foregroundColor: AppColors.error
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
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

import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../widgets/portal/portal_ui.dart';

class NotificationsTab extends StatefulWidget {
  const NotificationsTab({super.key, required this.onUnreadChanged});

  final ValueChanged<int> onUnreadChanged;

  @override
  State<NotificationsTab> createState() => _NotificationsTabState();
}

class _NotificationsTabState extends State<NotificationsTab> {
  bool _loading = true;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  int get _unreadCount =>
      _items.where((n) => n['isRead'] != true).length;

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await ApiConfig.getNotifications();
      if (mounted) {
        setState(() => _items = items);
        widget.onUnreadChanged(_unreadCount);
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

  String _formatTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.month}/${dt.day}/${dt.year}';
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
                : _items.isEmpty
                    ? const PortalEmptyState(
                        icon: Icons.notifications_outlined,
                        title: 'No notifications',
                        subtitle: 'You are all caught up',
                      )
                    : ListView.separated(
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          final read = item['isRead'] == true;
                          final title = item['title'] ?? 'Notification';
                          final message = item['message'] ?? '';
                          final time = _formatTime(
                            item['createdAt']?.toString() ?? item['CreatedAt']?.toString(),
                          );

                          return PortalCard(
                            accentColor: read ? null : AppColors.primary,
                            onTap: read ? null : () => _markRead(item),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: (read
                                            ? AppColors.textSecondary
                                            : AppColors.primary)
                                        .withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    read
                                        ? Icons.notifications_none_outlined
                                        : Icons.notifications_active_outlined,
                                    color: read
                                        ? AppColors.textSecondary
                                        : AppColors.primary,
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

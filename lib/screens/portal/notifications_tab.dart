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

  Future<void> _delete(Map<String, dynamic> item) async {
    final id = '${item['NotificationId'] ?? item['id']}';
    try {
      await ApiConfig.deleteNotification(id);
      await _load();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          PortalToolbar(
            leading: _StatPill(
              label: 'Unread',
              value: '$_unreadCount',
              color: AppColors.primary,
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
                : _items.isEmpty
                    ? const PortalEmptyState(
                        icon: Icons.notifications_outlined,
                        title: 'No notifications',
                        subtitle: 'You are all caught up',
                      )
                    : ListView.separated(
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          final read = item['isRead'] == true;
                          final title = item['title'] ?? 'Notification';
                          final message = item['message'] ?? '';

                          return PortalCard(
                            accentColor:
                                read ? null : AppColors.primary,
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
                                      Text(
                                        title,
                                        style: TextStyle(
                                          fontWeight: read
                                              ? FontWeight.w500
                                              : FontWeight.w700,
                                          fontSize: 15,
                                        ),
                                      ),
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
                                  ),
                                ),
                                if (!read)
                                  TextButton(
                                    onPressed: () => _markRead(item),
                                    child: const Text('Mark read'),
                                  ),
                                IconButton(
                                  onPressed: () => _delete(item),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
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

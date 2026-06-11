import 'package:flutter/material.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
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

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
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

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 20, 28, 0),
          child: PortalCard(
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
                IconButton(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: 'Refresh',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _loading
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
                ),
        ),
      ],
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

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return PortalEmptyState(
        icon: Icons.bloodtype_outlined,
        title: emptyTitle,
        subtitle: 'Donation activity will show up here',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(28),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = items[index];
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
                      'Blood type: $blood',
                      style: TextStyle(
                        fontSize: 13,
                        color:
                            AppColors.textSecondary.withValues(alpha: 0.9),
                      ),
                    ),
                    if (phone.toString().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        phone.toString(),
                        style: TextStyle(
                          fontSize: 12,
                          color:
                              AppColors.textSecondary.withValues(alpha: 0.75),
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
      },
    );
  }
}

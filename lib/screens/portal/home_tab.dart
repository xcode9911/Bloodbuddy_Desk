import 'dart:async';
import 'dart:convert';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../services/socket_service.dart';
import '../../utils/image_url.dart';
import '../../widgets/portal/kpi_card.dart';
import '../../widgets/portal/portal_sidebar.dart';
import '../../widgets/portal/portal_ui.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({
    super.key,
    required this.userId,
    this.onNavigate,
  });

  final String userId;
  final ValueChanged<PortalSection>? onNavigate;

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  double _todaysPayment = 0;
  int _pendingDonations = 0;
  int _pendingBookings = 0;
  int _liveCampaigns = 0;
  int _totalUnits = 0;
  String _lowStockType = '-';
  int _lowStockUnits = 0;

  String _orgName = 'Organization';
  String _orgEmail = '';
  String _orgPhone = '';
  String _orgLocation = '';
  String _orgContact = '';
  String _profileImageUrl = '';
  String _resolvedUserId = '';

  List<Map<String, dynamic>> _inventoryItems = [];
  StreamSubscription<SocketEvent>? _socketSub;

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
    switch (event.name) {
      case 'inventoryUpdated':
        _reloadInventory();
        break;
      case 'newDonationOffer':
      case 'donationStatusUpdated':
        _reloadDonations();
        break;
      case 'bookingApproved':
      case 'bookingRejected':
        _reloadBookings();
        break;
      case 'newCampaign':
        _reloadCampaigns();
        break;
      case 'paymentReceived':
        _reloadPayments();
        break;
    }
  }

  Future<void> _reloadInventory() async {
    try {
      final items = await ApiConfig.getInventory();
      var total = 0;
      String? minType;
      int minUnits = 999999;
      for (final item in items) {
        final units = int.tryParse('${item['units'] ?? item['quantity'] ?? 0}') ?? 0;
        total += units;
        if (units < minUnits) {
          minUnits = units;
          minType = item['bloodType']?.toString() ?? '-';
        }
      }
      if (mounted) {
        setState(() {
          _inventoryItems = items;
          _totalUnits = total;
          _lowStockType = minType ?? '-';
          _lowStockUnits = minUnits == 999999 ? 0 : minUnits;
        });
      }
    } catch (_) {}
  }

  Future<void> _reloadDonations() async {
    try {
      final donations = await ApiConfig.getDonationRequests();
      if (mounted) setState(() => _pendingDonations = donations.length);
    } catch (_) {}
  }

  Future<void> _reloadBookings() async {
    try {
      if (_resolvedUserId.isEmpty) return;
      final bookings = await ApiConfig.getBookings(_resolvedUserId);
      final pending = bookings
          .where((b) =>
              (b['status'] ?? b['Status'] ?? '').toString().toLowerCase() ==
              'pending')
          .length;
      if (mounted) setState(() => _pendingBookings = pending);
    } catch (_) {}
  }

  Future<void> _reloadCampaigns() async {
    try {
      final now = DateTime.now();
      final campaigns = await ApiConfig.getMyCampaigns();
      final live = campaigns.where((c) {
        final end = DateTime.tryParse('${c['endDate'] ?? ''}');
        return end != null && !end.isBefore(now);
      }).toList();
      if (mounted) setState(() => _liveCampaigns = live.length);
    } catch (_) {}
  }

  Future<void> _reloadPayments() async {
    try {
      final payments = await ApiConfig.getPaymentHistory();
      final today = DateTime.now();
      double total = 0;
      for (final p in payments) {
        final dateStr = p['createdAt']?.toString();
        final dt = DateTime.tryParse(dateStr ?? '');
        if (dt != null &&
            dt.year == today.year &&
            dt.month == today.month &&
            dt.day == today.day) {
          final amt = num.tryParse('${p['amount'] ?? 0}');
          if (amt != null) total += amt.toDouble();
        }
      }
      if (mounted) setState(() => _todaysPayment = total);
    } catch (_) {}
  }

  Future<void> _loadOrgFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final userDataStr = prefs.getString('userData');
    if (userDataStr != null) {
      final userData = jsonDecode(userDataStr) as Map<String, dynamic>;
      _orgName = userData['organizationName']?.toString() ??
          userData['fullName']?.toString() ??
          'Organization';
      _orgEmail = userData['email']?.toString() ?? '';
      _orgPhone = userData['phone']?.toString() ?? '';
    }
  }

  Future<void> _load() async {
    try {
      _resolvedUserId = widget.userId.isNotEmpty
          ? widget.userId
          : await ApiConfig.currentUserId();
      await _loadOrgFromPrefs();

      if (_resolvedUserId.isNotEmpty) {
        try {
          final profile = await ApiConfig.getProfile(_resolvedUserId);
          final org = profile['organization'] as Map<String, dynamic>? ?? {};
          _orgName = org['organizationName']?.toString() ??
              profile['fullName']?.toString() ??
              _orgName;
          _orgEmail = profile['email']?.toString() ?? _orgEmail;
          _orgPhone = profile['phone']?.toString() ?? _orgPhone;
          _orgLocation = org['location']?.toString() ?? '';
          _orgContact = org['contact']?.toString() ?? '';
          _profileImageUrl = resolveImageUrl(
            profile['profileImage']?.toString() ??
                profile['ProfileImage']?.toString(),
          );
        } catch (_) {}
      }

      await _reloadInventory();
      await _reloadDonations();
      await _reloadBookings();
      await _reloadCampaigns();
      await _reloadPayments();

      if (mounted) setState(() {});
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
    return RefreshIndicator(
      onRefresh: _load,
      color: AppColors.primary,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OrgHeroCard(
              orgName: _orgName,
              email: _orgEmail,
              phone: _orgPhone,
              location: _orgLocation,
              contact: _orgContact,
              imageUrl: _profileImageUrl,
              totalUnits: _totalUnits,
              onEditProfile: () =>
                  widget.onNavigate?.call(PortalSection.profile),
            ),
            const SizedBox(height: 28),
            const Text(
              'Key Metrics',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Real-time overview of your blood bank operations',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= 1050) {
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: (constraints.maxWidth - 48) / 5,
                        child: KpiCard(
                          label: "Today's Payment",
                          value: 'Rs. ${_todaysPayment.toStringAsFixed(0)}',
                          icon: Icons.payments_rounded,
                          accentColor: AppColors.success,
                        ),
                      ),
                      SizedBox(
                        width: (constraints.maxWidth - 48) / 5,
                        child: KpiCard(
                          label: 'Low Stock',
                          value: '$_lowStockType ($_lowStockUnits)',
                          icon: Icons.warning_amber_rounded,
                          accentColor: const Color(0xFFF59E0B),
                        ),
                      ),
                      SizedBox(
                        width: (constraints.maxWidth - 48) / 5,
                        child: KpiCard(
                          label: 'Pending Donations',
                          value: '$_pendingDonations',
                          icon: Icons.bloodtype_outlined,
                          accentColor: const Color(0xFFE11D48),
                        ),
                      ),
                      SizedBox(
                        width: (constraints.maxWidth - 48) / 5,
                        child: KpiCard(
                          label: 'Pending Bookings',
                          value: '$_pendingBookings',
                          icon: Icons.calendar_today_outlined,
                          accentColor: const Color(0xFF2563EB),
                        ),
                      ),
                      SizedBox(
                        width: (constraints.maxWidth - 48) / 5,
                        child: KpiCard(
                          label: 'Live Campaigns',
                          value: '$_liveCampaigns',
                          icon: Icons.campaign_outlined,
                          accentColor: const Color(0xFF7C3AED),
                        ),
                      ),
                    ],
                  );
                } else if (constraints.maxWidth >= 600) {
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: KpiCard(
                              label: "Today's Payment",
                              value: 'Rs. ${_todaysPayment.toStringAsFixed(0)}',
                              icon: Icons.payments_rounded,
                              accentColor: AppColors.success,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: KpiCard(
                              label: 'Low Stock',
                              value: '$_lowStockType ($_lowStockUnits)',
                              icon: Icons.warning_amber_rounded,
                              accentColor: const Color(0xFFF59E0B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: KpiCard(
                              label: 'Pending Donations',
                              value: '$_pendingDonations',
                              icon: Icons.bloodtype_outlined,
                              accentColor: const Color(0xFFE11D48),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: KpiCard(
                              label: 'Pending Bookings',
                              value: '$_pendingBookings',
                              icon: Icons.calendar_today_outlined,
                              accentColor: const Color(0xFF2563EB),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: KpiCard(
                              label: 'Live Campaigns',
                              value: '$_liveCampaigns',
                              icon: Icons.campaign_outlined,
                              accentColor: const Color(0xFF7C3AED),
                            ),
                          ),
                          const SizedBox(width: 16),
                          const Expanded(child: SizedBox.shrink()),
                        ],
                      ),
                    ],
                  );
                } else {
                  return Column(
                    children: [
                      KpiCard(
                        label: "Today's Payment",
                        value: 'Rs. ${_todaysPayment.toStringAsFixed(0)}',
                        icon: Icons.payments_rounded,
                        accentColor: AppColors.success,
                      ),
                      const SizedBox(height: 16),
                      KpiCard(
                        label: 'Low Stock',
                        value: '$_lowStockType ($_lowStockUnits)',
                        icon: Icons.warning_amber_rounded,
                        accentColor: const Color(0xFFF59E0B),
                      ),
                      const SizedBox(height: 16),
                      KpiCard(
                        label: 'Pending Donations',
                        value: '$_pendingDonations',
                        icon: Icons.bloodtype_outlined,
                        accentColor: const Color(0xFFE11D48),
                      ),
                      const SizedBox(height: 16),
                      KpiCard(
                        label: 'Pending Bookings',
                        value: '$_pendingBookings',
                        icon: Icons.calendar_today_outlined,
                        accentColor: const Color(0xFF2563EB),
                      ),
                      const SizedBox(height: 16),
                      KpiCard(
                        label: 'Live Campaigns',
                        value: '$_liveCampaigns',
                        icon: Icons.campaign_outlined,
                        accentColor: const Color(0xFF7C3AED),
                      ),
                    ],
                  );
                }
              },
            ),
            const SizedBox(height: 28),
            _BloodInventorySection(items: _inventoryItems),
          ],
        ),
      ),
    );
  }
}

class _BloodInventorySection extends StatelessWidget {
  const _BloodInventorySection({required this.items});

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    // Use a plain styled container instead of PortalCard (PortalCard uses
    // IntrinsicHeight which is incompatible with LayoutBuilder/GridView inside).
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.background),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PortalSectionHeader(
            title: 'Blood Inventory',
            subtitle: 'Current stock levels by blood type',
          ),
          const SizedBox(height: 20),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No inventory records',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          else
            // Use SliverGridDelegateWithMaxCrossAxisExtent — auto-responsive,
            // no LayoutBuilder needed (avoids IntrinsicHeight conflict).
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 150,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 0.85,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final type = item['bloodType']?.toString() ?? '-';
                final units = int.tryParse(
                      '${item['units'] ?? item['quantity'] ?? 0}',
                    ) ??
                    0;
                final color = bloodTypeColor(type);

                const maxCapacity = 100.0;
                final progress =
                    (units / maxCapacity * 100).clamp(0, 100).toDouble();

                return Container(
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: color.withValues(alpha: 0.30),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            AspectRatio(
                              aspectRatio: 1,
                              child: PieChart(
                                PieChartData(
                                  sectionsSpace: 0,
                                  centerSpaceRadius: 30,
                                  startDegreeOffset: -90,
                                  sections: [
                                    PieChartSectionData(
                                      value:
                                          progress == 0 ? 0.001 : progress,
                                      color: color,
                                      radius: 8,
                                      showTitle: false,
                                    ),
                                    PieChartSectionData(
                                      value: (100 - progress) == 0
                                          ? 0.001
                                          : (100 - progress),
                                      color: color.withValues(alpha: 0.10),
                                      radius: 7,
                                      showTitle: false,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Text(
                              type,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: color,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$units',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: color,
                        ),
                      ),
                      Text(
                        'units',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textSecondary
                              .withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _OrgHeroCard extends StatelessWidget {
  const _OrgHeroCard({
    required this.orgName,
    required this.email,
    required this.phone,
    required this.location,
    required this.contact,
    required this.imageUrl,
    required this.totalUnits,
    this.onEditProfile,
  });

  final String orgName;
  final String email;
  final String phone;
  final String location;
  final String contact;
  final String imageUrl;
  final int totalUnits;
  final VoidCallback? onEditProfile;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary,
            Color(0xFFAA1527),
            Color(0xFF8B1120),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -40,
            right: -30,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            left: -40,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.04),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(28),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.5),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 12,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 42,
                    backgroundColor: Colors.white,
                    backgroundImage:
                        imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
                    child: imageUrl.isEmpty
                        ? const Icon(
                            Icons.business_rounded,
                            color: AppColors.primary,
                            size: 36,
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              orgName,
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Blood Bank Organization',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.75),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 20,
                        runSpacing: 10,
                        children: [
                          if (email.isNotEmpty)
                            _HeroDetail(
                              icon: Icons.email_outlined,
                              text: email,
                            ),
                          if (phone.isNotEmpty)
                            _HeroDetail(
                              icon: Icons.phone_outlined,
                              text: phone,
                            ),
                          if (location.isNotEmpty)
                            _HeroDetail(
                              icon: Icons.location_on_outlined,
                              text: location,
                            ),
                          if (contact.isNotEmpty)
                            _HeroDetail(
                              icon: Icons.contact_phone_outlined,
                              text: contact,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.water_drop,
                        color: Colors.white,
                        size: 28,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '$totalUnits',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'Units in stock',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroDetail extends StatelessWidget {
  const _HeroDetail({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: Colors.white.withValues(alpha: 0.85)),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            color: Colors.white.withValues(alpha: 0.9),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../constants/app_colors.dart';
import '../../config/api_config.dart';
import '../../utils/image_url.dart';
import '../../widgets/portal/campaign_kpi_chart.dart';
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
  bool _loading = true;
  int _totalUnits = 0;
  int _pendingDonations = 0;
  int _pendingBookings = 0;
  int _liveCampaigns = 0;
  int _totalAttendees = 0;
  int _totalCampaignUnits = 0;
  double _donorGoalHit = 0;
  double _unitGoalHit = 0;

  String _orgName = 'Organization';
  String _orgEmail = '';
  String _orgPhone = '';
  String _orgLocation = '';
  String _orgContact = '';
  String _profileImageUrl = '';
  String _resolvedUserId = '';

  @override
  void initState() {
    super.initState();
    _load();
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
    setState(() => _loading = true);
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

      final inventory = await ApiConfig.getInventory();
      final donations = await ApiConfig.getDonationRequests();
      final campaigns = await ApiConfig.getMyCampaigns();
      final now = DateTime.now();

      var pendingBookings = 0;
      if (_resolvedUserId.isNotEmpty) {
        final bookings = await ApiConfig.getBookings(_resolvedUserId);
        pendingBookings = bookings
            .where((b) =>
                (b['status'] ?? b['Status'] ?? '')
                    .toString()
                    .toLowerCase() ==
                'pending')
            .length;
      }

      var totalUnits = 0;
      for (final item in inventory) {
        totalUnits += int.tryParse(
              '${item['units'] ?? item['quantity'] ?? 0}',
            ) ??
            0;
      }

      final liveCampaigns = campaigns.where((c) {
        final end = DateTime.tryParse('${c['endDate'] ?? ''}');
        return end != null && !end.isBefore(now);
      }).toList();

      var attendees = 0;
      var units = 0;
      var targetAttendees = 0;
      var targetUnits = 0;

      for (final c in campaigns) {
        targetAttendees +=
            int.tryParse('${c['targetAttendees'] ?? 0}') ?? 0;
        targetUnits += int.tryParse('${c['targetUnits'] ?? 0}') ?? 0;
        try {
          final report = await ApiConfig.getCampaignReport(
            '${c['id'] ?? c['campaignId']}',
          );
          attendees += int.tryParse('${report['totalAttendees'] ?? 0}') ?? 0;
          units += int.tryParse('${report['totalUnits'] ?? 0}') ?? 0;
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _totalUnits = totalUnits;
        _pendingDonations = donations.length;
        _pendingBookings = pendingBookings;
        _liveCampaigns = liveCampaigns.length;
        _totalAttendees = attendees;
        _totalCampaignUnits = units;
        _donorGoalHit = targetAttendees > 0
            ? (attendees / targetAttendees * 100).clamp(0, 100)
            : 0;
        _unitGoalHit = targetUnits > 0
            ? (units / targetUnits * 100).clamp(0, 100)
            : 0;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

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
                final crossCount = constraints.maxWidth > 1100
                    ? 4
                    : constraints.maxWidth > 800
                        ? 2
                        : 1;
                return GridView.count(
                  crossAxisCount: crossCount,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 16,
                  crossAxisSpacing: 16,
                  childAspectRatio: 2.3,
                  children: [
                    KpiCard(
                      label: 'Total Blood Units',
                      value: '$_totalUnits',
                      icon: Icons.water_drop_outlined,
                      subtitle: 'Across all blood types',
                    ),
                    KpiCard(
                      label: 'Pending Donations',
                      value: '$_pendingDonations',
                      icon: Icons.bloodtype_outlined,
                      accentColor: const Color(0xFFE11D48),
                    ),
                    KpiCard(
                      label: 'Pending Bookings',
                      value: '$_pendingBookings',
                      icon: Icons.calendar_today_outlined,
                      accentColor: const Color(0xFF2563EB),
                    ),
                    KpiCard(
                      label: 'Live Campaigns',
                      value: '$_liveCampaigns',
                      icon: Icons.campaign_outlined,
                      accentColor: const Color(0xFF7C3AED),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 28),
            LayoutBuilder(
              builder: (context, constraints) {
                final stacked = constraints.maxWidth < 900;
                final quickActions = _QuickActionsPanel(
                  onNavigate: widget.onNavigate,
                );
                final kpiPanel = PortalCard(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const PortalSectionHeader(
                        title: 'Campaign KPI',
                        subtitle: 'Goal progress and collection breakdown',
                      ),
                      const SizedBox(height: 20),
                      CampaignKpiChart(
                        attendees: _totalAttendees,
                        unitsCollected: _totalCampaignUnits,
                        donorGoalHit: _donorGoalHit,
                        unitGoalHit: _unitGoalHit,
                        liveCampaigns: _liveCampaigns,
                      ),
                    ],
                  ),
                );

                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      quickActions,
                      const SizedBox(height: 20),
                      kpiPanel,
                    ],
                  );
                }

                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 2, child: quickActions),
                      const SizedBox(width: 20),
                      Expanded(flex: 3, child: kpiPanel),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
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
                          if (onEditProfile != null)
                            TextButton.icon(
                              onPressed: onEditProfile,
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: Colors.white,
                              ),
                              label: const Text(
                                'Profile',
                                style: TextStyle(color: Colors.white),
                              ),
                              style: TextButton.styleFrom(
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.15),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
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

class _QuickActionsPanel extends StatelessWidget {
  const _QuickActionsPanel({this.onNavigate});

  final ValueChanged<PortalSection>? onNavigate;

  static const _actions = [
    _ActionData(
      label: 'Add Inventory',
      asset: 'assets/images/add-inventory.svg',
      color: Color(0xFFD11B31),
      section: PortalSection.inventory,
    ),
    _ActionData(
      label: 'Donation Requests',
      asset: 'assets/images/donation.svg',
      color: Color(0xFFE11D48),
      section: PortalSection.donations,
    ),
    _ActionData(
      label: 'Appointments',
      asset: 'assets/images/appointments.svg',
      color: Color(0xFF2563EB),
      section: PortalSection.bookings,
    ),
    _ActionData(
      label: 'Campaigns',
      asset: 'assets/images/camp.svg',
      color: Color(0xFF7C3AED),
      section: PortalSection.campaigns,
    ),
    _ActionData(
      label: 'Payments',
      asset: 'assets/images/payment.svg',
      color: Color(0xFF059669),
      section: PortalSection.payments,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return PortalCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PortalSectionHeader(
            title: 'Quick Actions',
            subtitle: 'Jump to common tasks',
          ),
          const SizedBox(height: 18),
          ..._actions.map((action) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _QuickActionTile(
                label: action.label,
                asset: action.asset,
                color: action.color,
                onTap: () => onNavigate?.call(action.section),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _ActionData {
  const _ActionData({
    required this.label,
    required this.asset,
    required this.color,
    required this.section,
  });

  final String label;
  final String asset;
  final Color color;
  final PortalSection section;
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.label,
    required this.asset,
    required this.color,
    this.onTap,
  });

  final String label;
  final String asset;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: SvgPicture.asset(
                    asset,
                    width: 22,
                    height: 22,
                    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: AppColors.textSecondary.withValues(alpha: 0.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

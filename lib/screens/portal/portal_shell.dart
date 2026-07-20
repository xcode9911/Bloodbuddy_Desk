import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../config/api_config.dart';
import '../../constants/app_colors.dart';
import '../../services/portal_refresh_service.dart';
import '../../services/socket_service.dart';
import '../../widgets/portal/portal_sidebar.dart';
import '../login_screen.dart';
import 'bookings_tab.dart';
import 'campaigns_tab.dart';
import 'chat_tab.dart';
import 'donations_tab.dart';
import 'home_tab.dart';
import 'inventory_tab.dart';
import 'notifications_tab.dart';
import 'payments_tab.dart';
import 'profile_tab.dart';

class PortalShell extends StatefulWidget {
  const PortalShell({super.key});

  @override
  State<PortalShell> createState() => _PortalShellState();
}

class _PortalShellState extends State<PortalShell> {
  PortalSection _section = PortalSection.home;
  String _orgName = 'Organization';
  String _userId = '';
  Map<PortalSection, int> _sectionCounts = {};
  int _refreshToken = 0;
  bool _sidebarOpen = true;
  DateTime _now = DateTime.now();
  Timer? _clockTimer;
  StreamSubscription<SocketEvent>? _socketSub;
  StreamSubscription<int>? _pollSub;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    _bootstrap();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _socketSub?.cancel();
    _pollSub?.cancel();
    PortalRefreshService.instance.stop();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    final userDataStr = prefs.getString('userData');
    if (userDataStr != null) {
      final userData = jsonDecode(userDataStr) as Map<String, dynamic>;
      final id = (userData['userId'] ??
              userData['id'] ??
              userData['UserId'] ??
              '')
          .toString();
      setState(() {
        _userId = id;
        _orgName = userData['organizationName'] ??
            userData['fullName'] ??
            'Organization';
      });
      if (id.isNotEmpty) {
        SocketService.instance.connect(id);
      }
    }

    _socketSub = SocketService.instance.events.listen(_onSocketEvent);
    _pollSub = PortalRefreshService.instance.ticks.listen((_) => _refreshAll());
    PortalRefreshService.instance.start();

    await _loadSectionCounts();
  }

  Future<void> _loadSectionCounts() async {
    try {
      final notificationItems = await ApiConfig.getNotifications();
      final counts = <PortalSection, int>{};
      for (final n in notificationItems) {
        if (n['isRead'] == true) continue;
        final section = _notificationSection(n);
        counts[section] = (counts[section] ?? 0) + 1;
      }
      if (mounted) setState(() => _sectionCounts = counts);
    } catch (_) {}
  }

  PortalSection _notificationSection(Map<String, dynamic> n) {
    final title = (n['title'] ?? n['Title'] ?? '').toString().toLowerCase();
    final msg = (n['message'] ?? n['Message'] ?? '').toString().toLowerCase();
    final text = '$title $msg';
    if (text.contains('booking')) return PortalSection.bookings;
    if (text.contains('donation')) return PortalSection.donations;
    if (text.contains('campaign')) return PortalSection.campaigns;
    if (text.contains('message') || text.contains('chat')) return PortalSection.chat;
    if (text.contains('payment')) return PortalSection.payments;
    return PortalSection.notifications;
  }

  void _playNotificationSound() async {
    try {
      await Process.run('afplay', ['/System/Library/Sounds/Ping.aiff']);
    } catch (_) {}
  }

  void _refreshAll() {
    if (mounted) setState(() => _refreshToken++);
  }

  void _onSocketEvent(SocketEvent event) {
    if (!mounted) return;
    _refreshAll();

    final snackText = switch (event.name) {
      'newBookingRequest' => 'New booking request received',
      'newDonationOffer' => 'New donation offer received',
      'paymentReceived' => 'Payment received',
      'inventoryUpdated' => 'Inventory updated',
      'newNotification' => 'New notification',
      'newMessage' => 'New message received',
      'newCampaign' => 'New campaign activity',
      'donationStatusUpdated' => 'Donation status updated',
      'bookingApproved' => 'Booking approved',
      'bookingRejected' => 'Booking rejected',
      _ => null,
    };

    if (snackText != null) {
      _playNotificationSound();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(snackText),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    }

    const countEvents = {
      'newNotification', 'newBookingRequest', 'newDonationOffer',
      'paymentReceived', 'newMessage', 'newCampaign',
      'donationStatusUpdated', 'bookingApproved', 'bookingRejected',
    };
    if (countEvents.contains(event.name)) {
      _loadSectionCounts();
    }
  }

  Future<void> _handleLogout() async {
    PortalRefreshService.instance.stop();
    SocketService.instance.disconnect();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('authToken');
    await prefs.remove('userData');
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  void _onSectionCountsChanged(Map<PortalSection, int> counts) {
    if (mounted) setState(() => _sectionCounts = counts);
  }

  void _toggleSidebar() {
    setState(() => _sidebarOpen = !_sidebarOpen);
  }



  Widget _buildContent() {
    final key = ValueKey('$_section-$_refreshToken');
    switch (_section) {
      case PortalSection.home:
        return HomeTab(
          userId: _userId,
          onNavigate: (section) => setState(() => _section = section),
        );
      case PortalSection.inventory:
        return InventoryTab(key: key);
      case PortalSection.donations:
        return DonationsTab(key: key);
      case PortalSection.bookings:
        return BookingsTab(key: key, userId: _userId);
      case PortalSection.campaigns:
        return CampaignsTab(key: key);
      case PortalSection.chat:
        return ChatTab(key: key, userId: _userId);
      case PortalSection.notifications:
        return NotificationsTab(
          key: key,
          onCountsChanged: _onSectionCountsChanged,
          onNavigate: (section) => setState(() => _section = section),
        );
      case PortalSection.payments:
        return PaymentsTab(key: key);
      case PortalSection.profile:
        return ProfileTab(key: key, userId: _userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 1100;
          final isCompact = constraints.maxWidth < 900;

              if (isCompact) {
            return Stack(
              children: [
                _buildMainContent(isCompact),
                if (_sidebarOpen)
                  Positioned.fill(
                    child: _CompactSidebarOverlay(
                      selected: _section,
                      onSelect: (s) {
                        setState(() => _section = s);
                        _toggleSidebar();
                      },
                      orgName: _orgName,
                      sectionCounts: _sectionCounts,
                      onLogout: _handleLogout,
                      onClose: _toggleSidebar,
                    ),
                  ),
              ],
            );
          }

          return Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                width: _sidebarOpen ? 248 : 0,
                child: _sidebarOpen
                    ? PortalSidebar(
                        selected: _section,
                        onSelect: (s) {
                          setState(() => _section = s);
                          if (!isWide) _toggleSidebar();
                        },
                        orgName: _orgName,
                        sectionCounts: _sectionCounts,
                        onLogout: _handleLogout,
                      )
                    : const SizedBox.shrink(),
              ),
              Expanded(child: _buildMainContent(isCompact)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMainContent(bool isCompact) {
    return Padding(
      padding: EdgeInsets.fromLTRB(4, 12, isCompact ? 4 : 12, 12),
      child: Column(
        children: [
          _buildTopBar(isCompact),
          const SizedBox(height: 12),
          Expanded(child: _buildContent()),
        ],
      ),
    );
  }

  Widget _buildTopBar(bool isCompact) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 16 : 24,
        vertical: isCompact ? 10 : 14,
      ),
      decoration: BoxDecoration(
        color: AppColors.cardBackground.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 24,
            spreadRadius: -4,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          if (isCompact || !_sidebarOpen)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _toggleSidebar,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.menu_rounded,
                      size: 20,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
          (() {
            final activeItem = PortalSidebar.items.firstWhere((i) => i.section == _section);
            return activeItem.svgAsset != null
                ? SvgPicture.asset(
                    activeItem.svgAsset!,
                    width: 22,
                    height: 22,
                    colorFilter: const ColorFilter.mode(
                      AppColors.textPrimary,
                      BlendMode.srcIn,
                    ),
                  )
                : Icon(
                    activeItem.icon,
                    size: 22,
                    color: AppColors.textPrimary,
                  );
          })(),
          const SizedBox(width: 8),
          Text(
            PortalSidebar.items
                .firstWhere((i) => i.section == _section)
                .label,
            style: TextStyle(
              fontSize: isCompact ? 16 : 18,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const Spacer(),
          Text(
            '${_twoDigit(_now.hour)}:${_twoDigit(_now.minute)}:${_twoDigit(_now.second)}',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              fontFamily: 'monospace',
              letterSpacing: 3,
              color: const Color(0xFFFF1744),
              shadows: [
                Shadow(
                  color: const Color(0xFFFF1744).withValues(alpha: 0.6),
                  blurRadius: 12,
                ),
                Shadow(
                  color: const Color(0xFFFF1744).withValues(alpha: 0.3),
                  blurRadius: 24,
                ),
              ],
            ),
          ),
          const Spacer(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${_weekdayEn(_now.weekday)}, ${_twoDigit(_now.day)}/${_twoDigit(_now.month)}/${_now.year}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary.withValues(alpha: 0.9),
                  fontFamily: 'monospace',
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _nepaliDate(_now),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary.withValues(alpha: 0.8),
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: SocketService.instance.isConnected
                    ? [AppColors.success.withValues(alpha: 0.15), AppColors.success.withValues(alpha: 0.05)]
                    : [AppColors.error.withValues(alpha: 0.15), AppColors.error.withValues(alpha: 0.05)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (SocketService.instance.isConnected
                        ? AppColors.success
                        : AppColors.error)
                    .withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: SocketService.instance.isConnected
                        ? AppColors.success
                        : AppColors.error,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: (SocketService.instance.isConnected
                                ? AppColors.success
                                : AppColors.error)
                            .withValues(alpha: 0.6),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  SocketService.instance.isConnected ? 'Live' : 'Offline',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: SocketService.instance.isConnected
                        ? AppColors.success
                        : AppColors.error,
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

class _CompactSidebarOverlay extends StatelessWidget {
  const _CompactSidebarOverlay({
    required this.selected,
    required this.onSelect,
    required this.orgName,
    required this.sectionCounts,
    required this.onLogout,
    required this.onClose,
  });

  final PortalSection selected;
  final ValueChanged<PortalSection> onSelect;
  final String orgName;
  final Map<PortalSection, int> sectionCounts;
  final VoidCallback onLogout;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 260,
          child: PortalSidebar(
            selected: selected,
            onSelect: onSelect,
            orgName: orgName,
            sectionCounts: sectionCounts,
            onLogout: onLogout,
          ),
        ),
        Expanded(
          child: GestureDetector(
            onTap: onClose,
            child: Container(color: Colors.black.withValues(alpha: 0.4)),
          ),
        ),
      ],
    );
  }
}

String _twoDigit(int n) => n.toString().padLeft(2, '0');

String _weekdayEn(int weekday) {
  const d = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return d[weekday - 1];
}

String _nepaliDate(DateTime ad) {
  final bs = _adToBs(ad);
  return '${_bsWeekday(ad.weekday)}, ${_bsMonthEn(bs.month)} ${bs.day}, ${bs.year} BS';
}

({int year, int month, int day}) _adToBs(DateTime ad) {
  final refAd = DateTime(1943, 4, 14);
  final refBs = (year: 2000, month: 1, day: 1);

  if (ad.isBefore(refAd)) return (year: 0, month: 0, day: 0);

  int totalDays = ad.difference(refAd).inDays;

  for (int y = refBs.year;; y++) {
    final daysInYear = _bsYearDays(y);
    if (totalDays < daysInYear) {
      for (int m = 1; m <= 12; m++) {
        final daysInMonth = _bsMonthDays(y, m);
        if (totalDays < daysInMonth) {
          return (year: y, month: m, day: totalDays + 1);
        }
        totalDays -= daysInMonth;
      }
    }
    totalDays -= daysInYear;
  }
}

int _bsYearDays(int year) {
  int total = 0;
  for (int m = 1; m <= 12; m++) {
    total += _bsMonthDays(year, m);
  }
  return total;
}

const _nepaliMonths = [
  'Baisakh', 'Jestha', 'Ashad', 'Shrawan',
  'Bhadra', 'Ashwin', 'Kartik', 'Mangsir',
  'Poush', 'Magh', 'Falgun', 'Chaitra',
];

String _bsMonthEn(int month) => _nepaliMonths[month - 1];

String _bsWeekday(int adWeekday) {
  const d = ['Sombar', 'Mangalbar', 'Budhabar', 'Bihibar', 'Shukrabar', 'Sanibar', 'Aaitabar'];
  return d[adWeekday - 1];
}

int _bsMonthDays(int year, int month) {
  final idx = year - 2000;
  if (idx < 0 || idx >= _bsData.length) return 30;
  return _bsData[idx][month - 1];
}

const _bsData = [
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2000
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2001
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2002
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2003
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2004
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 30], // 2005
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2006
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2007
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2008
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2009
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2010
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2011
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2012
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2013
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2014
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 30], // 2015
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2016
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2017
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2018
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2019
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2020
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2021
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2022
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2023
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2024
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 30], // 2025
  [30, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31], // 2026
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2027
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2028
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2029
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2030
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2031
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2032
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2033
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2034
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2035
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2036
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2037
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2038
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2039
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2040
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2041
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2042
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2043
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2044
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2045
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2046
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2047
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2048
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2049
  [30, 32, 31, 32, 31, 30, 29, 30, 29, 30, 29, 31], // 2050
];

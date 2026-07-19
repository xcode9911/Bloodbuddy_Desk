import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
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
  int _unreadNotifications = 0;
  int _refreshToken = 0;
  bool _sidebarOpen = true;
  StreamSubscription<SocketEvent>? _socketSub;
  StreamSubscription<int>? _pollSub;

  @override
  void initState() {
    super.initState();
    _bootstrap();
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

    await _loadUnreadCount();
  }

  Future<void> _loadUnreadCount() async {
    try {
      final count = await ApiConfig.getUnreadNotificationCount();
      if (mounted) setState(() => _unreadNotifications = count);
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(snackText),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    }

    if (event.name == 'newNotification') {
      _loadUnreadCount();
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

  void _onUnreadChanged(int count) {
    if (mounted) setState(() => _unreadNotifications = count);
  }

  void _toggleSidebar() {
    setState(() => _sidebarOpen = !_sidebarOpen);
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _pollSub?.cancel();
    PortalRefreshService.instance.stop();
    super.dispose();
  }

  Widget _buildContent() {
    final key = ValueKey('$_section-$_refreshToken');
    switch (_section) {
      case PortalSection.home:
        return HomeTab(
          key: key,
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
          onUnreadChanged: _onUnreadChanged,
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
                      unreadNotifications: _unreadNotifications,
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
                        unreadNotifications: _unreadNotifications,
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
          IconButton(
            onPressed: _toggleSidebar,
            icon: Icon(
              _sidebarOpen ? Icons.menu_open_rounded : Icons.menu_rounded,
              size: 20,
            ),
            style: IconButton.styleFrom(
              foregroundColor: AppColors.textSecondary,
              backgroundColor: Colors.white.withValues(alpha: 0.04),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              PortalSidebar.items
                  .firstWhere((i) => i.section == _section)
                  .label,
              style: TextStyle(
                fontSize: isCompact ? 18 : 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
            ),
          ),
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
    required this.unreadNotifications,
    required this.onLogout,
    required this.onClose,
  });

  final PortalSection selected;
  final ValueChanged<PortalSection> onSelect;
  final String orgName;
  final int unreadNotifications;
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
            unreadNotifications: unreadNotifications,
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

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
      backgroundColor: const Color(0xFFF4F5F8),
      body: Row(
        children: [
          PortalSidebar(
            selected: _section,
            onSelect: (s) => setState(() => _section = s),
            orgName: _orgName,
            unreadNotifications: _unreadNotifications,
            onLogout: _handleLogout,
          ),
          Expanded(
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 18,
                  ),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE))),
                  ),
                  child: Row(
                    children: [
                      Text(
                        PortalSidebar.items
                            .firstWhere((i) => i.section == _section)
                            .label,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: SocketService.instance.isConnected
                              ? AppColors.success.withValues(alpha: 0.1)
                              : AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.circle,
                              size: 8,
                              color: SocketService.instance.isConnected
                                  ? AppColors.success
                                  : AppColors.error,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              SocketService.instance.isConnected
                                  ? 'Live'
                                  : 'Offline',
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
                ),
                Expanded(child: _buildContent()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

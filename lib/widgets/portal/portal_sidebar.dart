import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../constants/app_colors.dart';

enum PortalSection {
  home,
  inventory,
  donations,
  bookings,
  campaigns,
  chat,
  notifications,
  payments,
  profile,
}

class PortalNavItem {
  const PortalNavItem({
    required this.section,
    required this.label,
    required this.icon,
    this.svgAsset,
  });

  final PortalSection section;
  final String label;
  final IconData icon;
  final String? svgAsset;
}

class PortalSidebar extends StatelessWidget {
  const PortalSidebar({
    super.key,
    required this.selected,
    required this.onSelect,
    required this.orgName,
    required this.unreadNotifications,
    required this.onLogout,
  });

  final PortalSection selected;
  final ValueChanged<PortalSection> onSelect;
  final String orgName;
  final int unreadNotifications;
  final VoidCallback onLogout;

  static const items = [
    PortalNavItem(section: PortalSection.home, label: 'Dashboard', icon: Icons.dashboard_outlined),
    PortalNavItem(section: PortalSection.inventory, label: 'Inventory', icon: Icons.inventory_2_outlined, svgAsset: 'assets/images/add-inventory.svg'),
    PortalNavItem(section: PortalSection.donations, label: 'Donations', icon: Icons.bloodtype_outlined, svgAsset: 'assets/images/donation.svg'),
    PortalNavItem(section: PortalSection.bookings, label: 'Bookings', icon: Icons.calendar_month_outlined, svgAsset: 'assets/images/appointments.svg'),
    PortalNavItem(section: PortalSection.campaigns, label: 'Campaigns', icon: Icons.campaign_outlined, svgAsset: 'assets/images/camp.svg'),
    PortalNavItem(section: PortalSection.chat, label: 'Chat', icon: Icons.chat_bubble_outline_rounded),
    PortalNavItem(section: PortalSection.notifications, label: 'Notifications', icon: Icons.notifications_outlined),
    PortalNavItem(section: PortalSection.payments, label: 'Payments', icon: Icons.payments_outlined, svgAsset: 'assets/images/payment.svg'),
    PortalNavItem(section: PortalSection.profile, label: 'Profile', icon: Icons.business_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 248,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: Color(0xFFEEEEEE))),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset('assets/images/logo.png', width: 36, height: 36),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BloodBuddy',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        'Organization',
                        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: items.map((item) {
                final isSelected = item.section == selected;
                final showBadge = item.section == PortalSection.notifications &&
                    unreadNotifications > 0;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: isSelected
                        ? AppColors.primary.withValues(alpha: 0.08)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: () => onSelect(item.section),
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            if (item.svgAsset != null)
                              SvgPicture.asset(
                                item.svgAsset!,
                                width: 20,
                                height: 20,
                                colorFilter: ColorFilter.mode(
                                  isSelected
                                      ? AppColors.primary
                                      : AppColors.textSecondary,
                                  BlendMode.srcIn,
                                ),
                              )
                            else
                              Icon(
                                item.icon,
                                size: 20,
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.textSecondary,
                              ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: isSelected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (showBadge)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  unreadNotifications > 99
                                      ? '99+'
                                      : '$unreadNotifications',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  orgName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: onLogout,
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Logout'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    side: const BorderSide(color: Color(0xFFE5E5E5)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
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

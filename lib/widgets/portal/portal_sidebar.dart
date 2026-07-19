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
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
      child: SizedBox(
        width: 236,
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.cardBackground.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.06),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 40,
                spreadRadius: -8,
                offset: const Offset(8, 16),
              ),
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.08),
                blurRadius: 60,
                spreadRadius: -20,
                offset: const Offset(0, 20),
              ),
            ],
          ),
          child: Column(
            children: [
              _buildHeader(),
              Expanded(child: _buildNavList()),
              _buildFooter(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.04)),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.primary, AppColors.primaryDark],
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.4),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset('assets/images/logo.png',
                  width: 40, height: 40, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'BloodBuddy',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Organization',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary.withValues(alpha: 0.8),
                    letterSpacing: 0.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavList() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      children: items.map((item) {
        final isSelected = item.section == selected;
        final showBadge = item.section == PortalSection.notifications &&
            unreadNotifications > 0;

        return Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: _NavItem(
            item: item,
            isSelected: isSelected,
            showBadge: showBadge,
            unreadCount: unreadNotifications,
            onTap: () => onSelect(item.section),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.04)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.success,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.success.withValues(alpha: 0.5),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  orgName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: OutlinedButton.icon(
              onPressed: onLogout,
              icon: const Icon(Icons.logout_rounded, size: 16),
              label: const Text('Logout', style: TextStyle(fontSize: 13)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
                side: BorderSide(
                  color: Colors.white.withValues(alpha: 0.08),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.item,
    required this.isSelected,
    required this.showBadge,
    required this.unreadCount,
    required this.onTap,
  });

  final PortalNavItem item;
  final bool isSelected;
  final bool showBadge;
  final int unreadCount;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isSelected = widget.isSelected;
    final showBadge = widget.showBadge;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: isSelected
              ? const LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color(0x33D11B31),
                    Color(0x0DD11B31),
                  ],
                )
              : null,
          color: !isSelected && _isHovered
              ? Colors.white.withValues(alpha: 0.04)
              : Colors.transparent,
        ),
        child: Stack(
          children: [
            if (isSelected)
              Positioned(
                left: 0,
                top: 6,
                bottom: 6,
                child: Container(
                  width: 3,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [AppColors.primaryLight, AppColors.primary],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.5),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    _buildIcon(item, isSelected),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected
                              ? AppColors.primary
                              : _isHovered
                                  ? AppColors.textPrimary
                                  : AppColors.textPrimary
                                      .withValues(alpha: 0.75),
                          letterSpacing: -0.1,
                        ),
                      ),
                    ),
                    if (showBadge)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [AppColors.primary, AppColors.primaryDark],
                          ),
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.4),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          widget.unreadCount > 99
                              ? '99+'
                              : '${widget.unreadCount}',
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
          ],
        ),
      ),
    );
  }

  Widget _buildIcon(PortalNavItem item, bool isSelected) {
    final iconColor = isSelected
        ? AppColors.primary
        : _isHovered
            ? AppColors.textPrimary
            : AppColors.textSecondary;

    final icon = item.svgAsset != null
        ? SvgPicture.asset(
            item.svgAsset!,
            width: 20,
            height: 20,
            colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
          )
        : Icon(item.icon, size: 20, color: iconColor);

    if (!isSelected) return icon;

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: icon,
    );
  }
}

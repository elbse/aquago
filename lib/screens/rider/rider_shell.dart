import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';

import '../../widgets/bottom_nav_bar.dart';
import '../../widgets/role_shell.dart';
import '../customer/notification_settings_screen.dart';
import 'assigned_deliveries_screen.dart';
import 'delivery_history_screen.dart';
import 'rider_home_screen.dart';
import 'rider_profile_screen.dart';
import '../../core/utils/notification_dialog.dart';
import '../../services/live_tracking_service.dart';
import '../../widgets/app_dialog.dart';

class RiderShell extends StatefulWidget {
  const RiderShell({super.key});

  @override
  State<RiderShell> createState() => _RiderShellState();
}

class _RiderShellState extends State<RiderShell> {
  bool _consentShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showConsent());
  }

  Future<void> _showConsent() async {
    if (_consentShown || LiveTrackingService.instance.consentGiven) return;
    _consentShown = true;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AppMessageDialog(
        tone: DialogTone.info,
        icon: LucideIcons.mapPin,
        title: 'Share live location?',
        message:
            'Your location is shared with the customer you are delivering to '
            'and the owner, only while an order is out for delivery.',
        primaryLabel: 'Enable',
        onPrimary: () => Navigator.of(context).pop(true),
        secondaryLabel: 'Not now',
        onSecondary: () => Navigator.of(context).pop(false),
      ),
    );
    if (confirmed == true && mounted) {
      final enabled = await LiveTrackingService.instance.enable();
      if (mounted && !enabled) {
        showNotification(
          context,
          'Location is off. Enable GPS and permission to share it.',
          title: 'Location unavailable',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RoleShell(
      onBellTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const NotificationSettingsScreen(),
        ),
      ),
      pages: const [
        RiderHomeScreen(),
        AssignedDeliveriesScreen(),
        DeliveryHistoryScreen(),
        RiderProfileScreen(),
      ],
      items: const [
        NavItem(LucideIcons.house, LucideIcons.house, 'Home'),
        NavItem(LucideIcons.truck, LucideIcons.truck, 'Deliveries'),
        NavItem(LucideIcons.history, LucideIcons.history, 'History'),
        NavItem(LucideIcons.userRound, LucideIcons.userRound, 'Profile'),
      ],
    );
  }
}

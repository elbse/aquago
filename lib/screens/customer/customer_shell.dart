import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../widgets/bottom_nav_bar.dart';
import '../../widgets/role_shell.dart';
import 'customer_home_screen.dart';
import 'customer_profile_screen.dart';
import 'notification_settings_screen.dart';
import 'order_history_screen.dart';
import 'tracking_screen.dart';

class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key});

  @override
  Widget build(BuildContext context) {
    return RoleShell(
      onBellTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const NotificationSettingsScreen(),
        ),
      ),
      pages: const [
        CustomerHomeScreen(),
        OrderHistoryScreen(),
        TrackingScreen(),
        CustomerProfileScreen(),
      ],
      items: const [
        NavItem(LucideIcons.house, LucideIcons.house, 'Home'),
        NavItem(
          LucideIcons.receiptText,
          LucideIcons.receiptText,
          'Orders',
        ),
        NavItem(LucideIcons.mapPin, LucideIcons.mapPin, 'Track'),
        NavItem(LucideIcons.userRound, LucideIcons.userRound, 'Profile'),
      ],
    );
  }
}

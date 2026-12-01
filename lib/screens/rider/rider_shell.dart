import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../widgets/bottom_nav_bar.dart';
import '../../widgets/role_shell.dart';
import '../customer/notification_settings_screen.dart';
import 'assigned_deliveries_screen.dart';
import 'delivery_history_screen.dart';
import 'rider_home_screen.dart';
import 'rider_profile_screen.dart';

class RiderShell extends StatelessWidget {
  const RiderShell({super.key});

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
        NavItem(
          LucideIcons.truck,
          LucideIcons.truck,
          'Deliveries',
        ),
        NavItem(LucideIcons.history, LucideIcons.history, 'History'),
        NavItem(LucideIcons.userRound, LucideIcons.userRound, 'Profile'),
      ],
    );
  }
}

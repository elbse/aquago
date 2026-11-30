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
        NavItem(Icons.home_outlined, Icons.home_rounded, 'Home'),
        NavItem(
          Icons.receipt_long_outlined,
          Icons.receipt_long_rounded,
          'Orders',
        ),
        NavItem(Icons.location_on_outlined, Icons.location_on_rounded, 'Track'),
        NavItem(Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
      ],
    );
  }
}

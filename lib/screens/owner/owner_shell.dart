import 'package:material_ui/material_ui.dart';

import '../../widgets/bottom_nav_bar.dart';
import '../../widgets/role_shell.dart';
import 'customer_management_screen.dart';
import 'order_management_screen.dart';
import 'owner_dashboard_screen.dart';
import 'owner_settings_screen.dart';
import 'reports_screen.dart';
import 'dispatch_board_screen.dart';
import '../customer/notification_settings_screen.dart';

class OwnerShell extends StatelessWidget {
  const OwnerShell({super.key});

  @override
  Widget build(BuildContext context) {
    return RoleShell(
      pages: [
        const OwnerDashboardScreen(),
        OrderManagementScreen(
          onOpenDispatch: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const DispatchBoardScreen(),
            ),
          ),
        ),
        const CustomerManagementScreen(),
        const ReportsScreen(),
        const OwnerSettingsScreen(),
      ],
      ownerMode: true,
      onBellTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const NotificationSettingsScreen(),
        ),
      ),
      items: const [
        NavItem(Icons.dashboard_outlined, Icons.dashboard_rounded, 'Dashboard'),
        NavItem(
          Icons.receipt_long_outlined,
          Icons.receipt_long_rounded,
          'Orders',
        ),
        NavItem(
          Icons.people_outline_rounded,
          Icons.people_rounded,
          'Customers',
        ),
        NavItem(Icons.bar_chart_outlined, Icons.bar_chart_rounded, 'Reports'),
        NavItem(Icons.settings_outlined, Icons.settings_rounded, 'Profile'),
      ],
    );
  }
}

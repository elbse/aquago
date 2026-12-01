import 'package:lucide_icons_flutter/lucide_icons.dart';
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
        NavItem(LucideIcons.layoutDashboard, LucideIcons.layoutDashboard, 'Dashboard'),
        NavItem(
          LucideIcons.receiptText,
          LucideIcons.receiptText,
          'Orders',
        ),
        NavItem(
          LucideIcons.usersRound,
          LucideIcons.usersRound,
          'Customers',
        ),
        NavItem(LucideIcons.chartNoAxesColumn, LucideIcons.chartColumn, 'Reports'),
        NavItem(LucideIcons.settings, LucideIcons.settings, 'Profile'),
      ],
    );
  }
}

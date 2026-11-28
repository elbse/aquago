import 'package:flutter/material.dart';

import '../../widgets/bottom_nav_bar.dart';
import '../../widgets/role_shell.dart';
import 'assigned_deliveries_screen.dart';
import 'delivery_history_screen.dart';
import 'rider_home_screen.dart';
import 'rider_profile_screen.dart';

class RiderShell extends StatelessWidget {
  const RiderShell({super.key});

  @override
  Widget build(BuildContext context) {
    return const RoleShell(
      pages: [
        RiderHomeScreen(),
        AssignedDeliveriesScreen(),
        DeliveryHistoryScreen(),
        RiderProfileScreen(),
      ],
      items: [
        NavItem(Icons.home_outlined, Icons.home_rounded, 'Home'),
        NavItem(
          Icons.local_shipping_outlined,
          Icons.local_shipping_rounded,
          'Deliveries',
        ),
        NavItem(Icons.history_rounded, Icons.history_rounded, 'History'),
        NavItem(Icons.person_outline_rounded, Icons.person_rounded, 'Profile'),
      ],
    );
  }
}

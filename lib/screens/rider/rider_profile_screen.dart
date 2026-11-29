import 'package:flutter/material.dart';

import '../../core/theme/text_styles.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/settings_row.dart';
import '../shared/account_settings_screen.dart';
import 'assigned_station_screen.dart';
import 'rider_contact_screen.dart';
import '../../services/user_settings_service.dart';
import '../../services/station_settings_service.dart';

class RiderProfileScreen extends StatelessWidget {
  const RiderProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        AppStore.instance,
        UserSettingsService.instance,
        StationSettingsService.instance,
      ]),
      builder: (context, _) {
        final profile = AppStore.instance.currentUserProfile;
        final name = profile?.displayName ?? 'there';
        final phone = profile?.phone ?? '';
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const PageTitle('Profile'),
            Center(
              child: Column(
                children: [
                  InitialsAvatar(name, size: 76, filled: true),
                  const SizedBox(height: 12),
                  Text(name, style: context.tBig),
                  Text('Delivery rider · $phone', style: context.tBody),
                  Text(profile?.email ?? '', style: context.tBody),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SettingsGroup(
              children: [
                SettingsRow(
                  icon: Icons.storefront_outlined,
                  title: 'Assigned station',
                  value: StationSettingsService.instance.settings.name,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AssignedStationScreen(),
                    ),
                  ),
                ),
                SettingsRow(
                  icon: Icons.phone_outlined,
                  title: 'Contact details',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RiderContactScreen(),
                    ),
                  ),
                ),
                SettingsRow(
                  icon: Icons.manage_accounts_outlined,
                  title: 'Account settings',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AccountSettingsScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            CustomButton(
              label: 'Log out',
              isOutlined: true,
              icon: Icons.logout_rounded,
              onPressed: () => logout(context),
            ),
          ],
        );
      },
    );
  }
}

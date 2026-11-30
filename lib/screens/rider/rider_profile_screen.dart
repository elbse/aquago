import 'package:material_ui/material_ui.dart';

import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/profile_header.dart';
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
        final email = profile?.email ?? '';
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            ProfileHeader(
              title: 'Profile',
              name: name,
              chips: [
                const ProfileHeaderChip(
                  Icons.delivery_dining_rounded,
                  'Delivery rider',
                ),
                if (phone.isNotEmpty)
                  ProfileHeaderChip(Icons.phone_outlined, phone),
                if (email.isNotEmpty)
                  ProfileHeaderChip(Icons.mail_outline_rounded, email),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Column(
                children: [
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
              ),
            ),
          ],
        );
      },
    );
  }
}
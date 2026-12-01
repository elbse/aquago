import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/profile_header.dart';
import '../../widgets/settings_row.dart';
import '../shared/account_settings_screen.dart';
import 'saved_addresses_screen.dart';
import 'payment_preferences_screen.dart';
import 'notification_settings_screen.dart';
import '../../services/user_settings_service.dart';

class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({super.key});

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        AppStore.instance,
        UserSettingsService.instance,
      ]),
      builder: (context, _) {
        final profile = AppStore.instance.currentUserProfile;
        final name = profile?.displayName ?? 'there';
        final phone = profile?.phone.isNotEmpty == true ? profile!.phone : '';
        final email = profile?.email.isNotEmpty == true ? profile!.email : '';
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            ProfileHeader(
              title: 'Profile',
              name: name,
              chips: [
                if (phone.isNotEmpty)
                  ProfileHeaderChip(LucideIcons.phone, phone),
                if (email.isNotEmpty)
                  ProfileHeaderChip(LucideIcons.mail, email),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              child: Column(
                children: [
                  SettingsGroup(
                    children: [
                      SettingsRow(
                        icon: LucideIcons.mapPin,
                        title: 'Saved addresses',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SavedAddressesScreen(),
                          ),
                        ),
                      ),
                      SettingsRow(
                        icon: LucideIcons.walletCards,
                        title: 'Payment preferences',
                        value: profile?.defaultPayment == 'gcash'
                            ? 'GCash'
                            : 'Cash',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const PaymentPreferencesScreen(),
                          ),
                        ),
                      ),
                      SettingsRow(
                        icon: LucideIcons.userRoundCog,
                        title: 'Account settings',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AccountSettingsScreen(),
                          ),
                        ),
                      ),
                      SettingsRow(
                        icon: LucideIcons.bell,
                        title: 'Notifications',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const NotificationSettingsScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  CustomButton(
                    label: 'Log out',
                    isOutlined: true,
                    icon: LucideIcons.logOut,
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
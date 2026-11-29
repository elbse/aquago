import 'package:flutter/material.dart';

import '../../core/theme/text_styles.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/section_header.dart';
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
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const PageTitle('Profile'),
            Center(
              child: Column(
                children: [
                  InitialsAvatar(name, size: 76, filled: true),
                  const SizedBox(height: 12),
                  Text(name, style: context.tBig),
                  Text('$phone · $email', style: context.tBody),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SettingsGroup(
              children: [
                SettingsRow(
                  icon: Icons.place_outlined,
                  title: 'Saved addresses',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SavedAddressesScreen(),
                    ),
                  ),
                ),
                SettingsRow(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Payment preferences',
                  value: profile?.defaultPayment == 'gcash' ? 'GCash' : 'Cash',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const PaymentPreferencesScreen(),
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
                SettingsRow(
                  icon: Icons.notifications_none_rounded,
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
              icon: Icons.logout_rounded,
              onPressed: () => logout(context),
            ),
          ],
        );
      },
    );
  }
}

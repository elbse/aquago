import 'package:flutter/material.dart';

import '../../core/theme/text_styles.dart';
import '../../core/utils/navigation.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/settings_row.dart';

class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({super.key});

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  bool _notifications = true;

  @override
  Widget build(BuildContext context) {
    void soon(String name) =>
        showToast(context, '$name arrives with the next update.');

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const PageTitle('Profile'),
        Center(
          child: Column(
            children: [
              const InitialsAvatar('Maria Santos', size: 76, filled: true),
              const SizedBox(height: 12),
              Text('Maria Santos', style: context.tBig),
              Text('0917 123 4567 · maria@email.com', style: context.tBody),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SettingsGroup(
          children: [
            SettingsRow(
              icon: Icons.place_outlined,
              title: 'Saved addresses',
              onTap: () => soon('Saved addresses'),
            ),
            SettingsRow(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Payment preferences',
              value: 'Cash',
              onTap: () => soon('Payment preferences'),
            ),
            SettingsRow(
              icon: Icons.manage_accounts_outlined,
              title: 'Account settings',
              onTap: () => soon('Account settings'),
            ),
            SettingsRow(
              icon: Icons.notifications_none_rounded,
              title: 'Notifications',
              trailing: Switch(
                value: _notifications,
                onChanged: (v) => setState(() => _notifications = v),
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
  }
}

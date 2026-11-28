import 'package:flutter/material.dart';

import '../../core/theme/text_styles.dart';
import '../../core/utils/navigation.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/initials_avatar.dart';
import '../../widgets/section_header.dart';
import '../../widgets/settings_row.dart';

class RiderProfileScreen extends StatelessWidget {
  const RiderProfileScreen({super.key});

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
              const InitialsAvatar('Ramon Garcia', size: 76, filled: true),
              const SizedBox(height: 12),
              Text('Ramon Garcia', style: context.tBig),
              Text('Delivery rider · 0926 410 8823', style: context.tBody),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SettingsGroup(
          children: [
            SettingsRow(
              icon: Icons.storefront_outlined,
              title: 'Assigned station',
              value: 'BlueDrop',
              onTap: () => soon('Station details'),
            ),
            SettingsRow(
              icon: Icons.phone_outlined,
              title: 'Contact details',
              onTap: () => soon('Contact details'),
            ),
            SettingsRow(
              icon: Icons.manage_accounts_outlined,
              title: 'Account settings',
              onTap: () => soon('Account settings'),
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

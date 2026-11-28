import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../models/product.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/settings_row.dart';

class OwnerSettingsScreen extends StatelessWidget {
  const OwnerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void soon(String name) => showToast(
      context,
      '$name can be edited once data is saved to a backend.',
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        const PageTitle('Station profile'),
        AppCard(
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BlueDrop Water Station',
                      style: context.tTitle.copyWith(fontSize: 16),
                    ),
                    Text(
                      '0917 555 0101 · Open 7:00 AM–7:00 PM',
                      style: context.tBody,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SectionHeader('Business settings'),
        SettingsGroup(
          children: [
            SettingsRow(
              icon: Icons.storefront_outlined,
              title: 'Station information',
              onTap: () => soon('Station information'),
            ),
            SettingsRow(
              icon: Icons.schedule_rounded,
              title: 'Operating hours',
              value: '7 AM–7 PM',
              onTap: () => soon('Operating hours'),
            ),
            SettingsRow(
              icon: Icons.sell_outlined,
              title: 'Product pricing',
              value: 'Refill ${peso(kProducts.first.price)}',
              onTap: () => soon('Product pricing'),
            ),
            SettingsRow(
              icon: Icons.local_shipping_outlined,
              title: 'Delivery fee settings',
              value: peso(kDeliveryFee),
              onTap: () => soon('Delivery fee'),
            ),
            SettingsRow(
              icon: Icons.groups_outlined,
              title: 'Staff management',
              onTap: () => soon('Staff management'),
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

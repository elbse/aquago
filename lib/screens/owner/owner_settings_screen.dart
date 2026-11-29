import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/product.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/section_header.dart';
import '../../widgets/settings_row.dart';
import '../shared/account_settings_screen.dart';
import 'station_information_screen.dart';
import 'operating_hours_screen.dart';
import 'product_pricing_screen.dart';
import 'delivery_fee_settings_screen.dart';
import 'staff_management_screen.dart';
import '../../services/station_settings_service.dart';
import '../../services/user_settings_service.dart';
import '../../widgets/initials_avatar.dart';

class OwnerSettingsScreen extends StatelessWidget {
  const OwnerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        AppStore.instance,
        StationSettingsService.instance,
        UserSettingsService.instance,
      ]),
      builder: (context, _) {
        final station = StationSettingsService.instance.settings;
        final profile = AppStore.instance.currentUserProfile;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const PageTitle('Station profile'),
            if (profile != null)
              AppCard(
                child: Row(
                  children: [
                    InitialsAvatar(profile.displayName, size: 52, filled: true),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.displayName,
                            style: context.tTitle.copyWith(fontSize: 16),
                          ),
                          Text(
                            [
                              if (profile.phone.isNotEmpty) profile.phone,
                              if (profile.email.isNotEmpty) profile.email,
                            ].join(' · '),
                            style: context.tBody,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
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
                          station.name,
                          style: context.tTitle.copyWith(fontSize: 16),
                        ),
                        Text(
                          '${station.phone.isEmpty ? 'Phone not set' : station.phone} · ${station.hoursLabel(DateTime.now())}',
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
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const StationInformationScreen(),
                    ),
                  ),
                ),
                SettingsRow(
                  icon: Icons.schedule_rounded,
                  title: 'Operating hours',
                  value: '7 AM–7 PM',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const OperatingHoursScreen(),
                    ),
                  ),
                ),
                SettingsRow(
                  icon: Icons.sell_outlined,
                  title: 'Product pricing',
                  value:
                      'Refill ${peso(station.products.isEmpty ? kProducts.first.price : station.products.first.price)}',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ProductPricingScreen(),
                    ),
                  ),
                ),
                SettingsRow(
                  icon: Icons.local_shipping_outlined,
                  title: 'Delivery fee settings',
                  value: peso(station.deliveryFee),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const DeliveryFeeSettingsScreen(),
                    ),
                  ),
                ),
                SettingsRow(
                  icon: Icons.groups_outlined,
                  title: 'Staff management',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const StaffManagementScreen(),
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

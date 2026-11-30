import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/product.dart';
import '../../widgets/app_card.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/profile_header.dart';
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
          padding: EdgeInsets.zero,
          children: [
            if (profile != null)
              ProfileHeader(
                title: 'Station profile',
                name: profile.displayName,
                chips: [
                  if (profile.phone.isNotEmpty)
                    ProfileHeaderChip(Icons.phone_outlined, profile.phone),
                  if (profile.email.isNotEmpty)
                    ProfileHeaderChip(
                      Icons.mail_outline_rounded,
                      profile.email,
                    ),
                ],
              )
            else
              const SafeArea(
                bottom: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: PageTitle('Station profile'),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
              ),
            ),
          ],
        );
      },
    );
  }
}
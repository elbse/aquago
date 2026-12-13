import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;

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
import 'gallon_tracking_screen.dart';
import 'gcash_settings_screen.dart';
import '../../services/gcash_settings_service.dart';
import '../../services/station_settings_service.dart';
import '../../services/user_settings_service.dart';

/// Asks for the container overdue days. It owns its text controller, so
/// the controller lives until the dialog has finished closing.
class _OverdueDaysDialog extends StatefulWidget {
  const _OverdueDaysDialog({required this.initial});

  final int initial;

  @override
  State<_OverdueDaysDialog> createState() => _OverdueDaysDialogState();
}

class _OverdueDaysDialogState extends State<_OverdueDaysDialog> {
  late final _controller = TextEditingController(text: '${widget.initial}');
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final days = int.tryParse(_controller.text.trim());
    if (days == null || days < 1 || days > 365) {
      setState(() => _error = 'Enter a number from 1 to 365');
      return;
    }
    Navigator.of(context).pop(days);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Container overdue days'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Customers who hold station containers for more than this many '
            'days appear as overdue in the gallon tracking screen.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Days',
              suffixText: 'days',
              errorText: _error,
            ),
            autofocus: true,
            onChanged: (_) {
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}

class OwnerSettingsScreen extends StatefulWidget {
  const OwnerSettingsScreen({super.key});

  @override
  State<OwnerSettingsScreen> createState() => _OwnerSettingsScreenState();
}

class _OwnerSettingsScreenState extends State<OwnerSettingsScreen> {
  Future<void> _editOverdueDays(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final current =
        StationSettingsService.instance.settings.containerOverdueDays;
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _OverdueDaysDialog(initial: current),
    );
    if (result == null || result == current) return;
    final service = StationSettingsService.instance;
    try {
      await service.save(service.settings.copyWith(containerOverdueDays: result));
      messenger.showSnackBar(
        SnackBar(content: Text('Overdue days set to $result')),
      );
    } catch (e) {
      final message = e is FirebaseException && e.code == 'permission-denied'
          ? 'Not allowed to change station settings.'
          : 'Could not save. Check your connection and try again.';
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        AppStore.instance,
        StationSettingsService.instance,
        UserSettingsService.instance,
        GcashSettingsService.instance,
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
                    ProfileHeaderChip(LucideIcons.phone, profile.phone),
                  if (profile.email.isNotEmpty)
                    ProfileHeaderChip(
                      LucideIcons.mail,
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
                            LucideIcons.store,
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
                  const SectionHeader('Container inventory'),
                  SettingsGroup(
                    children: [
                      SettingsRow(
                        icon: LucideIcons.package,
                        title: 'Gallon tracking',
                        value:
                            '${AppStore.instance.totalContainers} total · ${AppStore.instance.availableContainers} available',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const GallonTrackingScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SectionHeader('Business settings'),
                  SettingsGroup(
                    children: [
                      SettingsRow(
                        icon: LucideIcons.store,
                        title: 'Station information',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const StationInformationScreen(),
                          ),
                        ),
                      ),
                      SettingsRow(
                        icon: LucideIcons.clock,
                        title: 'Operating hours',
                        value: '7 AM–7 PM',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const OperatingHoursScreen(),
                          ),
                        ),
                      ),
                      SettingsRow(
                        icon: LucideIcons.tag,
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
                        icon: LucideIcons.truck,
                        title: 'Delivery fee settings',
                        value: peso(station.deliveryFee),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const DeliveryFeeSettingsScreen(),
                          ),
                        ),
                      ),
                      SettingsRow(
                        icon: LucideIcons.qrCode,
                        title: 'GCash QR payment',
                        value: GcashSettingsService.instance.settings.isReady
                            ? 'Set up'
                            : 'Not set',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const GcashSettingsScreen(),
                          ),
                        ),
                      ),
                      SettingsRow(
                        icon: LucideIcons.usersRound,
                        title: 'Staff management',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const StaffManagementScreen(),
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
                        icon: LucideIcons.clock4,
                        title: 'Container overdue days',
                        value:
                            '${StationSettingsService.instance.settings.containerOverdueDays} days',
                        onTap: () => _editOverdueDays(context),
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

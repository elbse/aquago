import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../core/utils/navigation.dart';
import '../../data/app_store.dart';
import '../../models/order.dart';
import '../../services/gcash_settings_service.dart';
import '../../services/station_settings_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/choice_tile.dart';
import '../../widgets/qty_stepper.dart';
import '../../widgets/section_header.dart';
import 'gcash_payment_screen.dart';
import 'order_confirmation_screen.dart';
import 'order_form_sections.dart';

/// Lets a customer ask a rider to collect the station's empty containers,
/// for the station's pickup fee.
class PickupRequestScreen extends StatefulWidget {
  const PickupRequestScreen({super.key});

  @override
  State<PickupRequestScreen> createState() => _PickupRequestScreenState();
}

class _PickupRequestScreenState extends State<PickupRequestScreen> {
  late final TextEditingController _address;
  PaymentMethod _payment = PaymentMethod.cash;
  LatLng? _pin;
  int? _quantity;
  DateTime? _date;
  DateTime? _slotStart;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final profile = AppStore.instance.currentUserProfile;
    _address = TextEditingController(text: profile?.address ?? '');
    _payment = profile?.defaultPayment == 'gcash'
        ? PaymentMethod.gcash
        : PaymentMethod.cash;
  }

  /// GCash needs the station's QR code and something to pay; otherwise
  /// the request is cash.
  bool get _gcashReady =>
      GcashSettingsService.instance.settings.isReady &&
      StationSettingsService.instance.settings.pickupFee > 0;
  PaymentMethod get _effectivePayment =>
      _gcashReady ? _payment : PaymentMethod.cash;

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _submit(DeliveryScheduler scheduler, int held) async {
    if (_submitting) return;
    final quantity = (_quantity ?? held).clamp(1, held);
    if (_address.text.trim().isEmpty) {
      showToast(context, 'Enter a pickup address.');
      return;
    }
    final day = scheduler.effectiveDate(_date);
    final slot = day == null ? null : scheduler.effectiveSlot(day, _slotStart);
    if (day == null || slot == null) {
      showToast(context, 'Choose a date and time when the station is open.');
      return;
    }
    setState(() => _submitting = true);
    try {
      final order = await AppStore.instance.requestEmptyPickup(
        quantity: quantity,
        address: _address.text.trim(),
        schedule: scheduler.label(day, slot),
        payment: _effectivePayment,
        scheduledStart: slot.start,
        deliveryLat: _pin?.latitude,
        deliveryLng: _pin?.longitude,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => order.payment == PaymentMethod.gcash
              ? GcashPaymentScreen(order: order, afterOrder: true)
              : OrderConfirmationScreen(order: order),
        ),
      );
    } catch (error) {
      if (mounted) showToast(context, error.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return brandedForm(context, child: ListenableBuilder(
      listenable: Listenable.merge([
        AppStore.instance,
        StationSettingsService.instance,
        GcashSettingsService.instance,
      ]),
      builder: (context, _) {
        final settings = StationSettingsService.instance.settings;
        final held = AppStore.instance.myHeldContainers;
        final fee = settings.pickupFee;
        final scheduler = DeliveryScheduler(
          settings: settings,
          now: DateTime.now(),
        );
        final day = scheduler.effectiveDate(_date);
        final slot = day == null
            ? null
            : scheduler.effectiveSlot(day, _slotStart);
        final quantity = held < 1 ? 0 : (_quantity ?? held).clamp(1, held);
        final canSubmit = held > 0 && slot != null && !_submitting;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('Return empty containers'),
            backgroundColor: AppColors.background,
            surfaceTintColor: Colors.transparent,
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              const SectionHeader('Empties to return'),
              AppCard(
                child: held < 1
                    ? Row(
                        children: [
                          const Icon(
                            LucideIcons.circleCheck,
                            color: AppColors.success,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'You have no station containers to return.',
                              style: context.tBody,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  LucideIcons.packageOpen,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Empty containers',
                                      style: context.tTitle,
                                    ),
                                    Text(
                                      'You hold $held',
                                      style: context.tBody.copyWith(
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              QtyStepper(
                                value: quantity,
                                min: 1,
                                max: held,
                                onChanged: (value) =>
                                    setState(() => _quantity = value),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'A rider comes to collect them. The count updates '
                            'when the rider confirms how many were picked up.',
                            style: context.tBody.copyWith(fontSize: 12),
                          ),
                        ],
                      ),
              ),
              const SectionHeader('Pickup address'),
              OrderAddressCard(
                controller: _address,
                pin: _pin,
                onPinChanged: (pin) => setState(() => _pin = pin),
                onSavedAddress: (address) => setState(() {
                  _address.text = address.address;
                  _pin = address.latitude != null && address.longitude != null
                      ? LatLng(address.latitude!, address.longitude!)
                      : null;
                }),
              ),
              const SectionHeader('Date and time'),
              DeliveryScheduleCard(
                scheduler: scheduler,
                day: day,
                selectedSlot: slot,
                onDayChanged: (d) => setState(() {
                  _date = d;
                  _slotStart = null;
                }),
                onSlotChanged: (s) => setState(() => _slotStart = s.start),
              ),
              const SectionHeader('Payment method'),
              ChoiceTile(
                title: 'Cash on pickup',
                icon: LucideIcons.banknote,
                selected: _effectivePayment == PaymentMethod.cash,
                onTap: () => setState(() => _payment = PaymentMethod.cash),
              ),
              ChoiceTile(
                title: 'GCash',
                subtitle: _gcashReady
                    ? 'Scan the station\'s QR code after you request'
                    : 'Not available',
                icon: LucideIcons.qrCode,
                selected: _effectivePayment == PaymentMethod.gcash,
                onTap: _gcashReady
                    ? () => setState(() => _payment = PaymentMethod.gcash)
                    : () => showToast(
                        context,
                        fee == 0
                            ? 'Pickup is free, so there is nothing to pay.'
                            : 'The station has not set up GCash payments yet.',
                      ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pickup fee',
                          style: context.tBody.copyWith(fontSize: 12),
                        ),
                        Text(
                          fee == 0 ? 'Free' : peso(fee),
                          style: context.tTitle.copyWith(
                            fontSize: 20,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: canSubmit
                        ? () => _submit(scheduler, held)
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      minimumSize: const Size(160, 50),
                    ),
                    child: _submitting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Request pickup'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ));
  }
}

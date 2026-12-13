import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/format.dart';
import '../../data/app_store.dart';
import '../../models/saved_address.dart';
import '../../models/settings_validators.dart';
import '../../models/station_settings.dart';
import '../../services/address_service.dart';
import '../../widgets/app_card.dart';
import 'map_picker_screen.dart';

/// Shared sections of the order and empty-pickup forms.

/// The app theme sets no color scheme, so Material controls (calendar,
/// chips, text buttons, checkboxes) fall back to purple. Forms wrap
/// themselves in this to stay on-brand.
Widget brandedForm(BuildContext context, {required Widget child}) {
  final base = Theme.of(context);
  return Theme(
    data: base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        primary: AppColors.primary,
        surface: AppColors.surface,
      ),
    ),
    child: child,
  );
}

const _weekdays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Which days and time windows can be booked, from the station's hours.
class DeliveryScheduler {
  const DeliveryScheduler({required this.settings, required this.now});

  final StationSettings settings;
  final DateTime now;

  DateTime get today => DateTime(now.year, now.month, now.day);
  DateTime get lastDate =>
      today.add(const Duration(days: deliveryBookingDays - 1));

  StationHours? _hoursFor(DateTime day) =>
      settings.hours[_weekdays[day.weekday - 1]];

  bool isDayAvailable(DateTime day) {
    final hours = _hoursFor(day);
    return hours != null &&
        isDeliveryDayAvailable(
          day: day,
          open: hours.open,
          close: hours.close,
          closed: hours.closed,
          now: now,
        );
  }

  List<DeliverySlot> slotsFor(DateTime day) {
    final hours = _hoursFor(day);
    if (hours == null) return const [];
    return deliverySlotsForDay(
      day: day,
      open: hours.open,
      close: hours.close,
      closed: hours.closed,
      now: now,
    );
  }

  /// [chosen] if it can still be booked, otherwise the first day that can.
  DateTime? effectiveDate(DateTime? chosen) {
    if (chosen != null && isDayAvailable(chosen)) return chosen;
    for (var i = 0; i < deliveryBookingDays; i++) {
      final day = today.add(Duration(days: i));
      if (isDayAvailable(day)) return day;
    }
    return null;
  }

  /// The window starting at [chosenStart] if still open, else the first open.
  DeliverySlot? effectiveSlot(DateTime day, DateTime? chosenStart) {
    final open = slotsFor(day).where((slot) => slot.available).toList();
    if (open.isEmpty) return null;
    return open.firstWhere(
      (slot) => slot.start == chosenStart,
      orElse: () => open.first,
    );
  }

  /// "Today, 9:00 AM – 11:00 AM" / "Mon, Dec 14, 7:00 AM – 9:00 AM".
  String label(DateTime day, DeliverySlot slot) {
    final name = day == today
        ? 'Today'
        : day == today.add(const Duration(days: 1))
        ? 'Tomorrow'
        : '${_weekdayNames[day.weekday - 1]}, ${dateLabel(day)}';
    return '$name, ${slot.label}';
  }
}

// ── Address ──────────────────────────────────────────────────────────────────

class OrderAddressCard extends StatelessWidget {
  const OrderAddressCard({
    super.key,
    required this.controller,
    required this.pin,
    this.saveAddress = false,
    this.onSaveChanged,
    required this.onPinChanged,
    required this.onSavedAddress,
  });

  final TextEditingController controller;
  final LatLng? pin;
  final bool saveAddress;
  /// Shows a "Save this address" checkbox when set.
  final ValueChanged<bool>? onSaveChanged;
  final ValueChanged<LatLng?> onPinChanged;
  final ValueChanged<SavedAddress> onSavedAddress;

  OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    final uid = AppStore.instance.currentUserProfile?.uid;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (uid != null)
            StreamBuilder<List<SavedAddress>>(
              stream: AddressService.instance.streamAddresses(uid),
              builder: (context, snapshot) {
                final addresses = snapshot.data ?? const <SavedAddress>[];
                if (addresses.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final address in addresses)
                        ChoiceChip(
                          avatar: Icon(
                            address.label == 'Home'
                                ? LucideIcons.house
                                : address.label == 'Work'
                                ? LucideIcons.briefcase
                                : LucideIcons.mapPin,
                            size: 14,
                          ),
                          label: Text(address.label),
                          selected: controller.text == address.address,
                          onSelected: (_) => onSavedAddress(address),
                        ),
                    ],
                  ),
                );
              },
            ),
          TextField(
            controller: controller,
            minLines: 1,
            maxLines: 3,
            keyboardType: TextInputType.streetAddress,
            textInputAction: TextInputAction.done,
            textAlignVertical: TextAlignVertical.center,
            style: context.tTitle.copyWith(fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              hintText: 'House no., street, barangay, city',
              hintStyle: context.tBody,
              isDense: true,
              filled: true,
              fillColor: AppColors.background,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
              prefixIcon: const Icon(
                LucideIcons.mapPin,
                size: 20,
                color: AppColors.primary,
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 44,
                minHeight: 44,
              ),
              border: _border(AppColors.border),
              enabledBorder: _border(AppColors.border),
              focusedBorder: _border(AppColors.primary, 1.5),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: pin == null
                      ? AppColors.background
                      : AppColors.success.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  pin == null
                      ? LucideIcons.locateFixed
                      : LucideIcons.circleCheck,
                  size: 18,
                  color: pin == null
                      ? AppColors.textSecondary
                      : AppColors.success,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pin == null ? 'Map pin' : 'Pin added',
                      style: context.tTitle.copyWith(fontSize: 13),
                    ),
                    Text(
                      pin == null
                          ? 'Optional, helps the rider find you'
                          : 'The rider will navigate to your pin',
                      style: context.tBody.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (pin != null)
                IconButton(
                  tooltip: 'Remove pin',
                  onPressed: () => onPinChanged(null),
                  icon: const Icon(LucideIcons.x, size: 18),
                  color: AppColors.textSecondary,
                ),
              TextButton(
                onPressed: () async {
                  final result = await Navigator.of(context).push<LatLng>(
                    MaterialPageRoute(
                      builder: (_) => MapPickerScreen(initial: pin),
                    ),
                  );
                  if (result != null) onPinChanged(result);
                },
                child: Text(pin == null ? 'Pin location' : 'Change'),
              ),
            ],
          ),
          if (onSaveChanged case final onSaveChanged?) ...[
            const Divider(height: 20),
            InkWell(
              onTap: () => onSaveChanged(!saveAddress),
              borderRadius: BorderRadius.circular(8),
              child: Row(
                children: [
                  SizedBox(
                    width: 36,
                    child: Checkbox(
                      value: saveAddress,
                      onChanged: (value) => onSaveChanged(value ?? false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Save as my delivery address',
                      style: context.tBody,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Date and time ────────────────────────────────────────────────────────────

class DeliveryScheduleCard extends StatelessWidget {
  const DeliveryScheduleCard({
    super.key,
    required this.scheduler,
    required this.day,
    required this.selectedSlot,
    required this.onDayChanged,
    required this.onSlotChanged,
  });

  final DeliveryScheduler scheduler;

  /// The effective day ([DeliveryScheduler.effectiveDate]); null when
  /// nothing can be booked.
  final DateTime? day;
  final DeliverySlot? selectedSlot;
  final ValueChanged<DateTime> onDayChanged;
  final ValueChanged<DeliverySlot> onSlotChanged;

  @override
  Widget build(BuildContext context) {
    final day = this.day;
    if (day == null) {
      return AppCard(
        child: Row(
          children: [
            const Icon(LucideIcons.calendarX2, color: AppColors.errorText),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'The station has no open times in the next '
                '$deliveryBookingDays days.',
                style: context.tBody,
              ),
            ),
          ],
        ),
      );
    }
    return AppCard(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CalendarDatePicker(
            // Rebuilt when the day changes, so a day moved for the customer
            // (the chosen one closed) shows in the right month.
            key: ValueKey(day),
            initialDate: day,
            firstDate: scheduler.today,
            lastDate: scheduler.lastDate,
            selectableDayPredicate: scheduler.isDayAvailable,
            onDateChanged: onDayChanged,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.clock,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text('Time', style: context.tTitle.copyWith(fontSize: 13)),
                    const Spacer(),
                    Text(
                      'Crossed out: closed or passed',
                      style: context.tBody.copyWith(fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 3.6,
                  children: [
                    for (final slot in scheduler.slotsFor(day))
                      _SlotButton(
                        slot: slot,
                        selected: slot.start == selectedSlot?.start,
                        onTap: () => onSlotChanged(slot),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotButton extends StatelessWidget {
  const _SlotButton({
    required this.slot,
    required this.selected,
    required this.onTap,
  });

  final DeliverySlot slot;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = slot.available;
    final color = !enabled
        ? AppColors.dotInactive
        : selected
        ? Colors.white
        : AppColors.textPrimary;
    return Material(
      color: !enabled
          ? AppColors.background
          : selected
          ? AppColors.primary
          : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
        ),
      ),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Center(
          child: Text(
            slot.label,
            style: context.tTitle.copyWith(
              fontSize: 12,
              color: color,
              decoration: enabled ? null : TextDecoration.lineThrough,
            ),
          ),
        ),
      ),
    );
  }
}

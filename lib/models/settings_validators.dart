String normalizePhone(String value) => value.replaceAll(RegExp(r'[\s-]'), '');

bool isValidPhilippineMobile(String value) {
  final phone = normalizePhone(value);
  return RegExp(r'^(09|\+639)\d{9}$').hasMatch(phone);
}

String? validatePhone(String? value) {
  if (value == null || normalizePhone(value).isEmpty) {
    return 'Enter your mobile number';
  }
  return isValidPhilippineMobile(value)
      ? null
      : 'Enter a valid mobile number, like 0917 123 4567';
}

bool isValidEmailAddress(String value) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());

bool isValidPrice(int value) => value >= 1 && value <= 10000;
bool isValidDeliveryFee(int value) => value >= 0 && value <= 1000;
bool isValidFreeDeliveryGallons(int value) =>
    value == 0 || (value >= 1 && value <= 100);

bool isValidHours(String open, String close) {
  int minutes(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return -1;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return -1;
    return hour * 60 + minute;
  }

  final start = minutes(open);
  final end = minutes(close);
  return start >= 0 && end >= 0 && start < end;
}

int calculateDeliveryFee({
  required int quantity,
  required int deliveryFee,
  required int freeDeliveryMinGallons,
}) => freeDeliveryMinGallons > 0 && quantity >= freeDeliveryMinGallons
    ? 0
    : deliveryFee;

List<String> generateDeliverySlots({
  required DateTime day,
  required String open,
  required String close,
  bool closed = false,
}) {
  if (closed || !isValidHours(open, close)) return [];
  int minutes(String value) {
    final parts = value.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  final start = minutes(open);
  final end = minutes(close);
  final slots = <String>[];
  for (var from = start; from + 120 <= end; from += 120) {
    String format(int value) {
      final hour = value ~/ 60;
      final minute = value % 60;
      final suffix = hour >= 12 ? 'PM' : 'AM';
      final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
      return '$displayHour:${minute.toString().padLeft(2, '0')} $suffix';
    }

    slots.add('${format(from)}-${format(from + 120)}');
  }
  return slots;
}

/// A two-hour delivery window on one day.
class DeliverySlot {
  const DeliverySlot({
    required this.start,
    required this.end,
    required this.available,
  });

  final DateTime start;
  final DateTime end;

  /// False when the window has already passed (or is about to).
  final bool available;

  String get label => '${_clock(start)} – ${_clock(end)}';

  static String _clock(DateTime time) {
    final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final suffix = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:${time.minute.toString().padLeft(2, '0')} $suffix';
  }
}

/// How long before a window ends it can still be booked.
const deliveryLeadTime = Duration(hours: 1);

/// How many days ahead a customer can schedule, today included.
const deliveryBookingDays = 14;

/// Every two-hour window inside the station's hours for [day]. Windows that
/// end within [deliveryLeadTime] of [now] are listed but not available.
/// A closed day, or invalid hours, has no windows.
List<DeliverySlot> deliverySlotsForDay({
  required DateTime day,
  required String open,
  required String close,
  required bool closed,
  required DateTime now,
}) {
  if (closed || !isValidHours(open, close)) return const [];
  int minutes(String value) {
    final parts = value.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  final midnight = DateTime(day.year, day.month, day.day);
  final end = minutes(close);
  final slots = <DeliverySlot>[];
  for (var from = minutes(open); from + 120 <= end; from += 120) {
    final start = midnight.add(Duration(minutes: from));
    final finish = midnight.add(Duration(minutes: from + 120));
    slots.add(
      DeliverySlot(
        start: start,
        end: finish,
        available: !now.add(deliveryLeadTime).isAfter(finish),
      ),
    );
  }
  return slots;
}

/// A day can be picked when it is in the booking range and has at least one
/// available window.
bool isDeliveryDayAvailable({
  required DateTime day,
  required String open,
  required String close,
  required bool closed,
  required DateTime now,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final date = DateTime(day.year, day.month, day.day);
  if (date.isBefore(today) ||
      !date.isBefore(today.add(const Duration(days: deliveryBookingDays)))) {
    return false;
  }
  return deliverySlotsForDay(
    day: date,
    open: open,
    close: close,
    closed: closed,
    now: now,
  ).any((slot) => slot.available);
}

bool isValidAddressLabel(String label) =>
    label == 'Home' || label == 'Work' || label == 'Other';

bool canAddAddress(int currentCount) => currentCount >= 0 && currentCount < 5;

String? nextDefaultAddressId({
  required List<String> remainingIds,
  required bool deletingDefault,
}) => deletingDefault && remainingIds.isNotEmpty ? remainingIds.first : null;

/// GCash reference numbers are 13 digits; spaces and dashes are dropped.
String normalizeGcashReference(String value) =>
    value.replaceAll(RegExp(r'[\s-]'), '');

String? validateGcashReference(String? value) {
  final cleaned = normalizeGcashReference(value ?? '');
  if (cleaned.isEmpty) return 'Enter the GCash reference number';
  if (!RegExp(r'^\d{8,20}$').hasMatch(cleaned)) {
    return 'Use the number from your GCash receipt (digits only)';
  }
  return null;
}

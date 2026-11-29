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

bool isValidAddressLabel(String label) =>
    label == 'Home' || label == 'Work' || label == 'Other';

bool canAddAddress(int currentCount) => currentCount >= 0 && currentCount < 5;

String? nextDefaultAddressId({
  required List<String> remainingIds,
  required bool deletingDefault,
}) => deletingDefault && remainingIds.isNotEmpty ? remainingIds.first : null;

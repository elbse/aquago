const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// 8450 -> ₱8,450
String peso(num value) {
  final digits = value.round().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  return '₱$buffer';
}

String timeLabel(DateTime d) {
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${d.hour >= 12 ? 'PM' : 'AM'}';
}

String dateLabel(DateTime d) => '${_months[d.month - 1]} ${d.day}';

bool _isToday(DateTime d) {
  final now = DateTime.now();
  return d.year == now.year && d.month == now.month && d.day == now.day;
}

/// "Today, 2:18 PM" or "Nov 5, 4:40 PM"
String dayTimeLabel(DateTime d) =>
    _isToday(d) ? 'Today, ${timeLabel(d)}' : '${dateLabel(d)}, ${timeLabel(d)}';

/// "Today" or "Nov 5"
String dayLabel(DateTime d) => _isToday(d) ? 'Today' : dateLabel(d);

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

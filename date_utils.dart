class TripDateUtils {
  TripDateUtils._();

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String formatDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.day} ${_months[local.month - 1]}';
  }

  static String formatFullDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.day} ${_months[local.month - 1]} ${local.year}';
  }

  static String formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.day} ${_months[local.month - 1]}, $hh:$mm';
  }

  static String formatTime(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String formatRange(DateTime start, DateTime end) {
    final s = start.toLocal();
    final e = end.toLocal();
    if (s.year == e.year && s.month == e.month) {
      return '${s.day}–${e.day} ${_months[e.month - 1]} ${e.year}';
    }
    if (s.year == e.year) {
      return '${s.day} ${_months[s.month - 1]} – ${e.day} ${_months[e.month - 1]} ${e.year}';
    }
    return '${formatFullDate(s)} – ${formatFullDate(e)}';
  }

  /// Computes 1-based trip day index (e.g., Day 1, Day 4) clamped to >= 1.
  static int tripDayNumber(DateTime tripStart, DateTime target) {
    final s = DateTime(tripStart.year, tripStart.month, tripStart.day);
    final t = DateTime(target.year, target.month, target.day);
    final diff = t.difference(s).inDays + 1;
    return diff < 1 ? 1 : diff;
  }

  static String formatDurationHours(int? hours) {
    if (hours == null || hours <= 0) return 'Pass-through';
    if (hours < 24) return '${hours}h stay';
    final days = hours ~/ 24;
    final rem = hours % 24;
    if (rem == 0) return '${days}d stay';
    return '${days}d ${rem}h stay';
  }

  static DateTime dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);
}

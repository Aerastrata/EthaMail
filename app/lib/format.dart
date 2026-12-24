import 'models.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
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

String displayNameOf(Address? a) {
  if (a == null) return 'Unknown';
  if (a.name != null && a.name!.trim().isNotEmpty) return a.name!.trim();
  if (a.address != null) return a.address!.split('@').first;
  return 'Unknown';
}

String addressLine(List<Address> list) => list
    .map((a) => (a.name?.isNotEmpty ?? false) ? a.name! : (a.address ?? ''))
    .where((s) => s.isNotEmpty)
    .join(', ');

String fullAddress(Address? a) {
  if (a == null) return '';
  if ((a.name?.isNotEmpty ?? false) && a.address != null) {
    return '${a.name} <${a.address}>';
  }
  return a.address ?? a.name ?? '';
}

String initials(Address? a) {
  final name = displayNameOf(a);
  final parts = name
      .split(RegExp(r'[\s._-]+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.length >= 2) return (parts[0][0] + parts[1][0]).toUpperCase();
  return name.length >= 2
      ? name.substring(0, 2).toUpperCase()
      : name.toUpperCase();
}

/// Deterministic hue from a string, for avatar tints.
double hueFor(String seed) {
  var h = 0;
  for (final c in seed.codeUnits) {
    h = (h * 31 + c) % 360;
  }
  return h.toDouble();
}

String _two(int n) => n.toString().padLeft(2, '0');
String _time(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${_two(d.minute)} ${d.hour < 12 ? 'AM' : 'PM'}';
}

String formatDate(DateTime? d) {
  if (d == null) return '';
  final now = DateTime.now();
  if (d.year == now.year && d.month == now.month && d.day == now.day) {
    return _time(d);
  }
  if (now.difference(d).inDays < 7) return _days[d.weekday - 1];
  if (d.year == now.year) return '${_months[d.month - 1]} ${d.day}';
  return '${_months[d.month - 1]} ${d.day}, ${d.year}';
}

String formatFullDate(DateTime? d) {
  if (d == null) return '';
  return '${_days[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}, ${d.year}, ${_time(d)}';
}

String formatSize(int bytes) {
  if (bytes <= 0) return '';
  const units = ['B', 'KB', 'MB', 'GB'];
  var n = bytes.toDouble();
  var i = 0;
  while (n >= 1024 && i < units.length - 1) {
    n /= 1024;
    i++;
  }
  return '${n.toStringAsFixed(n < 10 && i > 0 ? 1 : 0)} ${units[i]}';
}

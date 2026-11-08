/// "3m", "5h", "2d", "4w", then an absolute date past a month.
String relativeTime(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final then = DateTime.tryParse(iso);
  if (then == null) return '';
  final diff = DateTime.now().difference(then.toLocal());

  if (diff.isNegative || diff.inMinutes < 1) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  if (diff.inDays < 31) return '${diff.inDays ~/ 7}w';

  final month = then.toLocal().month.toString().padLeft(2, '0');
  final day = then.toLocal().day.toString().padLeft(2, '0');
  return '${then.toLocal().year}/$month/$day';
}

/// 1200 -> "1.2k", 34000 -> "34k". Keeps comment counts from wrapping.
String compactCount(num value) {
  final n = value.abs();
  if (n < 1000) return value.round().toString();
  if (n < 1000000) {
    final k = value / 1000;
    return '${k.toStringAsFixed(k >= 10 ? 0 : 1)}k';
  }
  final m = value / 1000000;
  return '${m.toStringAsFixed(m >= 10 ? 0 : 1)}m';
}

/// Reads a numeric field that may arrive as int, double, or numeric string.
int asInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

/// Reads a nested object without fighting the analyzer over dynamic.
Map<String, dynamic>? asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.cast<String, dynamic>();
  return null;
}

List<Map<String, dynamic>> asMapList(Object? value) {
  if (value is! List) return const [];
  return value.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();
}

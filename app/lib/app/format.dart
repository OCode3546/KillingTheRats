/// Small, dependency-free formatters used across screens.
library;

/// The language these formatters use ('en' or 'nl'). KtrApp sets it from the
/// active locale; tests and code outside the widget tree get English.
String formatLanguage = 'en';

bool get _nl => formatLanguage == 'nl';

String formatBytes(int bytes) {
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  if (i == 0) return '$bytes B';
  final n = v.toStringAsFixed(v >= 100 ? 0 : 1);
  return '${_nl ? n.replaceAll('.', ',') : n} ${units[i]}';
}

String formatCount(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(_nl ? '.' : ',');
    b.write(s[i]);
  }
  return b.toString();
}

String formatDuration(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsNl = ['jan', 'feb', 'mrt', 'apr', 'mei', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec'];

String formatDate(DateTime t) {
  final l = t.toLocal();
  return '${l.day} ${(_nl ? _monthsNl : _months)[l.month - 1]} ${l.year}';
}

String formatDateTime(DateTime t) {
  final l = t.toLocal();
  return '${formatDate(l)}, ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

/// "just now", "5 minutes ago", "yesterday", or a date.
String formatRelative(DateTime t, DateTime now) {
  final d = now.difference(t);
  if (_nl) {
    if (d.inSeconds < 60) return 'zojuist';
    if (d.inMinutes < 60) return '${d.inMinutes} ${d.inMinutes == 1 ? 'minuut' : 'minuten'} geleden';
    if (d.inHours < 24) return '${d.inHours} uur geleden';
    if (d.inDays == 1) return 'gisteren';
    if (d.inDays < 7) return '${d.inDays} dagen geleden';
    return formatDate(t);
  }
  if (d.inSeconds < 60) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes} minute${d.inMinutes == 1 ? '' : 's'} ago';
  if (d.inHours < 24) return '${d.inHours} hour${d.inHours == 1 ? '' : 's'} ago';
  if (d.inDays == 1) return 'yesterday';
  if (d.inDays < 7) return '${d.inDays} days ago';
  return formatDate(t);
}

/// Shortens [s] to at most [max] characters by replacing the middle with "…",
/// so both the start of a path and the file name stay visible.
String ellipsizeMiddle(String s, int max) {
  if (max < 5 || s.length <= max) return s;
  final keep = max - 1;
  final head = (keep / 2).ceil();
  final tail = keep - head;
  return '${s.substring(0, head)}…${s.substring(s.length - tail)}';
}

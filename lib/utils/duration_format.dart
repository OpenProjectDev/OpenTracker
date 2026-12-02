String _two(int n) => n.toString().padLeft(2, '0');

/// "1h 23m", "45m", "30s" — for stat summaries where a compact label reads better.
String formatDurationShort(Duration d) {
  final hours = d.inHours;
  final minutes = d.inMinutes.remainder(60);
  final seconds = d.inSeconds.remainder(60);
  if (hours > 0) return '${hours}h ${minutes}m';
  if (minutes > 0) return '${minutes}m';
  return '${seconds}s';
}

/// "HH:MM:SS" — for a live-ticking timer display, per Weaver's design notes:
/// rigid, always zero-padded, monospace in the UI.
String formatDurationClock(Duration d) {
  final hours = d.inHours;
  final minutes = d.inMinutes.remainder(60);
  final seconds = d.inSeconds.remainder(60);
  return '${_two(hours)}:${_two(minutes)}:${_two(seconds)}';
}

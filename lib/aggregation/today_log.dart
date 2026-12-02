import '../models/period.dart' show addDays;
import '../utils/duration_format.dart';
import 'tracker_ref.dart';

/// One line of "what got logged today," across every tracker.
class TodayLogItem {
  const TodayLogItem({required this.ref, required this.time, required this.description});

  final TrackerRef ref;
  final DateTime time;
  final String description;
}

String _plain(num v) => v == v.roundToDouble() ? v.round().toString() : v.toString();

/// Every entry that belongs to [now]'s calendar day (sleep: the day it
/// ended), most recent first.
List<TodayLogItem> todayLogItems(List<TrackerRef> refs, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final start = DateTime(today.year, today.month, today.day);
  final end = addDays(start, 1);
  bool isToday(DateTime dt) => !dt.isBefore(start) && dt.isBefore(end);

  final items = <TodayLogItem>[];
  for (final ref in refs) {
    final t = ref.tracker;
    final primary = t.primaryModule;
    for (final e in ref.entries) {
      final at = e.moment(onEnd: t.wholeOnEndDay);
      if (!isToday(at)) continue;
      final String description;
      if (e.running) {
        description = '${ref.name} (running)';
      } else if (primary != null && e.values[primary.id] is num) {
        final unit = primary.unit.isEmpty ? '' : ' ${primary.unit}';
        description = '${ref.name}: ${_plain(e.values[primary.id] as num)}$unit';
      } else if (e.length() != null) {
        description = '${ref.name} — ${formatDurationShort(e.length()!)}';
      } else {
        description = ref.name;
      }
      items.add(TodayLogItem(ref: ref, time: at, description: description));
    }
  }

  items.sort((a, b) => b.time.compareTo(a.time));
  return items;
}

// Suggestions (developer, 2026-11-10): sleep added every morning and weight
// on Tuesday mornings are both suggested on a Tuesday morning; once sleep is
// in, only weight; nothing without enough behind it.

import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/stats/suggestions.dart';

Tracker _t(String id) => Tracker(
      id: id,
      name: id,
      colorValue: 1,
      createdAt: 0,
      lastModified: 0,
      modules: const [ModuleDef(id: 'f', name: '', type: ModuleType.flag)],
    );

TrackerEntry _added(String tracker, DateTime at) => TrackerEntry(
      id: '$tracker${at.millisecondsSinceEpoch}',
      trackerId: tracker,
      // Its own time can be anything: last night's sleep.
      start: at.subtract(const Duration(hours: 8)).millisecondsSinceEpoch,
      values: const {},
      lastModified: at.millisecondsSinceEpoch,
      createdAt: at.millisecondsSinceEpoch,
    );

void main() {
  // A Tuesday, 07:40.
  final now = DateTime(2026, 11, 10, 7, 40);
  final sleep = _t('sleep'), weight = _t('weight'), teeth = _t('teeth');

  Map<String, List<TrackerEntry>> history() {
    final h = <String, List<TrackerEntry>>{'sleep': [], 'weight': [], 'teeth': []};
    // Sleep added each morning around 07:30 for four weeks.
    for (var d = 1; d <= 28; d++) {
      h['sleep']!.add(_added('sleep', DateTime(2026, 11, 10 - d, 7, 30 + (d % 3) * 5)));
    }
    // Weight on Tuesday mornings for six weeks.
    for (var w = 1; w <= 6; w++) {
      h['weight']!.add(_added('weight', DateTime(2026, 11, 10 - 7 * w, 7, 15)));
    }
    // Teeth at night for four weeks.
    for (var d = 1; d <= 28; d++) {
      h['teeth']!.add(_added('teeth', DateTime(2026, 11, 10 - d, 23, 10)));
    }
    return h;
  }

  List<String> suggest(Map<String, List<TrackerEntry>> h, DateTime at) =>
      [for (final t in suggestTrackers([sleep, weight, teeth], (id) => h[id]!, now: at)) t.id];

  test('a Tuesday morning: sleep and weight, not teeth', () {
    expect(suggest(history(), now), unorderedEquals(['sleep', 'weight']));
  });

  test('once sleep is in, only weight; once weight is in, nothing', () {
    final h = history();
    h['sleep']!.add(_added('sleep', DateTime(2026, 11, 10, 7, 35)));
    expect(suggest(h, now), ['weight']);
    h['weight']!.add(_added('weight', DateTime(2026, 11, 10, 7, 38)));
    expect(suggest(h, now), isEmpty);
  });

  test('a once-a-day habit added early today is not suggested again later', () {
    final h = history();
    h['sleep']!.add(_added('sleep', DateTime(2026, 11, 10, 5, 50)));
    expect(suggest(h, now), ['weight']);
  });

  test('a Wednesday morning: sleep only; the night: teeth', () {
    expect(suggest(history(), DateTime(2026, 11, 11, 7, 40)), ['sleep']);
    expect(suggest(history(), DateTime(2026, 11, 10, 23, 0)), ['teeth']);
  });

  test('too little behind a pattern suggests nothing', () {
    final h = {
      'sleep': [for (var d = 1; d <= 3; d++) _added('sleep', DateTime(2026, 11, 10 - d, 7, 30))],
      'weight': <TrackerEntry>[],
      'teeth': <TrackerEntry>[],
    };
    expect(suggest(h, now), isEmpty);
  });

  test('skip leaves a tracker out', () {
    expect(
      [for (final t in suggestTrackers([sleep, weight, teeth], (id) => history()[id]!, now: now, skip: (t) => t.id == 'sleep')) t.id],
      ['weight'],
    );
  });

  test('an entry keeps when it was added, whatever its own time; the database row carries it', () {
    final e = _added('sleep', DateTime(2026, 11, 10, 7, 30));
    final back = TrackerEntry.fromMap(e.toMap());
    expect(back.createdAt, e.createdAt);
    expect(back.start, isNot(back.createdAt));
    // An edit doesn't move it.
    expect(e.copyWith(lastModified: 99).createdAt, e.createdAt);
    // A row from before the column reads its last change.
    final old = {...e.toMap()}..remove('created_at');
    expect(TrackerEntry.fromMap(old).createdAt, e.lastModified);
  });
}

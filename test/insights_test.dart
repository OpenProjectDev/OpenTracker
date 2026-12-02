import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/insights/engine.dart';
import 'package:opentracker/insights/insight_def.dart';
import 'package:opentracker/models/period.dart';

EntryView e(String id, DateTime start,
        {DateTime? end, bool running = false, bool onEnd = false, double? amount, Map<String, Object?> fields = const {}}) =>
    EntryView(id: id, start: start, end: end, running: running, onEnd: onEnd, amount: amount, fields: fields);

void main() {
  // Gregorian buckets keep the date arithmetic in these tests easy to read.
  setUp(() => activeCalendar = AppCalendar.gregorian);

  final now = DateTime(2026, 9, 16, 15, 0); // a Wednesday

  group('time tracking (spec 1): hours per activity/project, first work start', () {
    final entries = [
      e('1', DateTime(2026, 9, 16, 9, 0),
          end: DateTime(2026, 9, 16, 12, 0), fields: {'act': 'Work', 'proj': 'Alpha', 'loc': 'Home'}),
      e('2', DateTime(2026, 9, 16, 13, 0),
          end: DateTime(2026, 9, 16, 14, 30), fields: {'act': 'Gaming', 'loc': 'Home'}),
      e('3', DateTime(2026, 9, 15, 10, 30),
          end: DateTime(2026, 9, 15, 12, 30), fields: {'act': 'Work', 'proj': 'Beta', 'loc': 'Cowork'}),
    ];

    test('hours per activity per day', () {
      const d = InsightDef(
        id: 'a',
        kind: InsightKind.groupTotal,
        title: 'Hours per activity',
        groupFieldId: 'act',
        sourceKind: SourceKind.duration,
        agg: Agg.sum,
      );
      final series = groupSeries(entries, d, now, buckets: 2);
      expect(series['Work']!.last.value, closeTo(3, 1e-9)); // today
      expect(series['Work']!.first.value, closeTo(2, 1e-9)); // yesterday
      expect(series['Gaming']!.last.value, closeTo(1.5, 1e-9));
    });

    test('work hours only, split by location (filter + group)', () {
      const d = InsightDef(
        id: 'l',
        kind: InsightKind.groupTotal,
        title: 'Work by location',
        groupFieldId: 'loc',
        sourceKind: SourceKind.duration,
        filters: [InsightFilter(fieldId: 'act', anyOf: ['Work'])],
      );
      final series = groupSeries(entries, d, now, buckets: 2);
      expect(series.keys.toSet(), {'Home', 'Cowork'});
      expect(series['Cowork']!.first.value, closeTo(2, 1e-9));
    });

    test('start time of the first work session each day', () {
      const d = InsightDef(
        id: 'f',
        kind: InsightKind.dailyFirstLast,
        title: 'First work start',
        filters: [InsightFilter(fieldId: 'act', anyOf: ['Work'])],
      );
      final points = dailyFirstLast(entries, d);
      expect(points.map((p) => p.value), [10 * 60 + 30, 9 * 60]);
    });

    test('a session crossing midnight counts whole on the day it starts, never split (developer, 2026-11-14)', () {
      final night = [e('n', DateTime(2026, 9, 15, 23, 0), end: DateTime(2026, 9, 16, 1, 0))];
      const d = InsightDef(id: 'n', kind: InsightKind.total, title: 'h', sourceKind: SourceKind.duration);
      final s = bucketSeries(night, d, now, buckets: 2);
      expect(s[0].value, closeTo(2, 1e-9));
      expect(s[1].value, 0);
    });

    test('a running timer counts up to now', () {
      final running = [e('r', DateTime(2026, 9, 16, 14, 0), running: true)];
      const d = InsightDef(id: 'r', kind: InsightKind.total, title: 'h', sourceKind: SourceKind.duration);
      expect(bucketSeries(running, d, now, buckets: 1).single.value, closeTo(1, 1e-9));
    });
  });

  group('sleep (spec 2): circular time statistics, and counted on the day it ends', () {
    test('average bedtime straddling midnight is ~midnight, not noon', () {
      final r = circularStats([23 * 60 + 30, 0 * 60 + 30])!;
      final dist = (r.meanMinutes - 0).abs() < (r.meanMinutes - 1440).abs() ? r.meanMinutes : 1440 - r.meanMinutes;
      expect(dist, lessThan(1));
    });

    test('identical bedtimes have zero spread; scattered ones have more', () {
      expect(circularStats([23 * 60, 23 * 60, 23 * 60])!.sdMinutes, lessThan(0.01));
      expect(circularStats([21 * 60, 23 * 60, 2 * 60])!.sdMinutes, greaterThan(60));
    });

    final nights = [
      e('a', DateTime(2026, 9, 14, 23), end: DateTime(2026, 9, 15, 7), onEnd: true),
      e('b', DateTime(2026, 9, 15, 23, 30), end: DateTime(2026, 9, 16, 7, 30), onEnd: true),
    ];

    test('average bedtime reads the start, average wake time the end', () {
      const bed = InsightDef(id: 'c', kind: InsightKind.circularTime, title: 'bed');
      const wake = InsightDef(id: 'w', kind: InsightKind.circularTime, title: 'wake', timeFieldId: kEndTime);
      expect(circularStats(timesOfDay(nights, bed))!.meanMinutes, closeTo(23 * 60 + 15, 0.5));
      expect(circularStats(timesOfDay(nights, wake))!.meanMinutes, closeTo(7 * 60 + 15, 0.5));
      // An entry that hasn't ended has no wake time.
      final withRunning = [...nights, e('r', DateTime(2026, 9, 16, 14), running: true, onEnd: true)];
      expect(circularStats(timesOfDay(withRunning, wake))!.n, 2);
    });

    test('hours per night: the whole night counts on the day you wake up, not split at midnight', () {
      const d = InsightDef(id: 'h', kind: InsightKind.total, title: 'h', sourceKind: SourceKind.duration);
      final s = bucketSeries(nights, d, now, buckets: 3);
      expect(s[0].value, 0); // the 14th: went to bed then, but woke on the 15th
      expect(s[1].value, closeTo(8, 1e-9));
      expect(s[2].value, closeTo(8, 1e-9));
      // The same spans, a tracker counting on the start day: each whole on
      // the night it began, never split.
      final split = [for (final n in nights) e(n.id, n.start, end: n.end)];
      final o = bucketSeries(split, d, now, buckets: 3);
      expect(o[0].value, closeTo(8, 1e-9));
      expect(o[1].value, closeTo(8, 1e-9));
      expect(o[2].value, 0);
    });

    test('a night belongs to the wake day for counts, days, averages and the trend', () {
      const count = InsightDef(id: 'c', kind: InsightKind.total, title: 'n', agg: Agg.count);
      expect(bucketSeries(nights, count, now, buckets: 3).map((b) => b.value), [0, 1, 1]);
      const days = InsightDef(id: 'd', kind: InsightKind.total, title: 'd', bucket: Bucket.week, agg: Agg.days);
      // 14 Sep is a Monday: both wake days are in this week.
      expect(bucketSeries(nights, days, now, buckets: 1).single.value, 2);
      const avg = InsightDef(id: 'a', kind: InsightKind.total, title: 'a', bucket: Bucket.week, agg: Agg.avg, sourceKind: SourceKind.duration);
      expect(bucketSeries(nights, avg, now, buckets: 1).single.value, closeTo(8, 1e-9));
      const tr = InsightDef(id: 't', kind: InsightKind.trend, title: 't', sourceKind: SourceKind.duration);
      expect(trend(nights, tr, now).map((p) => p.$1), [DateTime(2026, 9, 15, 7), DateTime(2026, 9, 16, 7, 30)]);
      expect(entryDay(nights.first), DateTime(2026, 9, 15));
    });

    test('last night: the latest value of a duration is its length', () {
      const lastNight = InsightDef(id: 'l', kind: InsightKind.lastValue, title: 'Last night', sourceKind: SourceKind.duration);
      final latest = latestEntry(nights, const [])!;
      expect(latest.id, 'b');
      expect(sourceValue(latest, lastNight, now), closeTo(8, 1e-9));
    });

    test('time of day and first-of-the-day still read the start', () {
      expect(timeOfDayHistogram(nights, const [])[23], 2);
      const first = InsightDef(id: 'f', kind: InsightKind.dailyFirstLast, title: 'f');
      expect(dailyFirstLast(nights, first).map((p) => p.day), [DateTime(2026, 9, 14), DateTime(2026, 9, 15)]);
    });

    test('distinct values and the longest gap go by the day an entry belongs to', () {
      final es = [
        e('1', DateTime(2026, 9, 14, 23), end: DateTime(2026, 9, 15, 1), onEnd: true, fields: {'who': 'Sara'}),
        e('2', DateTime(2026, 9, 15, 10), end: DateTime(2026, 9, 15, 11), onEnd: true, fields: {'who': 'Ali'}),
      ];
      const people = InsightDef(id: 'p', kind: InsightKind.distinct, title: 'p', sourceFieldId: 'who');
      expect(distinctSeries(es, people, now, buckets: 3).map((b) => b.value), [0, 2, 0]);
      const gap = InsightDef(id: 'g', kind: InsightKind.longestGap, title: 'g');
      final g = longestGapPerDay(es, gap).single;
      expect(g.day, DateTime(2026, 9, 15));
      expect(g.value, closeTo(9, 1e-9)); // 01:00 to 10:00
    });
  });

  group('meals / snacks / contact: since last, gaps, ratios, distinct', () {
    test('hours since last meal (filtered) and live running timers read zero', () {
      final meals = [
        e('1', DateTime(2026, 9, 16, 8, 0), fields: {'meal': 'Morning'}),
        e('2', DateTime(2026, 9, 16, 12, 30), fields: {'meal': 'Lunch'}),
      ];
      expect(sinceLast(meals, const [], now), const Duration(hours: 2, minutes: 30));
      expect(sinceLast(meals, const [InsightFilter(fieldId: 'meal', anyOf: ['Morning'])], now),
          const Duration(hours: 7));
      expect(sinceLast([], const [], now), isNull);
    });

    test('days since last in-person or voice contact ignores messages', () {
      final contacts = [
        e('1', DateTime(2026, 9, 10, 18, 0), fields: {'channel': 'Voice call'}),
        e('2', DateTime(2026, 9, 15, 9, 0), fields: {'channel': 'Message'}),
      ];
      final d = sinceLast(contacts, const [InsightFilter(fieldId: 'channel', anyOf: ['In person', 'Voice call'])], now)!;
      expect(d.inDays, 5);
    });

    test('longest gap between meals per day', () {
      final meals = [
        e('1', DateTime(2026, 9, 16, 8, 0)),
        e('2', DateTime(2026, 9, 16, 13, 0)),
        e('3', DateTime(2026, 9, 16, 14, 0)),
      ];
      const d = InsightDef(id: 'g', kind: InsightKind.longestGap, title: 'gap');
      expect(longestGapPerDay(meals, d).single.value, closeTo(5, 1e-9));
    });

    test('average portion eaten via an ordinal mapping', () {
      final meals = [
        e('1', now, fields: {'p': 'All'}),
        e('2', now, fields: {'p': '½'}),
      ];
      const d = InsightDef(
        id: 'o',
        kind: InsightKind.total,
        title: 'portion',
        sourceKind: SourceKind.ordinal,
        sourceFieldId: 'p',
        agg: Agg.avg,
        ordinal: {'None': 0, '¼': 1, '½': 2, '¾': 3, 'All': 4},
      );
      expect(bucketSeries(meals, d, now, buckets: 1).single.value, closeTo(3, 1e-9));
    });

    test('% of entries with a yes/no field true', () {
      final es = [
        e('1', now, fields: {'music': true}),
        e('2', now, fields: {'music': false}),
        e('3', now, fields: {'music': false}),
        e('4', now, fields: {'music': false}),
      ];
      const d = InsightDef(id: 'r', kind: InsightKind.ratio, title: 'music', sourceFieldId: 'music');
      expect(ratio(es, d).overall, closeTo(0.25, 1e-9));
    });

    test('initiation ratio overall and per person', () {
      final es = [
        e('1', now, fields: {'who': 'Sara', 'init': 'Me'}),
        e('2', now, fields: {'who': 'Sara', 'init': 'Them'}),
        e('3', now, fields: {'who': 'Ali', 'init': 'Me'}),
      ];
      const d = InsightDef(
        id: 'i',
        kind: InsightKind.ratio,
        title: 'initiation',
        groupFieldId: 'who',
        filters: [InsightFilter(fieldId: 'init', anyOf: ['Me'])],
      );
      final r = ratio(es, d);
      expect(r.overall, closeTo(2 / 3, 1e-9));
      expect(r.byGroup['Sara'], closeTo(0.5, 1e-9));
      expect(r.byGroup['Ali'], 1);
    });

    test('distinct people per week is case-insensitive', () {
      final es = [
        e('1', DateTime(2026, 9, 14, 10), fields: {'who': 'Sara'}),
        e('2', DateTime(2026, 9, 15, 10), fields: {'who': 'sara'}),
        e('3', DateTime(2026, 9, 16, 10), fields: {'who': 'Ali'}),
      ];
      const d = InsightDef(
          id: 'p', kind: InsightKind.distinct, title: 'people', sourceFieldId: 'who', bucket: Bucket.week);
      expect(distinctSeries(es, d, now, buckets: 1).single.value, 2);
    });

    test('weekly minutes of contact with no follow-up', () {
      final es = [
        e('1', DateTime(2026, 9, 14, 10), fields: {'min': 30.0, 'follow': false}),
        e('2', DateTime(2026, 9, 15, 10), fields: {'min': 45.0, 'follow': true}),
        e('3', DateTime(2026, 9, 16, 10), fields: {'min': 15.0, 'follow': false}),
      ];
      const d = InsightDef(
        id: 'w',
        kind: InsightKind.total,
        title: 'minutes, no ask',
        bucket: Bucket.week,
        sourceKind: SourceKind.field,
        sourceFieldId: 'min',
        filters: [InsightFilter(fieldId: 'follow', anyOf: [false])],
      );
      expect(bucketSeries(es, d, now, buckets: 1).single.value, 45);
    });
  });

  group('time of day', () {
    test('histogram and hourly average', () {
      final es = [
        e('1', DateTime(2026, 9, 16, 9, 10), amount: 40),
        e('2', DateTime(2026, 9, 15, 9, 50), amount: 60),
        e('3', DateTime(2026, 9, 16, 22, 0), amount: 30),
      ];
      final bins = timeOfDayHistogram(es, const []);
      expect(bins[9], 2);
      expect(bins[22], 1);
      const d = InsightDef(id: 'h', kind: InsightKind.timeOfDay, title: 'dB', sourceKind: SourceKind.field, sourceFieldId: kAmountField);
      final avg = hourlyAverage(es, d, now);
      expect(avg[9], 50);
      expect(avg[3], isNull);
    });
  });

  test('trend returns values oldest first', () {
    final es = [
      e('2', DateTime(2026, 9, 10), amount: 71),
      e('1', DateTime(2026, 9, 3), amount: 72),
    ];
    const d = InsightDef(id: 't', kind: InsightKind.trend, title: 'w', sourceKind: SourceKind.field, sourceFieldId: kAmountField);
    expect(trend(es, d, now).map((p) => p.$2), [72, 71]);
  });

  test('insight definitions round-trip through JSON', () {
    const d = InsightDef(
      id: 'x',
      kind: InsightKind.groupTotal,
      title: 'By activity',
      bucket: Bucket.week,
      sourceKind: SourceKind.ordinal,
      sourceFieldId: 'p',
      ordinal: {'a': 1},
      groupFieldId: 'g',
      filters: [InsightFilter(fieldId: 'f', anyOf: ['v', true])],
      pinToToday: true,
    );
    final back = InsightDef.fromJson(d.toJson());
    expect(back.kind, InsightKind.groupTotal);
    expect(back.bucket, Bucket.week);
    expect(back.ordinal['a'], 1);
    expect(back.filters.single.anyOf, ['v', true]);
    expect(back.pinToToday, isTrue);
  });
}

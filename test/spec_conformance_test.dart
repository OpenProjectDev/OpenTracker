// Proves the modular tracker can express the tracking spec: each tracker in
// the spec is built from the same modules (no per-tracker code), survives the
// sqlite round trip, and its "Shows" numbers come out of the generic
// insights engine and the period engine. Trackers no longer store insights
// (developer, 2026-11-08), so the spec's insights are built here as
// InsightDefs over entries shaped as the app saves them. Free text is a
// module's note or the entry's note; the daily medication is a daily
// schedule with due tracking.
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/aggregation/entry_views.dart';
import 'package:opentracker/aggregation/tracker_ref.dart';
import 'package:opentracker/insights/engine.dart';
import 'package:opentracker/insights/insight_def.dart';
import 'package:opentracker/models/module.dart';
import 'package:opentracker/models/numeric_aggregation.dart';
import 'package:opentracker/models/period.dart';
import 'package:opentracker/models/schedule.dart';
import 'package:opentracker/models/tracker.dart';
import 'package:opentracker/models/tracker_entry.dart';
import 'package:opentracker/stats/tracker_stats.dart';

ModuleDef m(String id, String name, ModuleType type,
        {List<String> choices = const [],
        String unit = '',
        int decimals = 0,
        bool note = false,
        double? goalMin,
        bool wholeOnEndDay = false,
        NumericAggregation aggregation = NumericAggregation.sum}) =>
    ModuleDef(
        id: id,
        name: name,
        type: type,
        choices: [for (final c in choices) ChoiceOption(c)],
        unit: unit,
        decimals: decimals,
        noteEnabled: note,
        goalMin: goalMin,
        wholeOnEndDay: wholeOnEndDay,
        aggregation: aggregation);

const duration = ModuleDef(id: 'dur', name: 'Duration', type: ModuleType.duration);

Tracker tracker(String name, List<ModuleDef> modules,
        {TrackerSchedule? schedule, bool noteEnabled = false, DateTime? createdAt, String? icon}) =>
    Tracker(
      id: name,
      name: name,
      colorValue: 0xFF3B82F6,
      icon: icon,
      noteEnabled: noteEnabled,
      createdAt: (createdAt ?? DateTime.fromMillisecondsSinceEpoch(1)).millisecondsSinceEpoch,
      // On a schedule, the spec's goals are per span.
      modules: schedule == null ? modules : [for (final m in modules) m.copyWith(goalBasis: GoalBasis.perSpan)],
      schedule: schedule,
      lastModified: 1,
    );

EntryView e(DateTime t, [Map<String, Object?> fields = const {}, DateTime? end]) =>
    EntryView(id: '${t.microsecondsSinceEpoch}', start: t, end: end, fields: fields);

void main() {
  setUp(() => activeCalendar = AppCalendar.gregorian);
  final now = DateTime(2026, 9, 16, 15); // Wednesday

  const sleepInsights = [
    InsightDef(id: 's0', kind: InsightKind.lastValue, title: 'Last night', sourceKind: SourceKind.duration, pinToToday: true),
    InsightDef(id: 's1', kind: InsightKind.circularTime, title: 'Average bedtime'),
    InsightDef(id: 's2', kind: InsightKind.circularTime, title: 'Average wake time', timeFieldId: kEndTime),
    InsightDef(id: 's3', kind: InsightKind.total, title: 'Hours per night', sourceKind: SourceKind.duration),
    InsightDef(id: 's4', kind: InsightKind.total, title: 'Weekly average', bucket: Bucket.week, agg: Agg.avg, sourceKind: SourceKind.duration),
  ];

  // The spec's trackers, as modules.
  final specTrackers = <Tracker>[
    tracker('Time tracking', [
      duration,
      m('act', 'Activity', ModuleType.choice, choices: ['Work', 'Gaming', 'Hobby', 'Self', 'News', 'Chores']),
      m('proj', 'Project', ModuleType.choice, choices: ['Alpha', 'Beta']),
      m('loc', 'Location', ModuleType.choice, choices: ['Home', 'Cowork', 'Other']),
    ]),
    tracker('Sleep', [
      m('dur', 'Sleep', ModuleType.duration, wholeOnEndDay: true, goalMin: 7),
      m('q', 'Quality', ModuleType.number),
    ]),
    tracker('Nap', const [duration]),
    tracker('Workout', [
      m('ex', 'Exercise', ModuleType.choice, choices: ['Treadmill', 'Push-ups', 'Sit-ups']),
      m('sets', 'Sets', ModuleType.number),
      m('reps', 'Reps per set', ModuleType.number),
      duration,
      m('speed', 'Speed', ModuleType.number, unit: 'km/h', decimals: 1),
      m('dist', 'Distance', ModuleType.number, unit: 'km', decimals: 2),
      m('kg', 'Weight', ModuleType.number, unit: 'kg', decimals: 1),
    ]),
    tracker('Meals', [
      m('meal', 'Meal', ModuleType.choice, choices: ['Morning', 'Lunch', 'Dinner', 'Snack']),
      m('portion', 'Portion eaten', ModuleType.choice, choices: ['None', '¼', '½', '¾', 'All']),
    ]),
    tracker('Weight', [
      m('kg', 'Weight', ModuleType.number, unit: 'kg', decimals: 1, aggregation: NumericAggregation.latest),
      m('fat', 'Body fat', ModuleType.number, unit: '%', decimals: 1),
      m('muscle', 'Muscle', ModuleType.number, unit: 'kg', decimals: 1),
      m('kcal', 'Basal metabolism', ModuleType.number, unit: 'kcal'),
    ]),
    tracker('Medication (as needed)', [m('taken', 'Taken', ModuleType.yesNo)]),
    tracker('Outing', [
      m('paid', 'Paid', ModuleType.yesNo),
      m('cost', 'Cost', ModuleType.number),
      m('done', 'Finished', ModuleType.yesNo),
    ]),
    tracker('Medication (daily)', [m('taken', 'Taken', ModuleType.yesNo, goalMin: 1)],
        schedule: const TrackerSchedule(unit: PeriodUnit.day), createdAt: DateTime(2026, 9, 10)),
    // "With" was a Text module: it is the Amount's note.
    tracker('Snacks', [
      m('amt', 'Amount', ModuleType.number, unit: 'pieces', decimals: 1, note: true),
      m('init', 'My initiative', ModuleType.yesNo),
    ]),
    tracker('Caffeine', [
      m('type', 'Type', ModuleType.choice, choices: ['Energy drink', 'Coffee', 'Tea']),
      m('ml', 'Amount', ModuleType.number, unit: 'ml'),
    ]),
    tracker('Walks', [duration, m('music', 'With music', ModuleType.yesNo)]),
    tracker('Reading', const [duration]),
    // "Person" was a Text module: it is the Channel's note.
    tracker('Conversations', [
      m('ch', 'Channel', ModuleType.choice, choices: ['In person', 'Voice call', 'Message'], note: true),
      duration,
      m('by', 'Initiated by', ModuleType.choice, choices: ['Me', 'Them']),
      m('follow', 'Follow-up needed', ModuleType.yesNo),
    ]),
    // "Title" was a Text module: it is the Type's note.
    tracker('Creative output', [
      m('type', 'Type', ModuleType.choice, choices: ['Poem', 'Song', 'Release'], note: true),
    ]),
    tracker('Room temperature', [m('c', 'Temperature', ModuleType.number, unit: '°C', decimals: 1)]),
  ];
  Tracker spec(String name) => specTrackers.firstWhere((t) => t.name == name);

  test('every spec tracker is a title plus at least one module, at most one of them Duration', () {
    for (final t in specTrackers) {
      expect(t.modules, isNotEmpty, reason: t.name);
      expect(t.modules.where((x) => x.isDuration).length, lessThanOrEqualTo(1), reason: t.name);
    }
    expect(spec('Sleep').isTimed, isTrue);
    expect(spec('Sleep').wholeOnEndDay, isTrue);
    expect(spec('Time tracking').wholeOnEndDay, isFalse);
    expect(spec('Meals').isTimed, isFalse);
    expect(spec('Medication (daily)').soleYesNo!.id, 'taken');
  });

  test('every spec tracker round-trips through sqlite rows', () {
    for (final t in specTrackers) {
      final back = Tracker.fromMap(t.toMap());
      expect(back.name, t.name);
      expect(back.isTimed, t.isTimed);
      expect(back.wholeOnEndDay, t.wholeOnEndDay);
      expect(back.modules.map((x) => x.toJson()).toList(), t.modules.map((x) => x.toJson()).toList());
      expect(back.schedule, t.schedule);
    }
  });

  test('a tracker with goals, weights, notes, an icon and a schedule survives a sqlite row intact', () {
    final t = tracker(
      'Everything',
      [
        duration.copyWith(goalMin: 1),
        const ModuleDef(
          id: 'a',
          name: 'A',
          type: ModuleType.choice,
          choices: [ChoiceOption('x', weight: 2), ChoiceOption('y')],
          multiSelect: true,
          goalMax: 3,
          noteEnabled: true,
        ),
        m('n', 'N', ModuleType.number, unit: 'kg', decimals: 2),
      ],
      schedule: const TrackerSchedule(unit: PeriodUnit.custom, length: 10, basis: PeriodBasis.rolling, onePerSpan: true),
      noteEnabled: true,
      icon: 'medicine',
    );
    final back = Tracker.fromMap(t.toMap());
    expect(back.moduleById('a')!.choices, const [ChoiceOption('x', weight: 2), ChoiceOption('y')]);
    expect(back.moduleById('a')!.noteEnabled, isTrue);
    expect(back.moduleById('n')!.decimals, 2);
    expect(back.durationModule!.goalMin, 1);
    expect(back.schedule!.length, 10);
    expect(back.noteEnabled, isTrue);
    expect(back.icon, 'medicine');
    expect(back.isTimed, isTrue);
  });

  test('entries keep their start, end, running state, notes and values through a row', () {
    const entry = TrackerEntry(
      id: 'e1',
      trackerId: 't',
      start: 1000,
      endedAt: 5000,
      values: {
        'q': 80.0,
        'ok': true,
        'ch': ['Voice call'],
        'note.ch': 'Sam',
      },
      note: 'slept badly',
      lastModified: 1,
    );
    final back = TrackerEntry.fromMap(entry.toMap());
    expect(back.endedAt, 5000);
    expect(back.running, isFalse);
    expect(back.length(), const Duration(seconds: 4));
    expect(back.note, 'slept badly');
    expect(back.values['q'], 80.0);
    expect(back.values['ok'], isTrue);
    expect(back.picks('ch'), ['Voice call']);
    expect(back.values[noteKey('ch')], 'Sam');
    const timer = TrackerEntry(id: 'e2', trackerId: 't', start: 1000, running: true, values: {}, lastModified: 1);
    expect(TrackerEntry.fromMap(timer.toMap()).running, isTrue);
  });

  group('the "Shows" lists, from the generic engines', () {
    test('Sleep: hours per night on the wake day, last night, bedtime and wake time, weekly average', () {
      TrackerEntry night(DateTime bed, DateTime wake, {double? q}) => TrackerEntry(
          id: '${bed.millisecondsSinceEpoch}',
          trackerId: 'Sleep',
          start: bed.millisecondsSinceEpoch,
          endedAt: wake.millisecondsSinceEpoch,
          values: {'q': ?q},
          lastModified: 1);
      final ref = TrackerRef(tracker: spec('Sleep'), entries: [
        night(DateTime(2026, 9, 14, 23, 30), DateTime(2026, 9, 15, 7)), // 7h30m
        night(DateTime(2026, 9, 16, 0, 30), DateTime(2026, 9, 16, 8, 30), q: 80), // 8h, after midnight
      ]);
      final views = entryViewsFor(ref);
      InsightDef def(String id) => sleepInsights.firstWhere((d) => d.id == id);

      expect(sourceValue(latestEntry(views, const [])!, def('s0'), now), closeTo(8, 1e-9));
      final perNight = bucketSeries(views, def('s3'), now, buckets: 3);
      expect(perNight.map((b) => b.value), [0, closeTo(7.5, 1e-9), closeTo(8, 1e-9)]);
      final bed = circularStats(timesOfDay(views, def('s1')))!;
      expect(bed.meanMinutes % 1440 < 0.5 || bed.meanMinutes % 1440 > 1439.5, isTrue); // 23:30 and 00:30 average to midnight
      expect(bed.sdMinutes, greaterThan(20)); // consistency: an hour apart
      expect(circularStats(timesOfDay(views, def('s2')))!.meanMinutes, closeTo(7 * 60 + 45, 0.5));
      expect(bucketSeries(views, def('s4'), now, buckets: 1).single.value, closeTo(7.75, 1e-9));

      // The period engine agrees: on a daily schedule, the Sleep module's day
      // is that morning's whole night, judged against its goal of 7 hours.
      final daily = spec('Sleep').copyWith(schedule: const TrackerSchedule(unit: PeriodUnit.day));
      final perDay = daily.durationModule!.copyWith(goalBasis: GoalBasis.perSpan);
      final goal = computeModuleGoal(tracker: daily, module: perDay, entries: ref.entries, now: now);
      expect(goal.span!.currentPeriod.amount, closeTo(8, 1e-9));
      expect(goal.span!.currentPeriodMeetsGoal, isTrue);
      // Judged per entry (with or without the schedule), each night on its own.
      final eachNight = computeModuleGoal(tracker: daily, module: daily.durationModule!, entries: ref.entries, now: now);
      expect(eachNight.span, isNull);
      expect(eachNight.latest, closeTo(8, 1e-9));
      // A per-span goal with the schedule off isn't judged per span.
      expect(spec('Sleep').goalActive(perDay), isFalse);
      expect(daily.goalActive(perDay), isTrue);
      final perEntry = computeModuleGoal(tracker: spec('Sleep'), module: spec('Sleep').durationModule!, entries: ref.entries, now: now);
      expect(perEntry.latest, closeTo(8, 1e-9));
      expect(perEntry.successRate, 1);
    });

    test('Workout: sessions per week (days with any exercise)', () {
      final entries = [
        e(DateTime(2026, 9, 14, 8), {'ex': ['Push-ups'], 'sets': 3.0, 'reps': 10.0}),
        e(DateTime(2026, 9, 14, 8, 20), {'ex': ['Sit-ups'], 'sets': 2.0, 'reps': 15.0}),
        e(DateTime(2026, 9, 16, 9), {'ex': ['Push-ups'], 'sets': 4.0, 'reps': 10.0}),
      ];
      const sessions = InsightDef(id: 's', kind: InsightKind.total, title: 'sessions', bucket: Bucket.week, agg: Agg.days);
      expect(bucketSeries(entries, sessions, now, buckets: 1).single.value, 2); // 3 entries, 2 days
      const volume = InsightDef(
          id: 'v', kind: InsightKind.total, title: 'volume', bucket: Bucket.week, sourceKind: SourceKind.product, sourceFieldId: 'sets', secondFieldId: 'reps');
      expect(bucketSeries(entries, volume, now, buckets: 1).single.value, 100); // 30 + 30 + 40
    });

    test('Workout: volume per exercise, grouped by a Choice', () {
      final entries = [
        e(DateTime(2026, 9, 14, 8), {'ex': ['Push-ups'], 'sets': 3.0, 'reps': 10.0}),
        e(DateTime(2026, 9, 14, 8, 20), {'ex': ['Sit-ups'], 'sets': 2.0, 'reps': 15.0}),
        e(DateTime(2026, 9, 16, 9), {'ex': ['Push-ups'], 'sets': 4.0, 'reps': 10.0}),
      ];
      const volume = InsightDef(
        id: 'v',
        kind: InsightKind.groupTotal,
        title: 'volume',
        bucket: Bucket.week,
        groupFieldId: 'ex',
        sourceKind: SourceKind.product,
        sourceFieldId: 'sets',
        secondFieldId: 'reps',
      );
      final series = groupSeries(entries, volume, now, buckets: 1);
      expect(series['Push-ups']!.single.value, 70); // 3*10 + 4*10
      expect(series['Sit-ups']!.single.value, 30);
    });

    test('Workout: treadmill minutes over time come from the Duration module, filtered by a Choice', () {
      final entries = [
        e(DateTime(2026, 9, 14, 7), {'ex': ['Treadmill']}, DateTime(2026, 9, 14, 7, 25)),
        e(DateTime(2026, 9, 14, 8), {'ex': ['Push-ups']}),
        e(DateTime(2026, 9, 16, 7), {'ex': ['Treadmill']}, DateTime(2026, 9, 16, 7, 30)),
      ];
      const minutes = InsightDef(
        id: 'w',
        kind: InsightKind.trend,
        title: 'treadmill',
        sourceKind: SourceKind.duration,
        filters: [InsightFilter(fieldId: 'ex', anyOf: ['Treadmill'])],
      );
      expect(trend(entries, minutes, now).map((p) => (p.$2 * 60).round()), [25, 30]);
    });

    test('Snacks: days since last use, uses and total amount per month; "With" is the amount\'s note', () {
      final entries = [
        e(DateTime(2026, 9, 3, 22), {'amt': 0.5, noteKey('amt'): 'Sam'}),
        e(DateTime(2026, 9, 11, 21), {'amt': 1.0}),
      ];
      expect(sinceLast(entries, const [], now)!.inDays, 4);
      const uses = InsightDef(id: 'u', kind: InsightKind.total, title: 'uses', bucket: Bucket.month, agg: Agg.count);
      const total = InsightDef(
          id: 't', kind: InsightKind.total, title: 'amount', bucket: Bucket.month, sourceKind: SourceKind.field, sourceFieldId: 'amt');
      expect(bucketSeries(entries, uses, now, buckets: 1).single.value, 2);
      expect(bucketSeries(entries, total, now, buckets: 1).single.value, 1.5);
      expect(spec('Snacks').moduleById('amt')!.noteEnabled, isTrue);
    });

    test('Caffeine: daily total and time of last intake', () {
      final entries = [
        e(DateTime(2026, 9, 16, 8), {'ml': 250.0}),
        e(DateTime(2026, 9, 16, 13, 30), {'ml': 330.0}),
      ];
      const daily = InsightDef(id: 'c', kind: InsightKind.total, title: 'ml', sourceKind: SourceKind.field, sourceFieldId: 'ml');
      expect(bucketSeries(entries, daily, now, buckets: 1).single.value, 580);
      expect(latestEntry(entries, const [])!.start, DateTime(2026, 9, 16, 13, 30));
    });

    test('Walks: average duration, % with music, time-of-day distribution', () {
      final entries = [
        e(DateTime(2026, 9, 14, 23), {'music': true}, DateTime(2026, 9, 14, 23, 10)),
        e(DateTime(2026, 9, 15, 23, 30), {'music': false}, DateTime(2026, 9, 15, 23, 50)),
      ];
      const avg = InsightDef(
          id: 'a', kind: InsightKind.total, title: 'avg', bucket: Bucket.week, agg: Agg.avg, sourceKind: SourceKind.duration);
      expect(bucketSeries(entries, avg, now, buckets: 1).single.value! * 60, closeTo(15, 1e-9));
      const pct = InsightDef(id: 'p', kind: InsightKind.ratio, title: 'music', sourceFieldId: 'music');
      expect(ratio(entries, pct).overall, 0.5);
      expect(timeOfDayHistogram(entries, const [])[23], 2);
    });

    test('Conversations: weekly minutes with no follow-up come from the Duration module', () {
      final entries = [
        e(DateTime(2026, 9, 14, 10), {'follow': false}, DateTime(2026, 9, 14, 10, 30)),
        e(DateTime(2026, 9, 15, 10), {'follow': true}, DateTime(2026, 9, 15, 10, 45)),
        e(DateTime(2026, 9, 16, 10), {'follow': false}, DateTime(2026, 9, 16, 10, 15)),
      ];
      const d = InsightDef(
        id: 'w',
        kind: InsightKind.total,
        title: 'minutes, no follow-up',
        bucket: Bucket.week,
        sourceKind: SourceKind.duration,
        filters: [InsightFilter(fieldId: 'follow', anyOf: [false])],
      );
      expect(bucketSeries(entries, d, now, buckets: 1).single.value! * 60, closeTo(45, 1e-9));
    });

    test('Conversations: distinct people per week, from the Channel\'s note', () {
      final entries = [
        e(DateTime(2026, 9, 14, 10), {noteKey('ch'): 'Sam'}),
        e(DateTime(2026, 9, 15, 10), {noteKey('ch'): 'sam '}),
        e(DateTime(2026, 9, 16, 10), {noteKey('ch'): 'Ana'}),
        e(DateTime(2026, 9, 16, 11)), // no one named
      ];
      final d = InsightDef(id: 'p', kind: InsightKind.distinct, title: 'people', bucket: Bucket.week, sourceFieldId: noteKey('ch'));
      final week = distinctSeries(entries, d, now, buckets: 1).single;
      expect(week.value, 2);
      expect(week.count, 4);
    });

    test('Weight: change per week against the last earlier value, and optional modules trend on their own', () {
      final entries = [
        e(DateTime(2026, 8, 28, 6), {'kg': 53.0, 'fat': 20.0}), // nothing logged the week after this
        e(DateTime(2026, 9, 8, 6), {'kg': 52.7}),
        e(DateTime(2026, 9, 11, 6), {'kg': 53.1, 'fat': 19.5}),
        e(DateTime(2026, 9, 15, 6), {'kg': 52.6}),
      ];
      const change = InsightDef(
          id: 'c', kind: InsightKind.change, title: 'per week', bucket: Bucket.week, sourceKind: SourceKind.field, sourceFieldId: 'kg');
      final weeks = changeSeries(entries, change, now, buckets: 4);
      expect(weeks[0].value, isNull); // the first week has nothing before it
      expect(weeks[1].value, isNull); // nothing logged this week
      expect(weeks[2].value, closeTo(0.1, 1e-9)); // 53.1 against 53.0, across the empty week
      expect(weeks[3].value, closeTo(-0.5, 1e-9)); // 52.6 against 53.1
      const fat = InsightDef(id: 'f', kind: InsightKind.trend, title: 'fat', sourceKind: SourceKind.field, sourceFieldId: 'fat');
      expect(trend(entries, fat, now).map((p) => p.$2), [20.0, 19.5]);
    });

    test('Medication as needed: no schedule, every use logged and counted', () {
      expect(spec('Medication (as needed)').schedule, isNull);
      final entries = [e(DateTime(2026, 9, 3, 22), {'taken': true}), e(DateTime(2026, 9, 11, 21), {'taken': true})];
      expect(sinceLast(entries, const [], now)!.inDays, 4);
      const uses = InsightDef(id: 'u', kind: InsightKind.total, title: 'uses', bucket: Bucket.month, agg: Agg.count);
      expect(bucketSeries(entries, uses, now, buckets: 1).single.value, 2);
    });

    TrackerEntry dose(Tracker t, int day, bool yes) => TrackerEntry(
        id: 'd$day',
        trackerId: t.id,
        start: DateTime(2026, 9, day, 9).millisecondsSinceEpoch,
        values: {'taken': yes},
        lastModified: 1);

    // No due or missed tracking is shown (developer, 2026-11-08), but the
    // per-day amounts behind adherence still tell taken days from the rest.
    test('Medication daily: adherence and each day taken or not, from a daily schedule', () {
      final t = spec('Medication (daily)');
      final taken = t.moduleById('taken')!;
      // Started on the 10th; taken the 10th, 11th, 13th, 14th and today (the 16th).
      final entries = [for (final d in [10, 11, 13, 14, 16]) dose(t, d, true)];
      final span = computeModuleGoal(tracker: t, module: taken, entries: entries, now: now).span!;
      expect(span.successRate, closeTo(4 / 6, 1e-9)); // the six days before today
      final notTaken = [
        for (final p in span.recentPeriods)
          if (!p.inProgress && taken.meets(p.amount) == false) p.start,
      ];
      expect(notTaken, [DateTime(2026, 9, 12), DateTime(2026, 9, 15)]);
      expect(span.currentPeriodMeetsGoal, isTrue, reason: 'taken today');
      expect(span.currentStreak, 1); // today; not the 15th

      // Not taken yet today.
      final notYet = computeModuleGoal(tracker: t, module: taken, entries: entries.take(4).toList(), now: now).span!;
      expect(notYet.currentPeriodMeetsGoal, isFalse);
      expect(notYet.currentPeriod.start, DateTime(2026, 9, 16));
    });

    test('Medication daily: a No is a recorded miss, not a dose and not missing data', () {
      final t = spec('Medication (daily)');
      final ref = TrackerRef(tracker: t, entries: [dose(t, 14, true), dose(t, 15, false), dose(t, 16, true)]);
      expect(t.isMiss(const {'taken': false}), isTrue);
      expect(t.isMiss(const {'taken': true}), isFalse);

      // Counts and "since last" are about Yes; the export still has the No.
      expect(entryViewsFor(ref).map((v) => v.id), ['d14', 'd16']);
      expect(entryViewsFor(ref, withMisses: true), hasLength(3));
      final stats = computeTrackerStats(tracker: t, entries: ref.entries, now: DateTime(2026, 9, 15, 20))!;
      expect(stats.currentPeriod.amount, 0);
      // ...and the adherence: the 15th's No doesn't take the dose.
      final span = computeModuleGoal(tracker: t, module: t.moduleById('taken')!, entries: ref.entries, now: now).span!;
      expect(span.recentPeriods.firstWhere((p) => p.start == DateTime(2026, 9, 15)).amount, 0);

      // A tracker with more modules than one Yes/No has no misses.
      expect(spec('Outing').isMiss(const {'paid': false}), isFalse);
    });

    test('Outing: since last, cost per week and month, % of a yes/no', () {
      final entries = [
        e(DateTime(2026, 9, 3, 22), {'paid': true, 'cost': 500.0, 'done': true}),
        e(DateTime(2026, 9, 14, 21), {'paid': true, 'cost': 700.0, 'done': false}),
        e(DateTime(2026, 9, 15, 21), {'paid': false, 'done': true}),
      ];
      expect(sinceLast(entries, const [], now)!.inHours, 18);
      const week = InsightDef(id: 'w', kind: InsightKind.total, title: 'w', bucket: Bucket.week, sourceKind: SourceKind.field, sourceFieldId: 'cost');
      const month = InsightDef(id: 'm', kind: InsightKind.total, title: 'm', bucket: Bucket.month, sourceKind: SourceKind.field, sourceFieldId: 'cost');
      expect(bucketSeries(entries, week, now, buckets: 1).single.value, 700);
      expect(bucketSeries(entries, month, now, buckets: 1).single.value, 1200);
      const pct = InsightDef(id: 'p', kind: InsightKind.ratio, title: 'done', sourceFieldId: 'done');
      expect(ratio(entries, pct).overall, closeTo(2 / 3, 1e-9));
    });

    test("Today: last night's sleep and naps so far come from two pinned insights", () {
      final nights = [
        EntryView(id: 'a', start: DateTime(2026, 9, 14, 23), end: DateTime(2026, 9, 15, 6), onEnd: true),
        EntryView(id: 'b', start: DateTime(2026, 9, 15, 23), end: DateTime(2026, 9, 16, 6, 30), onEnd: true),
      ];
      final lastNight = sleepInsights.firstWhere((d) => d.pinToToday);
      expect(sourceValue(latestEntry(nights, const [])!, lastNight, now), closeTo(7.5, 1e-9));
      final naps = [e(DateTime(2026, 9, 16, 13), const {}, DateTime(2026, 9, 16, 13, 30))];
      const napsToday = InsightDef(id: 'n', kind: InsightKind.total, title: 'Naps', sourceKind: SourceKind.duration, pinToToday: true);
      expect(bucketSeries(naps, napsToday, now, buckets: 1).single.value, closeTo(0.5, 1e-9));
    });

    test('Creative output: count per week; the title is the Type\'s note', () {
      final entries = [
        e(DateTime(2026, 9, 14, 20), {'type': ['Poem'], noteKey('type'): 'Rain'}),
        e(DateTime(2026, 9, 15, 20), {'type': ['Poem']}),
        e(DateTime(2026, 9, 16, 20), {'type': ['Song']}),
      ];
      const d = InsightDef(id: 'c', kind: InsightKind.total, title: 'per week', bucket: Bucket.week, agg: Agg.count);
      expect(bucketSeries(entries, d, now, buckets: 1).single.value, 3);
      expect(spec('Creative output').moduleById('type')!.noteEnabled, isTrue);
    });

    test('Creative output: count per type per week, grouped by a Choice', () {
      final entries = [
        e(DateTime(2026, 9, 14, 20), {'type': ['Poem']}),
        e(DateTime(2026, 9, 15, 20), {'type': ['Poem']}),
        e(DateTime(2026, 9, 16, 20), {'type': ['Song']}),
      ];
      const d = InsightDef(id: 'c', kind: InsightKind.groupTotal, title: 'per type', bucket: Bucket.week, agg: Agg.count, groupFieldId: 'type');
      final series = groupSeries(entries, d, now, buckets: 1);
      expect(series['Poem']!.single.value, 2);
      expect(series['Song']!.single.value, 1);
    });

    test('Room temperature (one Number module): average by hour of day, with no per-tracker code', () {
      final t = spec('Room temperature').copyWith(
        modules: [spec('Room temperature').modules.single.copyWith(aggregation: NumericAggregation.average)],
      );
      TrackerEntry n(DateTime at, double v) => TrackerEntry(
          id: '${at.microsecondsSinceEpoch}', trackerId: t.id, start: at.millisecondsSinceEpoch, values: {'c': v}, lastModified: 1);
      final ref = TrackerRef(tracker: t, entries: [
        n(DateTime(2026, 9, 16, 9, 5), 40),
        n(DateTime(2026, 9, 15, 9, 40), 60),
        n(DateTime(2026, 9, 16, 22), 30),
      ]);
      final defs = universalInsights(ref);
      final byHour = defs.firstWhere((d) => d.kind == InsightKind.timeOfDay);
      final avg = hourlyAverage(entryViewsFor(ref), byHour, now);
      expect(avg[9], 50);
      expect(avg[22], 30);
      // ...and the daily average over time comes from the universal day totals.
      final daily = defs.firstWhere((d) => d.id == 'u_total_day');
      expect(bucketSeries(entryViewsFor(ref), daily, now, buckets: 2).map((b) => b.value), [60, 35]);
    });

    test('every tracker gets the universal insights: since last, day/week/month totals, time of day', () {
      for (final t in specTrackers) {
        final kinds = universalInsights(TrackerRef(tracker: t, entries: const [])).map((d) => d.kind).toList();
        expect(kinds, containsAll([InsightKind.sinceLast, InsightKind.total, InsightKind.timeOfDay]), reason: t.name);
      }
      final napTotal = universalInsights(TrackerRef(tracker: spec('Nap'), entries: const []))[1];
      expect(napTotal.sourceKind, SourceKind.duration);
      final mealTotal = universalInsights(TrackerRef(tracker: spec('Meals'), entries: const []))[1];
      expect(mealTotal.sourceKind, SourceKind.count);
    });
  });
}

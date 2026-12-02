// The simple Journal under a rough hand (2026-11-29): typing, turning days,
// leaving tabs, the app going to the background and the view switched, with a
// store that takes its time. Whatever the order, each day ends with the one
// note last typed on it: nothing lost, doubled or filed on another day.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/app_day.dart';
import 'package:opentracker/models/journal_note.dart';

import '../support/fake_journal_repository.dart';
import '../support/test_app.dart';

class _Slow extends FakeJournalRepository {
  _Slow(this.random, this.most);
  final Random random;
  final int most;

  Future<void> _wait() => Future<void>.delayed(Duration(milliseconds: random.nextInt(most + 1)));

  @override
  Future<void> upsert(JournalNote note) async {
    await _wait();
    await super.upsert(note);
  }

  @override
  Future<void> delete(String id) async {
    await _wait();
    await super.delete(id);
  }
}

final DateTime _now = DateTime.now();
final DateTime _today = DateTime(_now.year, _now.month, _now.day);
DateTime _ago(int days) => DateTime(_today.year, _today.month, _today.day - days);

Future<void> _run(WidgetTester tester, int seed, int slowest) async {
  final random = Random(seed);
  final repo = _Slow(random, slowest);
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(testApp(journal: repo));
  await tester.pumpAndSettle();
  await goToTab(tester, kJournalTab);

  /// What each day's page should end with.
  final typed = <DateTime, String>{};
  var day = _today;
  final log = <String>[];

  Future<void> wait([int most = 800]) async {
    await tester.pump(Duration(milliseconds: random.nextInt(most)));
    await tester.pump();
  }

  /// Long enough for the slowest write and the pause before one.
  Future<void> rest() async {
    await tester.pump(Duration(milliseconds: 600 + slowest * 4));
    await tester.pumpAndSettle();
  }

  for (var step = 0; step < 60; step++) {
    switch (random.nextInt(5)) {
      case 0 || 1:
        final field = find.byType(TextField);
        if (field.evaluate().length != 1) break;
        final text = random.nextInt(6) == 0 ? '' : 'seed $seed step $step';
        await tester.enterText(field, text);
        typed[day] = text;
        log.add('type "$text" on ${day.day}');
        await wait();
      case 2:
        day = _ago(random.nextInt(3));
        setAppDay(day);
        log.add('day ${day.day}');
        // A hand cannot turn the page and type again faster than this.
        await rest();
      case 3:
        await goToTab(tester, random.nextBool() ? kHomeTab : kSettingsTab);
        log.add('away');
        await wait();
        await goToTab(tester, kJournalTab);
        await rest();
      case 4:
        for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
          tester.binding.handleAppLifecycleStateChanged(s);
        }
        log.add('paused');
        await wait();
        for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
          tester.binding.handleAppLifecycleStateChanged(s);
        }
        await wait();
    }
    expect(tester.takeException(), isNull, reason: 'seed $seed\n${log.join('\n')}');
  }
  await goToTab(tester, kSettingsTab);
  await rest();
  await rest();

  // Not an empty pass: the runs do write.
  expect(log.where((l) => l.startsWith('type')).length, greaterThan(5), reason: 'seed $seed');
  final why = 'seed $seed, slowest $slowest\n${log.join('\n')}';
  for (var back = 0; back < 3; back++) {
    final d = _ago(back);
    final stored = [
      for (final n in repo.stored)
        if (DateUtils.dateOnly(n.moment) == d) n.text,
    ];
    final want = typed[d] ?? '';
    expect(stored, want.isEmpty ? isEmpty : [want], reason: 'day ${d.day}: $why');
  }
}

void main() {
  for (var seed = 0; seed < 12; seed++) {
    testWidgets('rough use, a quick store, seed $seed', (tester) => _run(tester, seed, 20));
  }
  for (var seed = 100; seed < 108; seed++) {
    testWidgets('rough use, a slow store, seed $seed', (tester) => _run(tester, seed, 400));
  }
}

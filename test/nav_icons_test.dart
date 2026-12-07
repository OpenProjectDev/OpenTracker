// The bottom bar's tab icons (developer, 2026-12-02): each at rest is the
// icon itself, and the one animation of each starts and ends there.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/app/nav_icons.dart';

const double _side = 240;
const _ink = Color(0xFF000000);

/// [paint] drawn on a [_side] square, as RGBA.
Future<ui.Image> _render(void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  return recorder.endRecording().toImage(_side.toInt(), _side.toInt());
}

Future<List<int>> _alpha(ui.Image image) async {
  final bytes = (await image.toByteData())!;
  return [for (var i = 3; i < bytes.lengthInBytes; i += 4) bytes.getUint8(i)];
}

Future<List<int>> _icon(int tab, double t, {Color color = _ink}) async =>
    _alpha(await _render((c) => NavIconPainter(NavGlyph.tabs[tab], tab, color, t).paint(c, const Size.square(_side))));

/// How many pixels differ by more than 60 of 255.
int _differ(List<int> a, List<int> b) {
  var n = 0;
  for (var i = 0; i < a.length; i++) {
    if ((a[i] - b[i]).abs() > 60) n++;
  }
  return n;
}

void main() {
  test('every tab fits its square: the ink fills it by its longer side', () {
    for (final g in NavGlyph.tabs) {
      expect(math.max(g.ink.width, g.ink.height) * 1, greaterThan(0));
      expect(g.inkShare, inInclusiveRange(.5, 1.0));
    }
  });

  test('Statistics: the ring built from its numbers is the icon', () async {
    // At the end of the sweep the ring is whole again: the same ring.
    final rest = await _icon(1, 0);
    final built = await _icon(1, 1);
    expect(_differ(rest, built), lessThan(150), reason: 'of ${_side * _side} pixels');
  });

  test('Statistics: a sweep brings the ring forward and never loses a piece', () async {
    final rest = await _icon(1, 0);
    int solid(List<int> a) => a.where((v) => v > 200).length;
    int any(List<int> a) => a.where((v) => v > 40).length;
    var last = 0;
    for (var i = 1; i < 20; i++) {
      final a = await _icon(1, i / 20);
      // The whole ring is always there, dimmed.
      expect(any(a), greaterThan(any(rest) * .95), reason: 'at ${i / 20}');
      // The bright part only grows.
      expect(solid(a), greaterThanOrEqualTo(last), reason: 'at ${i / 20}');
      last = solid(a);
    }
    expect(solid(await _icon(1, .02)), lessThan(solid(rest) * .15));
    expect(solid(await _icon(1, .45)), inInclusiveRange(solid(rest) * .3, solid(rest) * .7));
    expect(_differ(rest, await _icon(1, .45)), greaterThan(300));
  });

  test('Home: a pulse edge to edge; a run turns it into another and back, ending as it began', () async {
    final g = NavGlyph.tabs[0];
    final unit = _side / math.max(g.ink.width, g.ink.height) * g.share;
    int alphaAt(List<int> a, double glyphX, double glyphY) {
      final x = (_side / 2 + (glyphX - g.ink.center.dx) * unit).round();
      final y = (_side / 2 + (glyphY - g.ink.center.dy) * unit).round();
      return a[y * _side.toInt() + x];
    }

    final rest = await _icon(0, 0);
    expect(alphaAt(rest, .5, .05), greaterThan(250), reason: 'the square is filled');
    expect(alphaAt(rest, .1, .55), lessThan(5), reason: 'the flat reaches the edge');
    expect(alphaAt(rest, .9, .55), lessThan(5));
    expect(alphaAt(rest, .62, .3), lessThan(5), reason: 'the tall peak is cut');
    expect(alphaAt(rest, .1, .4), greaterThan(250), reason: 'and nothing else');
    // Between the two sweeps it is the other pulse: its peak is at .5, not .62.
    final other = await _icon(0, .5);
    expect(alphaAt(other, .5, .3), lessThan(5));
    expect(alphaAt(other, .62, .3), greaterThan(250));
    expect(_differ(rest, other), greaterThan(300));
    // Mid-sweep a gap of whole square crosses it, the old and the new either side.
    final mid = await _icon(0, .3);
    expect(_differ(rest, mid), greaterThan(300));
    expect(_differ(other, mid), greaterThan(300));
    expect(alphaAt(mid, .1, .55), lessThan(5));
    expect(_differ(rest, await _icon(0, 1)), lessThan(60), reason: 'back as it was');
  });

  test('Journal: a third line is carved to four fifths of the others, then fades', () async {
    final g = NavGlyph.tabs[2];
    final unit = _side / math.max(g.ink.width, g.ink.height);
    int alphaAt(List<int> a, double glyphX, double glyphY) {
      final x = (_side / 2 + (glyphX - g.ink.center.dx) * unit).round();
      final y = (_side / 2 + (glyphY - g.ink.center.dy) * unit).round();
      return a[y * _side.toInt() + x];
    }

    const y = 32 / 64;
    final rest = await _icon(2, 0);
    expect(alphaAt(rest, 30 / 64, y), greaterThan(250), reason: 'the page is whole at rest');
    final carved = await _icon(2, .6);
    expect(alphaAt(carved, 30 / 64, y), lessThan(5), reason: 'its start is carved');
    expect(alphaAt(carved, 44 / 64, y), lessThan(5), reason: 'to four fifths of 21');
    expect(alphaAt(carved, 47 / 64, y), greaterThan(250), reason: 'and no further');
    expect(alphaAt(await _icon(2, .3), 44 / 64, y), greaterThan(250), reason: 'slowly: not yet there');
    final fading = await _icon(2, .87);
    expect(alphaAt(fading, 30 / 64, y), inInclusiveRange(40, 215), reason: 'half filled in');
    expect(_differ(rest, await _icon(2, .9999)), lessThan(60), reason: 'whole again');
    // The two lines it follows are still cut.
    expect(alphaAt(carved, 30 / 64, 24 / 64), lessThan(5));
    expect(alphaAt(carved, 30 / 64, 16 / 64), lessThan(5));
  });

  test('Settings: a turn by a half circle ends looking as it began', () async {
    final rest = await _icon(3, 0);
    final off = <double, int>{};
    for (final turns in [1 / 6, 1 / 3, 1 / 2, 1.0]) {
      final turned = await _alpha(await _render((c) {
        c
          ..translate(_side / 2, _side / 2)
          ..rotate(2 * math.pi * turns)
          ..translate(-_side / 2, -_side / 2);
        NavIconPainter(NavGlyph.tabs[3], 3, _ink, 0).paint(c, const Size.square(_side));
      }));
      off[turns] = _differ(rest, turned);
    }
    printOnFailure('$off');
    // The shape is not the same every sixth of a turn (its corners differ):
    // it turns a half circle, where it is.
    expect(off[1 / 2], lessThan(60), reason: '$off');
    expect(off[1.0], lessThan(10));
  });

  testWidgets('a new bounce plays the animation once and ends at rest', (tester) async {
    int bounce = 0;
    late StateSetter set;
    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(builder: (context, setState) {
        set = setState;
        return NavTabIcon(tab: 2, color: Colors.black, size: 30, bounce: bounce);
      }),
    ));
    final player = tester.state<State>(find.byType(NavTabIcon));
    expect(player.mounted, isTrue);
    set(() => bounce++);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    // Mid-way something is running.
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(milliseconds: 2500));
    expect(tester.hasRunningAnimations, isFalse);
    // A tap during it doesn't start it over.
    set(() => bounce++);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    set(() => bounce++);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1300));
    expect(tester.hasRunningAnimations, isFalse, reason: 'ended 2400 ms after the first of the two');
  });
}

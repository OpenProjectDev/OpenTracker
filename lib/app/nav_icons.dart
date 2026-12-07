// lib/app/nav_icons.dart
// The bottom bar's icons. The four tabs are the developer's Flaticon icons
// (nav_glyphs.g.dart, generated from tool/nav_icons/), each playing a short
// animation on a tap, as OpenFinances's do (developer, 2026-12-02): Home's
// pulse is swept over by an erase bar like a monitor's (developer, 2026-12-06), Statistics' pieces sweep, the Journal carves a line and Settings
// turns. At rest each is exactly the icon. The "+", from OpenFinances, tilts
// when what it adds changes.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:opentracker/app/nav_glyphs.g.dart';

/// A tab's glyph (a Path in a 1 x 1 box) and how it is fitted to its square:
/// its ink fills the square by its longer side, centered, so no icon is drawn
/// smaller by the margins its file happens to have.
class NavGlyph {
  NavGlyph(this.path, {this.share = 1}) : ink = _tightBounds(path);

  final Path path;

  /// How much of the square its longer side takes (a filled square reads
  /// bigger than a ring of the same width).
  final double share;

  /// The ink's bounds in the glyph's own units.
  final Rect ink;

  double get _scale => share / math.max(ink.width, ink.height);

  /// How much of the square's width the ink covers.
  double get inkShare => ink.width * _scale;

  /// Sets [canvas] so the glyph's own units (and what is drawn in them)
  /// land fitted in a [size] square.
  void fit(Canvas canvas, double size) {
    canvas
      ..translate(size / 2, size / 2)
      ..scale(size * _scale)
      ..translate(-ink.center.dx, -ink.center.dy);
  }

  /// Home's square's corner radius in its own 1 x 1 box.
  static const double _homeRound = .24;

  /// The four tabs' glyphs, in tab order, built once.
  static final List<NavGlyph> tabs = [
    NavGlyph(Path()..addRRect(RRect.fromRectXY(const Rect.fromLTWH(0, 0, 1, 1), _homeRound, _homeRound)), share: 1),
    NavGlyph(pieChartGlyph()),
    NavGlyph(journalGlyph()),
    NavGlyph(settingsGlyph()),
  ];

  /// Where a path really goes (a curve's control points may lie outside it).
  static Rect _tightBounds(Path p) {
    Rect? box;
    for (final m in p.computeMetrics()) {
      for (var i = 0; i <= 200; i++) {
        final at = m.getTangentForOffset(m.length * i / 200)!.position;
        box = box == null ? Rect.fromPoints(at, at) : box.expandToInclude(Rect.fromPoints(at, at));
      }
    }
    return box!;
  }
}

/// Plays [controller] from the start whenever [bounce] changes, unless
/// it's still playing (a tap during it doesn't start it over), or the phone
/// has its animations off.
mixin _PlaysOnBounce<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  Duration get duration;
  int bounceOf(T widget);

  late final AnimationController controller = AnimationController(vsync: this, duration: duration);

  @override
  void didUpdateWidget(covariant T old) {
    super.didUpdateWidget(old);
    if (bounceOf(old) != bounceOf(widget) && !controller.isAnimating && !MediaQuery.disableAnimationsOf(context)) {
      controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

/// A tab's icon: [tab] 0 to 3 (Home, Statistics, Journal, Settings), [size]
/// square, in [color]. Each new [bounce] plays its animation.
class NavTabIcon extends StatefulWidget {
  const NavTabIcon({super.key, required this.tab, required this.color, required this.size, required this.bounce});

  final int tab;
  final Color color;
  final double size;
  final int bounce;

  @override
  State<NavTabIcon> createState() => _NavTabIconState();
}

class _NavTabIconState extends State<NavTabIcon> with SingleTickerProviderStateMixin, _PlaysOnBounce {
  /// How long each plays: the pulse's sweep, the ring a sweep in each piece,
  /// the line a slow carving, the shape its even turn (OpenFinances's gear's
  /// speed: 120 degrees in 1.3 s; Home's two sweeps of 550 ms with 100 ms between).
  static const _durations = [1200, 1300, 2400, 1950];

  @override
  Duration get duration => Duration(milliseconds: _durations[widget.tab]);
  @override
  int bounceOf(NavTabIcon w) => w.bounce;

  @override
  Widget build(BuildContext context) {
    final glyph = NavGlyph.tabs[widget.tab];
    return RepaintBoundary(
      // Its own layer: its animation repaints only itself.
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final t = controller.isAnimating ? controller.value : 0.0;
          final painter = NavIconPainter(glyph, widget.tab, widget.color, t);
          final icon = CustomPaint(size: Size.square(widget.size), painter: painter);
          // Settings turns the whole icon, at one even speed: no easing, no
          // overshoot (OpenFinances's gear).
          return widget.tab == 3 ? Transform.rotate(angle: t * NavIconPainter.turn, child: icon) : icon;
        },
      ),
    );
  }
}

/// Paints tab [tab]'s icon at moment [t] of its animation (0: at rest).
class NavIconPainter extends CustomPainter {
  const NavIconPainter(this.glyph, this.tab, this.color, this.t);

  final NavGlyph glyph;
  final int tab;
  final Color color;
  final double t;

  /// Settings turns by this much (radians), half a circle: the shape looks
  /// the same after that (not after a third of one: its corners differ), so it
  /// ends looking as it started.
  static const double turn = math.pi;

  // ---- Home: a rounded square with a pulse cut through it, edge to edge -----

  /// The pulse at rest, in the square's 1 x 1 box: flat, a small peak, a deep
  /// trough, a tall peak, flat again. Its flats run past the square's sides.
  static const _pulse = <Offset>[
    Offset(-.1, .55),
    Offset(.22, .55),
    Offset(.34, .39),
    Offset(.47, .73),
    Offset(.62, .28),
    Offset(.76, .55),
    Offset(1.1, .55),
  ];

  /// The other pulse a run turns it into: a dip first, then one tall peak.
  static const _pulseOther = <Offset>[
    Offset(-.1, .55),
    Offset(.24, .55),
    Offset(.36, .71),
    Offset(.50, .28),
    Offset(.64, .65),
    Offset(.74, .55),
    Offset(1.1, .55),
  ];
  static const double _lineW = .07;

  /// The width of the gap a sweep carries across (a monitor's erase bar).
  static const double _gapW = .3;

  /// A run is a heartbeat's two beats (developer, 2026-12-06): the first
  /// sweep turns the pulse into the other, a breath, then the second sweep
  /// turns it back. Each sweep starts quick and gets much quicker.
  static const double _sweepEnd = 550 / 1200, _sweepAgain = 650 / 1200;

  static Path _line(List<Offset> points) {
    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final o in points.skip(1)) {
      line.lineTo(o.dx, o.dy);
    }
    return line;
  }

  static final Path _lineRest = _line(_pulse), _lineOther = _line(_pulseOther);

  void _home(Canvas canvas, Paint ink) {
    final cut = Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = _lineW
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.butt
      ..isAntiAlias = true;
    // Which sweep, how far along it (0 to 1, quickening), and what is ahead of
    // and behind its gap.
    final first = t < _sweepEnd;
    final sweeping = t > 0 && t < 1 && (first || t >= _sweepAgain);
    final u = first ? t / _sweepEnd : (t - _sweepAgain) / (1 - _sweepAgain);
    final head = (.2 * u + .8 * u * u) * (1 + _gapW);
    final ahead = first ? _lineRest : _lineOther, behind = first ? _lineOther : _lineRest;
    final settled = t >= _sweepEnd && t < _sweepAgain ? _lineOther : _lineRest;

    canvas.saveLayer(const Rect.fromLTWH(-.1, -.1, 1.2, 1.2), Paint());
    canvas.drawPath(glyph.path, ink);
    if (!sweeping) {
      canvas.drawPath(settled, cut);
    } else {
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(head, -.2, 1.2, 1.2))
        ..drawPath(ahead, cut)
        ..restore()
        ..save()
        ..clipRect(Rect.fromLTRB(-.2, -.2, head - _gapW, 1.2))
        ..drawPath(behind, cut)
        ..restore();
    }
    canvas.restore();
  }

  // ---- Statistics: a ring cut in three; each piece is swept in ----------------

  /// The ring in the 1 x 1 box (measured on the file's own paths: it matches
  /// them), and the width of the gaps its pieces are cut apart by.
  static const _centre = Offset(0.50044, 0.49956);
  static const double _outer = 0.50044, _inner = 0.19053, _gap = 0.0586;

  /// The cuts' places: straight up, to the right, and a half way down that
  /// quarter. They never move.
  static const _cutAngles = [-math.pi / 2, 0.0, math.pi / 4];
  static const _bounds = Rect.fromLTWH(-.1, -.1, 1.2, 1.2);

  /// The ring with its three cuts, drawn into a layer of its own.
  void _ring(Canvas canvas, Paint ink) {
    canvas.saveLayer(_bounds, Paint());
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(Rect.fromCircle(center: _centre, radius: _outer))
        ..addOval(Rect.fromCircle(center: _centre, radius: _inner)),
      ink,
    );
    final cut = Paint()
      ..blendMode = BlendMode.clear
      ..isAntiAlias = true;
    for (final angle in _cutAngles) {
      canvas
        ..save()
        ..translate(_centre.dx, _centre.dy)
        ..rotate(angle)
        ..drawRect(const Rect.fromLTRB(0, -_gap / 2, _outer + .1, _gap / 2), cut)
        ..restore();
    }
    canvas.restore();
  }

  void _pie(Canvas canvas, Paint ink) {
    // The ring eases back, and each of its three pieces is brought forward
    // again from its own start, clockwise, on one ease in and out: they begin
    // and end together, so the longer a piece the faster its edge goes. It
    // ends as the icon.
    final sweep = Curves.easeInOutCubic.transform((t / .9).clamp(0.0, 1.0));
    final back = 1 - .7 * Curves.easeOut.transform((t / .1).clamp(0.0, 1.0));
    canvas.saveLayer(_bounds, Paint()..color = Color.fromRGBO(0, 0, 0, back));
    _ring(canvas, ink);
    canvas.restore();
    if (sweep <= 0) return;
    canvas.save();
    if (sweep < 1) {
      final wedges = Path();
      for (var i = 0; i < _cutAngles.length; i++) {
        final from = _cutAngles[i];
        final to = i + 1 < _cutAngles.length ? _cutAngles[i + 1] : _cutAngles[0] + 2 * math.pi;
        wedges
          ..moveTo(_centre.dx, _centre.dy)
          ..arcTo(Rect.fromCircle(center: _centre, radius: 1), from, (to - from) * sweep, false)
          ..close();
      }
      canvas.clipPath(wedges);
    }
    _ring(canvas, ink);
    canvas.restore();
  }

  // ---- Journal: "Notebook"; a third line is carved, then fades --------------

  /// The notebook's lines in the 64 px icon: 3 thick, round ended, from x 27.8,
  /// 21 long, 8 apart; the third goes under the second.
  static const double _lineX = 27.8 / 64, _lineH = 3 / 64, _lineY = 30.5 / 64, _lineLong = 21 / 64;

  void _notebook(Canvas canvas, Paint ink) {
    // Carved slowly to four fifths of the others' length, held a moment,
    // then it fades out (the page fills it back in).
    final carved = Curves.easeInOutSine.transform((t / .62).clamp(0.0, 1.0));
    final fade = ((t - .74) / .26).clamp(0.0, 1.0);
    final width = _lineLong * .8 * carved;
    RRect line(double w) => RRect.fromLTRBR(_lineX, _lineY, _lineX + w, _lineY + _lineH, Radius.circular(math.min(_lineH, w) / 2));
    canvas.saveLayer(const Rect.fromLTWH(-.1, -.1, 1.2, 1.2), Paint());
    canvas.drawPath(glyph.path, ink);
    if (width > .001) {
      canvas.drawRRect(
        line(math.max(width, .001)),
        Paint()
          ..blendMode = BlendMode.clear
          ..isAntiAlias = true,
      );
    }
    canvas.restore();
    if (fade > 0) {
      canvas.drawRRect(line(_lineLong * .8), Paint()..color = color.withValues(alpha: color.a * fade));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = color
      ..isAntiAlias = true;
    canvas.save();
    glyph.fit(canvas, size.width);
    if (tab == 0) {
      _home(canvas, ink);
    } else if (t == 0 || tab == 3) {
      canvas.drawPath(glyph.path, ink);
    } else {
      switch (tab) {
        case 1:
          _pie(canvas, ink);
        default:
          _notebook(canvas, ink);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(NavIconPainter old) => old.color != color || old.t != t || old.tab != tab;
}

/// A closed outline around the middle of a 512 px icon, from its edge's
/// distance to the middle every half degree from 0° to 45° ([radii], 91
/// of them); the rest mirrors it (the shape is symmetric 8 ways).
Path _outline(List<double> radii) {
  final p = Path();
  // Every 2° is plenty (a chord strays under 0.05 px from the curve).
  for (var k = 0; k < 720; k += 4) {
    final q = k % 180; // within a quarter
    final r = radii[q <= 90 ? q : 180 - q];
    final a = k * math.pi / 360;
    final pt = Offset(256 + r * math.cos(a), 256 + r * math.sin(a));
    k == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}


/// The "+"'s rounded square (Icon Mart's "Add"): its edge's distance from
/// the middle of the 512 px icon every half degree, 0° to 45°, measured on
/// the owner's image (traced back, it matches it to the pixel).
const List<double> _addRadii = [
  175.68,
  175.68,
  175.68,
  175.68,
  175.72,
  175.77,
  175.84,
  175.92,
  176.00,
  176.07,
  176.17,
  176.26,
  176.39,
  176.50,
  176.66,
  176.79,
  176.98,
  177.14,
  177.32,
  177.53,
  177.76,
  178.00,
  178.25,
  178.52,
  178.80,
  179.08,
  179.35,
  179.61,
  179.90,
  180.20,
  180.53,
  180.85,
  181.20,
  181.58,
  181.97,
  182.38,
  182.80,
  183.21,
  183.62,
  184.06,
  184.50,
  184.93,
  185.41,
  185.93,
  186.46,
  186.99,
  187.50,
  188.05,
  188.59,
  189.15,
  189.76,
  190.39,
  190.99,
  191.62,
  192.27,
  192.91,
  193.61,
  194.31,
  195.00,
  195.74,
  196.46,
  197.24,
  197.95,
  198.65,
  199.36,
  200.09,
  200.60,
  201.31,
  201.84,
  202.48,
  202.86,
  203.49,
  203.95,
  204.31,
  204.80,
  205.27,
  205.59,
  205.85,
  206.16,
  206.48,
  206.78,
  206.97,
  207.24,
  207.40,
  207.58,
  207.69,
  207.87,
  207.96,
  208.05,
  208.07,
  208.06,
];

final Path _addSquare = _outline(_addRadii);

/// What the bottom bar's "+" opens: the SHEET (or page), never what's
/// preset in it. The plus tilts only when this changes (OpenFinances's
/// rule). A new kind of add gets its own value here.
enum AddSheet {
  /// A new entry (Home, Statistics, Settings): the entry page, after
  /// choosing a tracker when there are several.
  entry,

  /// A new tracker (the trackers page): the templates, then the editor.
  tracker,

  /// A new Journal note (the Journal): the note sheet.
  note,
}

/// The bottom bar's "+" (Icon Mart's "Add": its rounded square and its
/// plus on it). [adds] is the sheet it opens here ([AddSheet]): when that
/// changes, from one page or tab to another or back, the plus tilts a
/// little to the right, then to the left, and settles (a tap alone
/// doesn't, nor a change of what's preset in the same sheet). Only the bar
/// on top plays it: a page pushed over the main page brings its own bar,
/// and going back to the main page's is a change too.
class AddNavIcon extends StatefulWidget {
  const AddNavIcon({
    super.key,
    required this.adds,
    required this.color,
    required this.size,
    required this.plusColor,
  });

  final AddSheet adds;
  final Color color;
  final double size;

  /// How many tilts have started (tests check the rule with it).
  @visibleForTesting
  static int debugTilts = 0;

  /// The plus's own color, drawn on the square (opaque, not a cut-out).
  final Color plusColor;

  @override
  State<AddNavIcon> createState() => _AddNavIconState();
}

class _AddNavIconState extends State<AddNavIcon>
    with SingleTickerProviderStateMixin {
  /// The bars showing, oldest first (the last one is on top).
  static final List<_AddNavIconState> _live = [];

  /// What the "+" on top opened when it was last seen.
  static AddSheet? _shown;

  late final AnimationController _tilt = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
  );

  @override
  void initState() {
    super.initState();
    _live.add(this);
    _cameOnTop();
  }

  /// This bar is on top now (or what it adds changed): tilt if the "+" now
  /// does something else.
  void _cameOnTop() {
    // Not over itself: a tilt still playing plays on.
    if (_shown != null && _shown != widget.adds && !_tilt.isAnimating) {
      AddNavIcon.debugTilts++;
      _tilt.forward(from: 0);
    }
    _shown = widget.adds;
  }

  @override
  void didUpdateWidget(covariant AddNavIcon old) {
    super.didUpdateWidget(old);
    if (_live.isNotEmpty && _live.last == this && old.adds != widget.adds) {
      _cameOnTop();
    }
  }

  @override
  void dispose() {
    final top = _live.isNotEmpty && _live.last == this;
    _live.remove(this);
    // Back to the bar below: it shows what it adds again. After this frame:
    // the tree is being torn down now, nothing may start building.
    if (top && _live.isNotEmpty) {
      final below = _live.last;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (below.mounted && _live.isNotEmpty && _live.last == below) {
          below._cameOnTop();
        }
      });
    }
    _tilt.dispose();
    super.dispose();
  }

  /// The plus's turn (radians, clockwise) at [t]: right, then left, then
  /// home, easing in and out.
  static double _angle(double t) =>
      22 * math.pi / 180 * math.sin(2 * math.pi * t) * math.sin(math.pi * t);

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    // Its own layer: its animation repaints only itself.
    child: AnimatedBuilder(
      animation: _tilt,
      builder: (context, _) => CustomPaint(
        size: Size.square(widget.size),
        painter: _AddPainter(
          widget.color,
          widget.plusColor,
          _tilt.isAnimating ? _angle(_tilt.value) : 0,
        ),
      ),
    ),
  );
}

class _AddPainter extends CustomPainter {
  const _AddPainter(this.color, this.plusColor, this.angle);
  final Color color, plusColor;
  final double angle;

  /// The plus in the 512 px icon: two bars 212 long and 32 thick with round
  /// ends, crossing in the middle; from the middle to an end's center: 90.
  static const double _arm = 90, _thick = 32;

  /// One bar of the plus, lying [angle] (radians) off level.
  static Path _bar(double angle) {
    const end = _arm + _thick / 2;
    final level = Path()
      ..addRRect(
        RRect.fromLTRBR(
          256 - end,
          256 - _thick / 2,
          256 + end,
          256 + _thick / 2,
          const Radius.circular(_thick / 2),
        ),
      );
    final turn = Matrix4.identity()
      ..translateByDouble(256, 256, 0, 1)
      ..rotateZ(angle)
      ..translateByDouble(-256, -256, 0, 1);
    return level.transform(turn.storage);
  }

  /// The plus at rest, worked out once.
  static final Path _rest = _plus(0);

  static Path _plus(double angle) =>
      Path.combine(PathOperation.union, _bar(angle), _bar(angle + math.pi / 2));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 512);
    canvas.drawPath(_addSquare, Paint()..color = color);
    canvas.drawPath(
      angle == 0 ? _rest : _plus(angle),
      Paint()..color = plusColor,
    );
  }

  @override
  bool shouldRepaint(_AddPainter old) =>
      old.color != color || old.plusColor != plusColor || old.angle != angle;
}

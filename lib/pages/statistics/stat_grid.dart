// lib/pages/statistics/stat_grid.dart
// Statistics' figures set in boxes (developer, 2026-12-01: loose words "spread
// randomly on a plate"). A table is a block of cells a part gap apart, rounded
// at its corners only: headings and names in the deeper tone, figures in the
// other ([StatGrid]); a titled block is its title's band with its content
// joined under it ([StatBox]).

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/segmented_pills.dart';
import '../tracker/tracker_text.dart';
import '../../shared/ui/justified_chips.dart' show inkTextWidth;
import '../../shared/ui/split_chip.dart' show kPartGap;
import '../../shared/ui/surfaces.dart';

const double _kRadius = 12, _kPadH = 8, _kPadV = 9;

/// The time frames a section looks back over, in days (0: everything), and the
/// one it starts with.
const List<int> kStatFrames = [30, 90, 365, 0];
const int kStatFrame = 90;

/// The frame picked under [pick], in days (null: everything).
int? statFrame(SettingsProvider settings, String pick) {
  final kept = int.tryParse(settings.statsPicks(pick)?.firstOrNull ?? '');
  final frame = kStatFrames.contains(kept) ? kept! : kStatFrame;
  return frame == 0 ? null : frame;
}

/// A section's time frame, picked and said once.
class FramePills extends StatelessWidget {
  const FramePills({super.key, required this.pick});

  /// Its key in the settings.
  final String pick;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    return SegmentedPills<int>(
      key: ValueKey(pick),
      radius: 12,
      options: {
        for (final f in kStatFrames)
          f: switch (f) {
            0 => l.allShort,
            365 => l.statsFrameYear,
            _ => context.digits(l.statsFrameDays(f)),
          },
      },
      selected: statFrame(settings, pick) ?? 0,
      onChanged: (f) => settings.setStatsPicks(pick, ['$f']),
    );
  }
}

/// Said, greyed, where there is too little to show a figure: the figure itself
/// is left out (developer, 2026-12-01).
class NotEnough extends StatelessWidget {
  const NotEnough({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: InkText(
          AppLocalizations.of(context)!.notEnoughData,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: .7)),
        ),
      );
}

/// A cell's figure, with a smaller line under it.
class StatText {
  const StatText(this.text, {this.sub, this.faint = false, this.key});

  final String text;
  final String? sub;

  /// Nothing to show: said faintly.
  final bool faint;
  final Key? key;
}

/// A row: what names it (words, or a [mark] alone) and its figures.
class StatRow {
  const StatRow({this.label, this.mark, required this.cells, this.key});

  final String? label;
  final Widget? mark;
  final List<StatText> cells;
  final Key? key;
}

/// The heading style, and a figure's.
TextStyle statLabelStyle(BuildContext context) => TextStyle(
    fontSize: 12, fontWeight: FontWeight.w600, height: 1.2, color: Theme.of(context).colorScheme.onSurfaceVariant);
const TextStyle _figure = TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.2);

Widget _cell(Widget child, Color color, {Key? key}) => Container(
      key: key,
      color: color,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: _kPadH, vertical: _kPadV),
      child: child,
    );

/// [rows] joined, side by side, as one block.
Widget _block(List<Widget> rows) => ClipRRect(
      borderRadius: BorderRadius.circular(_kRadius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, row) in rows.indexed) ...[if (i > 0) const SizedBox(height: kPartGap), row],
        ],
      ),
    );

/// Cells in one row, all as tall as the tallest; [widths] their shares (0:
/// [markWidth]).
Widget _line(List<Widget> cells, List<int> widths, double markWidth, {Key? key}) => IntrinsicHeight(
      key: key,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, c) in cells.indexed) ...[
            if (i > 0) const SizedBox(width: kPartGap),
            if (widths[i] == 0) SizedBox(width: markWidth, child: c) else Expanded(flex: widths[i], child: c),
          ],
        ],
      ),
    );

class StatGrid extends StatelessWidget {
  const StatGrid({super.key, this.title, this.heads, required this.rows, this.foot});

  /// A band over the whole table.
  final Widget? title;

  /// The figures' headings, one a column.
  final List<String>? heads;
  final List<StatRow> rows;

  /// A line under the whole table.
  final String? foot;

  static const double _markWidth = 40;

  @override
  Widget build(BuildContext context) {
    final head = context.raisedBy(2), body = context.raised;
    final label = statLabelStyle(context);
    final columns = rows.isEmpty ? 0 : rows.first.cells.length;
    final marks = rows.every((r) => r.label == null);
    // The names' column is a little wider than a figure's.
    final widths = [marks ? 0 : 4, for (var i = 0; i < columns; i++) 3];

    Widget words(String text, TextStyle style) => InkText(text, textAlign: TextAlign.center, style: style);
    Widget figure(StatText t) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            words(t.text, t.faint ? label : _figure),
            if (t.sub != null) words(t.sub!, label),
          ],
        );
    Widget name(StatRow r) => r.mark ?? words(r.label ?? '', label);

    return LayoutBuilder(builder: (context, box) {
      // Side by side where every word fits whole; else each row's figures
      // under its name, each beside its heading (P15: large text broke words).
      final room = box.maxWidth - (marks ? _markWidth : 0) - kPartGap * columns;
      final shares = widths.fold(0, (a, b) => a + b);
      double inside(int column) => shares == 0 ? 0 : room * widths[column] / shares - 2 * _kPadH;
      bool fits(String text, TextStyle style, int column) => inkTextWidth(context, text, style) + 1 <= inside(column);
      final beside = (heads == null || [for (final (i, h) in heads!.indexed) fits(h, label, i + 1)].every((x) => x)) &&
          rows.every((r) =>
              (r.label == null || fits(r.label!, label, 0)) &&
              [
                for (final (i, t) in r.cells.indexed)
                  fits(t.text, t.faint ? label : _figure, i + 1) && (t.sub == null || fits(t.sub!, label, i + 1)),
              ].every((x) => x));
      return _block([
        if (title != null) _cell(title!, head),
        if (beside) ...[
          if (heads != null)
            _line([_cell(const SizedBox.shrink(), head), for (final h in heads!) _cell(words(h, label), head)], widths,
                _markWidth),
          for (final r in rows)
            _line([
              _cell(name(r), head),
              for (final t in r.cells) _cell(figure(t), body, key: t.key),
            ], widths, _markWidth, key: r.key),
        ] else
          for (final r in rows)
            _block([
              _cell(name(r), head, key: r.key),
              for (final (i, t) in r.cells.indexed)
                _cell(
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 4,
                    children: [if (heads != null) words(heads![i], label), figure(t)],
                  ),
                  body,
                  key: t.key,
                ),
            ]),
        if (foot != null) _cell(words(foot!, label), head),
      ]);
    });
  }
}

/// A titled block: [title] on its band, [child] joined under it.
class StatBox extends StatelessWidget {
  const StatBox({super.key, required this.title, this.child, this.foot});

  final String title;
  final Widget? child;

  /// A line under the content, in its own band.
  final String? foot;

  @override
  Widget build(BuildContext context) => _block([
        _cell(
          InkText(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3)),
          context.raisedBy(2),
        ),
        if (child != null) Container(color: context.raised, padding: const EdgeInsets.all(12), child: child),
        if (foot != null)
          _cell(InkText(foot!, textAlign: TextAlign.center, style: statLabelStyle(context)), context.raisedBy(2)),
      ]);
}

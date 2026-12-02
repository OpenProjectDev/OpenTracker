// lib/pages/tracker/tracker_chips.dart
// The trackers as chips in a row that scrolls sideways, as OpenFinances's
// category chips: Home's filter (one picked, or none; developer, 2026-11-17)
// and Statistics' choice of trackers (any number; developer, 2026-11-29).

import 'package:flutter/material.dart';

import '../../aggregation/tracker_ref.dart';
import '../../shared/ui/fold_section.dart' show kSectionRowGap;
import '../../shared/ui/icon_picker_page.dart' show TrackerIcon;
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/scroll_hint.dart';
import '../../shared/ui/segmented_pills.dart';
import '../../shared/ui/surfaces.dart';

class TrackerChips extends StatelessWidget {
  const TrackerChips({super.key, required this.refs, required this.picked, required this.onPick, required this.prefix});

  final List<TrackerRef> refs;

  /// The ones tinted.
  final Set<String> picked;
  final ValueChanged<String> onPick;

  /// Each chip's key is `<prefix>_<tracker id>`.
  final String prefix;

  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      child: HintedScroll(
        id: ScrollHint.chipsRow,
        builder: (context, scroll) => ListView.separated(
          controller: scroll,
          scrollDirection: Axis.horizontal,
          itemCount: refs.length,
          separatorBuilder: (_, _) => const SizedBox(width: kSectionRowGap),
          itemBuilder: (context, i) {
            final r = refs[i];
            final on = picked.contains(r.id);
            final base = context.raised;
            return Semantics(
              button: true,
              toggled: on,
              label: r.name,
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('${prefix}_${r.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onPick(r.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: on ? SegmentedPills.selectedColor(scheme, base) : base,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TrackerIcon(r.tracker.iconName, size: 18, color: Color(r.tracker.colorValue)),
                      const SizedBox(width: 8),
                      InkText(
                        r.name,
                        maxLines: 1,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

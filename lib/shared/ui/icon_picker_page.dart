import 'package:flutter/material.dart';
import 'package:opentracker/l10n/generated/app_localizations.dart';
import 'package:opentracker/shared/ui/app_icons.dart';
import 'package:opentracker/shared/ui/entry_fields.dart';
import 'package:opentracker/shared/ui/ink_text.dart';
import 'package:opentracker/shared/ui/uicons.g.dart';
import 'device_text_menu.dart';

/// A saved icon name as an icon: a Solid Rounded UIcon by its name
/// ([kUIconsSolid]), or null for no name or one the font doesn't have.
IconData? trackerIconData(String? name) => name == null ? null : kUIconsSolid[name];

/// An icon by its saved name (as [IconPickerPage] returns it), at [size] in
/// [color] (the surrounding IconTheme's when null). No name, or one the font
/// doesn't have, draws nothing in the icon's place.
/// OpenFinances's `CategoryIcon`, without its default category image.
class TrackerIcon extends StatelessWidget {
  const TrackerIcon(this.name, {super.key, this.size, this.color});

  final String? name;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final icon = trackerIconData(name);
    if (icon == null) {
      return SizedBox.square(dimension: size ?? IconTheme.of(context).size ?? 24);
    }
    return Icon(icon, size: size, color: color);
  }
}

/// Opens [IconPickerPage] over the page and resolves to the picked icon's
/// name, or null when it's closed without a pick.
Future<String?> showIconPicker(BuildContext context, {String? initial}) =>
    Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => IconPickerPage(initial: initial),
        fullscreenDialog: true,
      ),
    );

/// ================= ICON PICKER PAGE =================

/// Picks an icon: "All" (every icon, with a search over their names and the
/// groups' names) first, then the groups. Pops the picked icon's name
/// ([kUIconsSolid]'s key). OpenFinances's category icon picker.
class IconPickerPage extends StatefulWidget {
  const IconPickerPage({super.key, this.initial});

  /// The icon now chosen (tinted in the grid), by name.
  final String? initial;

  static const double _glyph = 22.0;

  @override
  State<IconPickerPage> createState() => _IconPickerPageState();
}

class _IconPickerPageState extends State<IconPickerPage> {
  final _search = TextEditingController();

  /// The groups' icons first, then every other UIcon (by name).
  static final List<String> _all = () {
    final seen = <String>{};
    return [
      for (final (_, names) in kUIconGroups)
        for (final n in names)
          if (seen.add(n)) n,
      for (final n in kUIconsSolid.keys)
        if (seen.add(n)) n,
    ];
  }();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _groupLabel(AppLocalizations l, String key) => switch (key) {
    'Time' => l.iconGroupTime,
    'Sleep' => l.iconGroupSleep,
    'Body' => l.iconGroupBody,
    'Fitness' => l.iconGroupFitness,
    'Food' => l.iconGroupFood,
    'Medicine' => l.iconGroupMedicine,
    'Mind' => l.iconGroupMind,
    'Social' => l.iconGroupSocial,
    'Habits' => l.iconGroupHabits,
    'Home' => l.iconGroupHome,
    _ => l.iconGroupOther,
  };

  /// The groups whose name (in either language) holds what's typed, then
  /// icons whose name has a part starting with each word typed ("car" finds
  /// car-side and card, not scarf), exact parts first.
  List<String> _found(AppLocalizations l) {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return _all;
    final out = <String>[];
    final seen = <String>{};
    void add(String n) {
      if (seen.add(n)) out.add(n);
    }

    for (final (key, names) in kUIconGroups) {
      if (_groupLabel(l, key).toLowerCase().contains(q) ||
          key.toLowerCase().contains(q)) {
        names.forEach(add);
      }
    }
    final words = q.split(RegExp(r'[\s-]+')).where((w) => w.isNotEmpty);
    final exact = <String>[];
    final prefix = <String>[];
    for (final name in kUIconsSolid.keys) {
      final parts = name.split('-');
      if (!words.every((w) => parts.any((p) => p.startsWith(w)))) continue;
      (words.every(parts.contains) ? exact : prefix).add(name);
    }
    exact.forEach(add);
    prefix.forEach(add);
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    void pick(String name) => Navigator.pop(context, name);

    return DefaultTabController(
      length: 1 + kUIconGroups.length,
      child: Scaffold(
        appBar: AppBar(
          title: InkText(l.pickIconTitle),
          leading: Semantics(
            label: l.close,
            child: IconButton(
              key: const ValueKey('iconPicker.close'),
              icon: const ImageIcon(AppIcons.close, size: 16),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: l.allShort),
              for (final (key, _) in kUIconGroups)
                Tab(text: _groupLabel(l, key)),
            ],
          ),
        ),
        backgroundColor: scheme.surface,
        body: TabBarView(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: InkField(
                    controller: _search,
                    hint: l.searchIcons,
                    builder: (shown) => TextField(
                      contextMenuBuilder: deviceTextMenu,
                      key: const ValueKey('iconPicker.search'),
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      textAlign: TextAlign.center,
                      decoration: entryFieldDecoration(
                        context,
                        shown: shown,
                        suffixIcon: ClearWhenFilled(
                          controller: _search,
                          onClear: () => setState(_search.clear),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: _IconGrid(
                    icons: _found(l),
                    initial: widget.initial,
                    onPick: pick,
                  ),
                ),
              ],
            ),
            for (final (_, names) in kUIconGroups)
              _IconGrid(
                icons: names,
                initial: widget.initial,
                onPick: pick,
              ),
          ],
        ),
      ),
    );
  }
}

class _IconGrid extends StatelessWidget {
  const _IconGrid({
    required this.icons,
    required this.initial,
    required this.onPick,
  });

  final List<String> icons;
  final String? initial;
  final ValueChanged<String> onPick;

  static const double _glyph = IconPickerPage._glyph;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 72,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 1,
      ),
      padding: const EdgeInsets.all(8),
      itemCount: icons.length,
      itemBuilder: (context, i) {
        final name = icons[i];
        final selected = name == initial;
        return InkWell(
          key: ValueKey('icon.$name'),
          onTap: () => onPick(name),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: selected
                  ? scheme.primary.withValues(alpha: 0.2)
                  : scheme.surfaceContainerHigh,
            ),
            child: TrackerIcon(name, size: _glyph),
          ),
        );
      },
    );
  }
}

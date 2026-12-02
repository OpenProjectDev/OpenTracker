// "New tracker" (developer, 2026-11-19): a sheet of premade templates, so a
// person need not go through the advanced setup, and "Custom" for the blank
// editor. A template opens the editor prefilled with one Save; nothing is
// created until then. Its rows are the chooser's: an icon in its color and a
// name.

import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../../models/tracker_templates.dart';
import '../../shared/ui/entry_fields.dart';
import '../../shared/ui/fold_section.dart' show kSectionRowGap;
import '../../shared/ui/icon_picker_page.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/surfaces.dart';
import 'edit_tracker_page.dart';
import 'sheet_parts.dart';

/// What the gallery returns for "Custom".
const Object _custom = 'custom';

/// Opens the gallery, then the editor: blank for "Custom", else prefilled
/// from the template picked. Closing the gallery creates nothing.
Future<void> showNewTracker(BuildContext context) async {
  final l = AppLocalizations.of(context)!;
  final picked = await showTrackerSheet<Object>(context, const TemplateGallery(), pinned: true);
  if (picked == null || !context.mounted) return;
  if (picked is TrackerTemplate) {
    await showTrackerEditor(context, template: picked.draft(l));
  } else {
    await showTrackerEditor(context);
  }
}

class TemplateGallery extends StatelessWidget {
  const TemplateGallery({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final rows = <Widget>[
      _GalleryRow(
        key: const ValueKey('templateCustom'),
        icon: TrackerIcon('plus', size: 22, color: scheme.onSurface),
        label: l.tplCustom,
        onTap: () => Navigator.of(context).pop(_custom),
      ),
      for (final t in kTrackerTemplates)
        _GalleryRow(
          key: ValueKey('template_${t.id}'),
          icon: TrackerIcon(t.icon, size: 22, color: Color(t.colorValue)),
          label: t.name(l),
          onTap: () => Navigator.of(context).pop(t),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                InkText(
                  l.newTracker,
                  key: const ValueKey('galleryTitle'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: kSheetTitleSize, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: kSheetRowGap * 2),
                for (final (i, r) in rows.indexed) ...[
                  if (i > 0) const SizedBox(height: kSectionRowGap),
                  r,
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GalleryRow extends StatelessWidget {
  const _GalleryRow({super.key, required this.icon, required this.label, required this.onTap});

  final Widget icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: kSheetButtonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              icon,
              const SizedBox(width: 12),
              Expanded(
                child: InkText(
                  label,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: scheme.onSurface),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

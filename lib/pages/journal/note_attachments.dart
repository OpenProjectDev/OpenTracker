// lib/pages/journal/note_attachments.dart
// A note's photos and files, under its words (developer, 2026-11-30): a photo
// shown (a tap opens it whole), a file a row with its name and size (a tap
// hands it to another app through the system's share sheet). Each has a trash,
// asking first.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../l10n/generated/app_localizations.dart';
import '../../models/journal_note.dart';
import '../../providers/journal_provider.dart';
import '../../shared/ui/app_icons.dart';
import '../../shared/ui/icon_picker_page.dart' show TrackerIcon;
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/surfaces.dart';
import '../../shared/ui/swipe_row.dart';
import '../tracker/tracker_text.dart';

/// [bytes] as a person reads it: "340 KB", "2.4 MB".
String fileSize(BuildContext context, int bytes) => context.digits(bytes < 1024 * 1024
    ? '${(bytes / 1024).ceil()} KB'
    : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB');

class NoteAttachments extends StatelessWidget {
  const NoteAttachments({super.key, required this.note});

  final JournalNote note;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, a) in note.attachments.indexed) ...[
            if (i > 0) const SizedBox(height: 8),
            _Attachment(key: ValueKey('attachment_${a.file}'), note: note, attachment: a),
          ],
        ],
      );
}

class _Attachment extends StatefulWidget {
  const _Attachment({super.key, required this.note, required this.attachment});

  final JournalNote note;
  final JournalAttachment attachment;

  @override
  State<_Attachment> createState() => _AttachmentState();
}

class _AttachmentState extends State<_Attachment> {
  late final Future<String> _path = context.read<JournalProvider>().files.pathOf(widget.attachment.file);

  /// Handed on under the name the person knows it by, not the one it is
  /// kept under (a file shared by its path keeps the path's).
  Future<void> _share() async {
    final bytes = await context.read<JournalProvider>().files.read(widget.attachment.file);
    if (bytes == null) return;
    // A name only, whatever a backup says it is.
    var name = widget.attachment.name.replaceAll(RegExp(r'[/\\\x00]'), '_').trim();
    if (name.isEmpty || name == '.' || name == '..') name = widget.attachment.file;
    await SharePlus.instance.share(
      ShareParams(files: [XFile.fromData(bytes, name: name)], fileNameOverrides: [name]),
    );
  }

  Future<void> _remove() async {
    final l = AppLocalizations.of(context)!;
    final journal = context.read<JournalProvider>();
    final ok = await confirmDeleteSheet(context, title: l.deleteAttachment, message: widget.attachment.name);
    if (!ok) return;
    await journal.removeAttachment(widget.note.id, widget.attachment.file);
  }

  Widget _trash() => Semantics(
        button: true,
        label: AppLocalizations.of(context)!.deleteAttachment,
        excludeSemantics: true,
        child: GestureDetector(
          key: ValueKey('removeAttachment_${widget.attachment.file}'),
          behavior: HitTestBehavior.opaque,
          onTap: _remove,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: kStrongRed, borderRadius: BorderRadius.circular(10)),
            child: const Center(child: ImageIcon(AppIcons.trash, size: 16, color: Colors.white)),
          ),
        ),
      );

  /// [trash]: false where the photo's own sits over it.
  Widget _row({bool trash = true}) {
    final scheme = Theme.of(context).colorScheme;
    final a = widget.attachment;
    final style = Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, fontWeight: FontWeight.w600);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _share,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsetsDirectional.fromSTEB(24, 8, 8, 8),
          decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(12)),
          child: Row(
            children: [
              TrackerIcon(a.image ? 'picture' : 'clip', size: 18, color: scheme.onSurface),
              const SizedBox(width: 10),
              // A file's name keeps its own direction.
              Expanded(child: InkText(a.name, style: style, textDirection: TextDirection.ltr)),
              const SizedBox(width: 8),
              // A value keeps its own direction: "۳۴۰ KB" in Persian too.
              InkText(fileSize(context, a.size),
                  style: style.copyWith(color: scheme.onSurfaceVariant, fontSize: 12.5),
                  textDirection: TextDirection.ltr),
              const SizedBox(width: 8),
              // A photo's own trash sits over it: its room kept clear.
              if (trash) _trash() else const SizedBox(width: 36),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.attachment.image) return _row();
    return FutureBuilder<String>(
      future: _path,
      builder: (context, snapshot) {
        final path = snapshot.data;
        if (path == null) return const SizedBox(height: 52);
        return Stack(
          children: [
            Semantics(
              button: true,
              image: true,
              label: widget.attachment.name,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute(builder: (_) => _PhotoPage(path: path, onShare: _share)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  // Its room is there before it has loaded, so nothing
                  // under it moves into the trash's place.
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 120, maxHeight: 280),
                    child: Image.file(
                      File(path),
                      width: double.infinity,
                      fit: BoxFit.cover,
                      // Decoded at the screen's width, not the photo's.
                      cacheWidth: (MediaQuery.sizeOf(context).width * MediaQuery.devicePixelRatioOf(context)).round(),
                      // A file gone or unreadable: its name, as a file's row.
                      errorBuilder: (context, _, _) => _row(trash: false),
                    ),
                  ),
                ),
              ),
            ),
            PositionedDirectional(top: 8, end: 8, child: _trash()),
          ],
        );
      },
    );
  }
}

/// A photo whole, to look closer at: pinch to zoom; the red close square and
/// the share square at the bottom.
class _PhotoPage extends StatelessWidget {
  const _PhotoPage({required this.path, required this.onShare});

  final String path;
  final Future<void> Function() onShare;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    Widget square(String key, String label, Widget icon, Color color, VoidCallback onTap) => Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: GestureDetector(
            key: ValueKey(key),
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
              child: Center(child: icon),
            ),
          ),
        );
    // A black page: the system's icons over it are light.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: InteractiveViewer(
                  maxScale: 6,
                  child: Center(child: Image.file(File(path), errorBuilder: (_, _, _) => const SizedBox.shrink())),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    square('photoClose', l.close, const TrackerIcon('cross', size: 18, color: Colors.white), kStrongRed,
                        () => Navigator.of(context).pop()),
                    square('photoShare', l.share, TrackerIcon('share', size: 18, color: context.textOnStrong),
                        scheme.primary, onShare),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// lib/pages/settings/about_box.dart
// Settings > About, from OpenFinances's About box: the family's three marks
// (ours, OpenProject's, OpenDesign's), the version with its update check,
// this app and its license, the credits the icons and fonts ask for (in
// their own wording, so in English, left to right, in Manrope), the
// licenses page, and how to reach the developer (email and a bug report).
// The marks and the names open their sites (developer, 2026-11-18: as
// OpenFinances has them). The privacy policy is here too, as Play asks for it
// inside the app.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/branding_screen.dart';
import '../../app/family_marks.dart';
import '../../app/theme.dart';
import '../../shared/ui/app_icons.dart';
import '../../shared/ui/app_notice.dart';
import '../../shared/ui/fold_section.dart';
import '../../shared/ui/glitch_icon.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/justified_chips.dart';
import '../../shared/ui/privacy_sheet.dart';
import '../../shared/ui/split_chip.dart' show kPartGap;
import '../../shared/ui/square_chip.dart';
import '../../shared/ui/surfaces.dart';
import 'licenses_page.dart';

/// Settings' corner radius for chips, buttons and rows (less than a pill).
const double kSettingsChipRadius = 10;
const double _kRowGap = 8;

/// About's email and bug icons, sized to read alike in their chips: the bug's
/// file has far wider margins, and its solid body reads heavier, so a little
/// less ink looks equal (OpenFinances's sizes).
const double _kSupportIcon = 40, _kBugIcon = 54;

/// How much of the bug's file its ink fills (for the glitch's reach).
const double _kBugInk = .64;

const _email = 'hs.96@outlook.com';
const _website = 'https://openproject.website/opentracker/';
const _openProjectSite = 'https://openproject.website';
const _openDesignSite = 'https://openproject.website/opendesign/';
const _repo = 'https://github.com/OpenProjectDev/OpenTracker';
const _playPage = 'https://play.google.com/store/apps/details?id=com.openproject.opentracker';

/// Opens [uri] in another app (the browser, the mail app); a failure notice
/// when nothing can.
Future<void> _open(BuildContext context, String uri) async {
  final notice = AppNotice.of(context);
  final ok = await launchUrl(Uri.parse(uri), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok) notice.show("Couldn't open the link", kind: NoticeKind.failure);
}

class AboutBox extends StatelessWidget {
  const AboutBox({super.key});

  /// The "This app" part: the mark opens it.
  static final _thisApp = GlobalKey<FoldSectionState>();

  /// Flaticon artists whose icons the app draws (ICONS.md). Their licenses
  /// ask for `designed by <author> from Flaticon` in the credits, not which
  /// icon is whose; for the record: Magnific: calendar, eraser, danger,
  /// pie chart (Statistics), calipers (the mark); Maxim Basinski Premium:
  /// check; Dave Gandy: down (the chevrons); ariefstudio: close; Anggara:
  /// pencil; HideMaru: database (Home); Us and Up: notebook (Journal);
  /// Graphics Plazza: settings (Settings); meaicon: percent; Md Tanvirul Haque: trash bin;
  /// KP Arts: undo; Icon Mart: add (the "+"); Google: palette; riajulislam:
  /// fingerprint, GitHub; Arkinasi: ruler and pencil (OpenDesign); gravisio:
  /// AI brain (OpenProject); Assetwave: bracket curly (a JSON backup);
  /// moniruldislam: xls (an Excel backup); ekays.dsgn: title tag (a
  /// backup's name); kmg design: folder (where backups go); wind: loading
  /// (the update check); Hilmy Abiyyu A.: headset (email); Wiwin Winaldi:
  /// bug report.
  static const _artists = [
    'Magnific',
    'Maxim Basinski Premium',
    'Dave Gandy',
    'ariefstudio',
    'Anggara',
    'HideMaru',
    'Us and Up',
    'Graphics Plazza',
    'meaicon',
    'Md Tanvirul Haque',
    'KP Arts',
    'Icon Mart',
    'Google',
    'riajulislam',
    'Arkinasi',
    'gravisio',
    'Assetwave',
    'moniruldislam',
    'ekays.dsgn',
    'kmg design',
    'wind',
    'Hilmy Abiyyu A.',
    'Wiwin Winaldi',
  ];

  @override
  Widget build(BuildContext context) {
    // Read while the person looks here, so the licenses page opens at once.
    preloadLicenses();
    final scheme = Theme.of(context).colorScheme;
    const text = TextStyle(fontFamily: kAboutFont, fontSize: 12.5, height: 1.4);
    final faint = text.copyWith(color: scheme.onSurfaceVariant);
    final strong = text.copyWith(fontSize: 13.5, fontWeight: FontWeight.w600, color: scheme.onSurface);

    // A folding part of credits (closed at first), read from the left.
    Widget box(String id, String title, List<Widget> rows, {Key? key}) => FoldSection(
          key: key,
          id: 'settings.about.$id',
          title: title,
          radius: kSettingsChipRadius,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
        );
    // A credit: its name, then who made it and its license.
    Widget credit(String name, List<String> lines) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkText(name, style: strong),
              for (final t in lines) InkText(t, style: faint),
            ],
          ),
        );

    return aboutText(
      context,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The family's three marks across the row, as equal squares, as
          // OpenFinances shows them: ours (it opens "This app"), OpenProject
          // (the umbrella, in the middle) and OpenDesign, each of the last
          // two opening its site.
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: 'OpenTracker',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _thisApp.currentState?.open(),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Image.asset(kBrandMarkAsset, filterQuality: FilterQuality.medium),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: _kRowGap),
              // Drawn at 256 and scaled to the square (no LayoutBuilder:
              // Settings measures its rows' intrinsic sizes).
              for (final (name, mark, site) in [
                ('OpenProject', FamilyMark.openProject, _openProjectSite),
                ('OpenDesign', FamilyMark.openDesign, _openDesignSite),
              ]) ...[
                Expanded(
                  child: Semantics(
                    button: true,
                    label: name,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _open(context, site),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: FittedBox(child: FamilyMarkView(mark, size: 256)),
                      ),
                    ),
                  ),
                ),
                if (mark == FamilyMark.openProject) const SizedBox(width: _kRowGap),
              ],
            ],
          ),
          const SizedBox(height: _kRowGap),
          const _VersionSection(),
          const SizedBox(height: _kRowGap),
          // The app's own license (its text heads the licenses page).
          box('app', 'This app', key: _thisApp, [
            Padding(padding: const EdgeInsets.only(bottom: 10), child: _ThisAppText(style: faint)),
          ]),
          const SizedBox(height: _kRowGap),
          box('icons', 'Icons', [
            // The mark's own line, as its license words it.
            credit('Calipers', ['icon designed by Magnific from Flaticon']),
            credit('Uicons', ['by Flaticon - flaticon.com/uicons']),
            InkText('Icons designed by these artists from Flaticon', style: strong),
            const SizedBox(height: 8),
            // The artists as chips (a step above the part they're in), in
            // rows that fill the width, like every chip row.
            Builder(
              builder: (context) => JustifiedChips(
                labels: _artists,
                builder: (i, width) => Container(
                  width: width,
                  constraints: const BoxConstraints(minHeight: JustifiedChips.height),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: JustifiedChips.pad),
                  decoration: BoxDecoration(color: context.raised, borderRadius: BorderRadius.circular(10)),
                  child: InkText(
                    _artists[i],
                    style: JustifiedChips.textStyle.copyWith(fontFamily: kAboutFont, color: scheme.onSurface),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ]),
          const SizedBox(height: _kRowGap),
          // The fonts the app bundles.
          box('fonts', 'Fonts', [
            credit('Shabnam', [
              'by Saber Rastikerdar - SIL Open Font License 1.1',
              'Based on DejaVu / Bitstream Vera; Latin from Roboto, Apache License 2.0',
            ]),
            credit('Manrope', ['by Mikhail Sharanda - SIL Open Font License 1.1']),
            credit('Vazirmatn', ['by Saber Rastikerdar - SIL Open Font License 1.1']),
          ]),
          const SizedBox(height: _kRowGap),
          box('privacy', 'Privacy', [
            const Padding(padding: EdgeInsets.only(bottom: 10), child: PrivacyPolicyText(english: true)),
          ]),
          const SizedBox(height: _kRowGap),
          // The licenses, then email and a bug to report (squares, like the
          // color and fingerprint chips).
          SizedBox(
            height: 68,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Builder(
                    builder: (context) => GestureDetector(
                      key: const ValueKey('about.licenses'),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LicensesPage())),
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: context.raised,
                          borderRadius: BorderRadius.circular(kSettingsChipRadius),
                        ),
                        child: InkText(
                          'Licenses',
                          style: text.copyWith(fontSize: 14, fontWeight: FontWeight.w600, color: scheme.onSurface),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: _kRowGap),
                AspectRatio(
                  aspectRatio: 1,
                  child: SquareChip(
                    key: const ValueKey('about.email'),
                    tooltip: 'Email',
                    onTap: () => _open(context, 'mailto:$_email'),
                    child: ImageIcon(AppIcons.support, size: _kSupportIcon, color: scheme.onSurface),
                  ),
                ),
                const SizedBox(width: _kRowGap),
                AspectRatio(
                  aspectRatio: 1,
                  child: SquareChip(
                    key: const ValueKey('about.bug'),
                    tooltip: 'Report a bug',
                    onTap: () => _open(context, '$_repo/issues/new'),
                    child: GlitchIcon(AppIcons.bug, size: _kBugIcon, ink: _kBugInk, color: scheme.onSurface),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "OpenTracker is free software developed by OpenProject under the GNU..."
/// (a sentence, so plain Text: InkText takes one style): OpenTracker as at
/// the top of Settings, at the text's size; the names open their sites.
class _ThisAppText extends StatefulWidget {
  const _ThisAppText({required this.style});

  final TextStyle style;

  @override
  State<_ThisAppText> createState() => _ThisAppTextState();
}

class _ThisAppTextState extends State<_ThisAppText> {
  late final _tracker = TapGestureRecognizer()..onTap = () => _open(context, _website);
  late final _project = TapGestureRecognizer()..onTap = () => _open(context, _openProjectSite);

  @override
  void dispose() {
    _tracker.dispose();
    _project.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final size = widget.style.fontSize!;
    // The style on the Text (it keeps the theme's fallback fonts, which the
    // digit-only About font needs for its letters; on a span, it would drop
    // them).
    return Text.rich(
      style: widget.style,
      TextSpan(
        children: [
          TextSpan(
            text: 'Open',
            recognizer: _tracker,
            style: BrandName.style(size, FontWeight.w600, dark ? Colors.white : scheme.onSurface),
          ),
          TextSpan(text: 'Tracker', recognizer: _tracker, style: BrandName.style(size, FontWeight.w600, kBrandBlue)),
          const TextSpan(text: ' is free software developed by '),
          TextSpan(
            text: 'OpenProject',
            recognizer: _project,
            style: TextStyle(fontWeight: FontWeight.w600, color: scheme.onSurface),
          ),
          const TextSpan(
            text: ' under the GNU General Public License v3 or later. Icons and fonts keep their own '
                'licenses, below',
          ),
        ],
      ),
    );
  }
}

/// "Version 1.0.0": the installed app's, from Android, a section like the
/// rest. It holds the update check (OpenFinances's Version section also holds
/// its change log; this app has none yet).
class _VersionSection extends StatefulWidget {
  const _VersionSection();

  @override
  State<_VersionSection> createState() => _VersionSectionState();
}

class _VersionSectionState extends State<_VersionSection> {
  static const _app = MethodChannel('opentracker/app');
  String? _version;

  @override
  void initState() {
    super.initState();
    _app.invokeMethod<String>('version').then((v) {
      if (mounted) setState(() => _version = v);
    }).catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) => FoldSection(
        id: 'settings.about.version',
        title: _version == null ? 'Version' : 'Version ${_version!.split('+').first}',
        radius: kSettingsChipRadius,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: const _UpdateCheck(),
      );
}

/// Where an update check stands.
enum _Update { idle, checking, notPlay, upToDate, available }

/// Check for updates, the Version section's one thing, on a tap only (as
/// OpenFinances). Android asks the Play Store, which does the network part
/// (the app has no INTERNET permission). Turning while it asks; green with a
/// check when up to date (also when Play no longer lists the app); not
/// installed from Play: GitHub instead, and a warning joined under it; Play
/// unreachable: a failure notice, back to asking.
class _UpdateCheck extends StatefulWidget {
  const _UpdateCheck();

  @override
  State<_UpdateCheck> createState() => _UpdateCheckState();
}

class _UpdateCheckState extends State<_UpdateCheck> with SingleTickerProviderStateMixin {
  static const _app = MethodChannel('opentracker/app');
  _Update _state = _Update.idle;

  /// Steady; runs only while checking.
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final notice = AppNotice.of(context);
    setState(() => _state = _Update.checking);
    _turn.repeat();
    final asked = Stopwatch()..start();
    String? answer;
    try {
      answer = await _app.invokeMethod<String>('checkUpdate');
    } catch (_) {
      answer = null;
    }
    // Long enough to read as checking.
    final left = 700 - asked.elapsedMilliseconds;
    if (left > 0) await Future<void>.delayed(Duration(milliseconds: left));
    if (!mounted) return;
    _turn.stop();
    setState(() {
      _state = switch (answer) {
        'notPlay' => _Update.notPlay,
        'upToDate' => _Update.upToDate,
        'available' => _Update.available,
        _ => _Update.idle,
      };
    });
    if (_state == _Update.idle) notice.show("Couldn't reach the Play Store", kind: NoticeKind.failure);
  }

  void _tap() {
    switch (_state) {
      case _Update.checking:
        return;
      case _Update.notPlay:
        _open(context, _repo);
      case _Update.available:
        _open(context, _playPage);
      case _Update.idle:
      case _Update.upToDate:
        _check();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const r = Radius.circular(kSettingsChipRadius);
    final warn = _state == _Update.notPlay;
    final (Color bg, String label, Widget? icon) = switch (_state) {
      _Update.idle => (context.raised, 'Check for updates', null),
      _Update.checking => (
          context.raised,
          'Checking',
          RotationTransition(
            turns: _turn,
            child: ImageIcon(AppIcons.loading, size: 18, color: scheme.onSurface),
          ),
        ),
      _Update.notPlay => (context.raised, 'Open GitHub', ImageIcon(AppIcons.github, size: 20, color: scheme.onSurface)),
      _Update.upToDate => (kSuccessGreen, 'Up to date', ImageIcon(AppIcons.check, size: 18, color: onColor(kSuccessGreen))),
      _Update.available => (scheme.primary, 'Update available', null),
    };
    final plain = _state == _Update.idle || _state == _Update.checking || warn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          child: GestureDetector(
            key: const ValueKey('about.update'),
            behavior: HitTestBehavior.opaque,
            onTap: _tap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              constraints: const BoxConstraints(minHeight: 50),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: warn ? const BorderRadius.vertical(top: r) : const BorderRadius.all(r),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[icon, const SizedBox(width: 10)],
                  Flexible(
                    child: InkText(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: kAboutFont,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: plain ? scheme.onSurface : onColor(bg),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (warn) ...[
          const SizedBox(height: kPartGap),
          Container(
            constraints: const BoxConstraints(minHeight: 40),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: const BoxDecoration(color: kWarnOrange, borderRadius: BorderRadius.vertical(bottom: r)),
            child: InkText(
              'Not installed from the Play Store\nCheck GitHub for updates',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: kAboutFont,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: onColor(kWarnOrange),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

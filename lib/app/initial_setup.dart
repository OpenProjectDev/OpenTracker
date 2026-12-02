// lib/app/initial_setup.dart
// The first launch's page, as OpenFinances has it (developer, 2026-11-17):
// it carries on from the branding screen, dark whatever the theme. It starts
// as that screen's last picture (the lockup in the same place, so the
// hand-over can't be seen); then the lockup moves up into its place, its
// subline fading, and the rows come in one after another, each fading in while
// rising (developer, 2026-11-29: ours only faded). The brand's lockup on top,
// then:
// - the languages, two chips in one, the one picked in the theme color
//   (English to start); picking one puts the app (and the page) in it at
//   once, with its calendar;
// - "More options", folded: the theme color, the calendar and the date
//   order, to change what the language set;
// - "I've read the privacy policy" (its name opens it), with a checkbox;
//   Restore beside it, a backup straight into the app; Continue, into the
//   app once the first is ticked (a tap before then points at it).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/generated/app_localizations.dart';
import '../models/period.dart';
import '../shared/digits.dart' show DateOrder;
import '../pages/settings/backup_section.dart' show runRestore;
import '../providers/settings_provider.dart';
import '../shared/ui/app_icons.dart';
import '../shared/ui/check_box.dart';
import '../shared/ui/color_picker_page.dart';
import '../shared/ui/fold_section.dart';
import '../shared/ui/ink_text.dart';
import '../shared/ui/privacy_sheet.dart';
import '../shared/ui/segmented_pills.dart';
import '../shared/ui/split_chip.dart' show kPartGap;
import '../shared/ui/square_chip.dart';
import 'branding_screen.dart';
import 'family_marks.dart' show kBrandPlate;
import 'theme.dart';

/// Pref key: the first launch's page is done.
const String kOnboardingDoneKey = 'onboarding_done_v1';

/// Whether the first launch's page is done.
bool onboardingDone(SharedPreferences sp) => sp.getBool(kOnboardingDoneKey) ?? false;

/// Shows [InitialSetupPage] until it's been done once, then [child].
class InitialSetupGate extends StatefulWidget {
  const InitialSetupGate({super.key, required this.child});
  final Widget child;

  @override
  State<InitialSetupGate> createState() => _InitialSetupGateState();
}

class _InitialSetupGateState extends State<InitialSetupGate> {
  bool _loading = true;
  bool _showSetup = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final sp = await SharedPreferences.getInstance();
    _showSetup = !onboardingDone(sp);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _finish() async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(kOnboardingDoneKey, true);
    if (mounted) setState(() => _showSetup = false);
  }

  @override
  Widget build(BuildContext context) {
    // The app's own background while the answer is read: nothing flashes.
    if (_loading) return const Scaffold(backgroundColor: kSplashBg);
    // The page gives way to the app with a short fade.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: _showSetup
          ? InitialSetupPage(key: const ValueKey('intro'), onFinished: _finish)
          : KeyedSubtree(key: const ValueKey('app'), child: widget.child),
    );
  }
}

class InitialSetupPage extends StatefulWidget {
  const InitialSetupPage({super.key, required this.onFinished});
  final VoidCallback onFinished;

  @override
  State<InitialSetupPage> createState() => _InitialSetupPageState();
}

class _InitialSetupPageState extends State<InitialSetupPage> with TickerProviderStateMixin {
  String _language = 'en'; // English to start
  bool _calendarSet = false; // changed here: a language no longer sets it
  bool _privacy = false;
  bool _tutorials = false; // tutorials: off unless turned on here (or in Settings)
  bool _saving = false;

  // The timeline (ms) once the branding screen is gone: the lockup rises
  // 0-700; the rows come in one after another, 420-1140.
  static const _total = 1140;
  late final _t = AnimationController(vsync: this, duration: const Duration(milliseconds: _total));

  /// How far a row rises as it comes in.
  static const double _rise = 16;

  final _scroll = ScrollController();
  double _extent = 0;

  /// The page grew (More opening): keep its end, Continue, in view.
  bool _followEnd(ScrollMetricsNotification n) {
    final max = n.metrics.maxScrollExtent;
    if (max > _extent && _scroll.hasClients) _scroll.jumpTo(max);
    _extent = max;
    return false;
  }

  /// The lockup's place on the page (its top-middle on the screen, laid out:
  /// measured after each frame until it's there). It starts at the branding
  /// screen's place and moves up into it.
  final _slot = GlobalKey();
  Offset? _slotAt;

  void _measureSlot() {
    if (!mounted) return;
    final box = _slot.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final at = box.localToGlobal(Offset(box.size.width / 2, 0));
    if (at != _slotAt) setState(() => _slotAt = at);
  }

  /// 0..1 over [from, to] ms of the timeline, eased.
  double _span(int from, int to) =>
      Curves.easeOutCubic.transform(((_t.value * _total - from) / (to - from)).clamp(0.0, 1.0));

  /// The privacy row pulsing red: Continue tapped before it was ticked.
  late final _privacyPulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));

  static const double _width = 320;
  static const _round = Radius.circular(16);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pickLanguage('en');
    });
    // Starts once the branding screen above has handed over.
    brandingOver.future.then((_) => _start());
  }

  void _start() {
    if (!mounted || _t.value > 0 || _t.isAnimating) return;
    MediaQuery.disableAnimationsOf(context) ? _t.value = 1 : _t.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // No branding screen to wait for: at once.
    if (brandingOver.isCompleted) _start();
  }

  @override
  void dispose() {
    _t.dispose();
    _privacyPulse.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The app (and this page) in [lang] at once, with its calendar (fa:
  /// Shamsi; en: Gregorian) unless it was changed here.
  Future<void> _pickLanguage(String lang) async {
    setState(() => _language = lang);
    final settings = context.read<SettingsProvider>();
    await settings.setLocale(Locale(lang));
    if (!_calendarSet) await settings.setCalendar(lang == 'fa' ? AppCalendar.jalali : AppCalendar.gregorian);
  }

  /// Three red pulses on the privacy row, unless it's ticked meanwhile.
  Future<void> _pointAtPrivacy() async {
    try {
      for (var i = 0; i < 3 && !_privacy; i++) {
        await _privacyPulse.forward(from: 0).orCancel;
        await _privacyPulse.reverse().orCancel;
      }
    } on TickerCanceled {
      // Ticked, or the page closed.
    }
  }

  void _togglePrivacy() {
    setState(() => _privacy = !_privacy);
    if (_privacy) {
      _privacyPulse
        ..stop()
        ..value = 0;
    }
  }

  Future<void> _openPrivacy(BuildContext context) async {
    if (await showPrivacySheet(context) && mounted && !_privacy) _togglePrivacy();
  }

  /// A backup, chosen and read, put in place; then into the app (no Continue
  /// and no tick: whoever has a backup has been here before).
  Future<void> _restore() async {
    if (_saving) return;
    setState(() => _saving = true);
    final done = await runRestore(context);
    if (!mounted) return;
    if (done) {
      widget.onFinished();
    } else {
      setState(() => _saving = false);
    }
  }

  void _continue() {
    if (!_privacy) {
      _pointAtPrivacy();
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);
    // The only thing picked here that isn't set already.
    if (_tutorials) context.read<SettingsProvider>().setTutorialsOn(true);
    widget.onFinished();
  }

  @override
  Widget build(BuildContext context) {
    // Dark whatever the theme mode: it carries on from the dark branding
    // screen.
    return Theme(data: builtDarkTheme ?? Theme.of(context), child: Builder(builder: _page));
  }

  Widget _page(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final sp = context.watch<SettingsProvider>();
    final seed = sp.seedColor;
    final screen = MediaQuery.sizeOf(context);
    final width = (screen.width - 2 * 48).clamp(0.0, _width);
    const white = TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white);

    // The languages: two chips in one, each name in its own language and
    // font, left to right in both; the one picked in the theme color.
    Widget language(String value, String label, String font, bool first) {
      final picked = _language == value;
      return Expanded(
        child: GestureDetector(
          key: ValueKey('setupLanguage_$value'),
          onTap: () => _pickLanguage(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: picked ? seed : kBrandPlate,
              borderRadius: first ? const BorderRadius.horizontal(left: _round) : const BorderRadius.horizontal(right: _round),
            ),
            child: InkText(
              label,
              textDirection: value == 'fa' ? TextDirection.rtl : TextDirection.ltr,
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontFamily: font,
                fontFamilyFallback: const [],
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: picked ? onColor(seed) : Colors.white,
              ),
            ),
          ),
        ),
      );
    }

    final languages = Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          language('en', 'English', 'Manrope', true),
          const SizedBox(width: kPartGap),
          language('fa', 'فارسی', 'Shabnam', false),
        ],
      ),
    );

    // More: what the language sets, to change (closed to start).
    final more = FoldSection(
      id: 'setup.more',
      title: l.setupMore,
      children: [
        SquareRow(
          leading: SquareChip(
            tooltip: l.themeColors,
            onTap: () async {
              final settings = context.read<SettingsProvider>();
              final picked = await Navigator.of(context).push<Color>(
                MaterialPageRoute(
                  builder: (_) => ColorPickerPage(initial: seed, isThemeColor: true),
                  fullscreenDialog: true,
                ),
              );
              if (picked != null) await settings.setSeedColor(picked);
            },
            child: ImageIcon(AppIcons.palette, color: seed),
          ),
          child: SegmentedPills<AppCalendar>(
            radius: 10,
            selected: sp.calendar,
            onChanged: (c) {
              _calendarSet = true;
              context.read<SettingsProvider>().setCalendar(c);
            },
            options: {AppCalendar.jalali: l.calendarJalali, AppCalendar.gregorian: l.calendarGregorian},
          ),
        ),
        SegmentedPills<DateOrder>(
          radius: 10,
          selected: sp.dateOrder,
          onChanged: (v) => context.read<SettingsProvider>().setDateOrder(v),
          options: {DateOrder.dmy: l.dateOrderDmy, DateOrder.mdy: l.dateOrderMdy, DateOrder.ymd: l.dateOrderYmd},
        ),
      ],
    );

    // "I've read the privacy policy": the policy's name opens it. A label
    // wraps to a second line rather than shrinking (P15).
    const mark = '\u0000';
    final readParts = l.privacyRead(mark).split(mark);
    final privacy = GestureDetector(
      key: const ValueKey('setupPrivacy'),
      behavior: HitTestBehavior.opaque,
      onTap: _togglePrivacy,
      child: AnimatedBuilder(
        animation: _privacyPulse,
        builder: (context, child) => Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: SegmentedPills.attentionColor(kBrandPlate, _privacyPulse),
            borderRadius: const BorderRadius.all(_round),
          ),
          child: child,
        ),
        child: Row(
          children: [
            CheckBoxMark(on: _privacy, color: seed, checkColor: onColor(seed), outline: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    if (readParts.first.isNotEmpty) TextSpan(text: readParts.first),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: GestureDetector(
                        key: const ValueKey('setupPrivacyOpen'),
                        onTap: () => _openPrivacy(context),
                        child: InkText(l.privacyPolicy, style: white.copyWith(color: context.primaryInk)),
                      ),
                    ),
                    if (readParts.length > 1 && readParts.last.isNotEmpty) TextSpan(text: readParts.last),
                  ],
                ),
                style: white,
              ),
            ),
          ],
        ),
      ),
    );

    // Tutorials, as OpenFinances's Tips, off to start, beside Restore. Its
    // padding, check, gap and type are the privacy row's (developer,
    // 2026-11-18: it looked another size; 2026-11-19: it is to stay beside
    // Restore, the size fixed, not moved).
    final tutorials = GestureDetector(
      key: const ValueKey('setupTutorials'),
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _tutorials = !_tutorials),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: const BoxDecoration(color: kBrandPlate, borderRadius: BorderRadius.all(_round)),
        child: Row(
          children: [
            CheckBoxMark(on: _tutorials, color: seed, checkColor: onColor(seed), outline: Colors.white),
            const SizedBox(width: 12),
            Expanded(child: Text(l.showTutorials, style: white)),
          ],
        ),
      ),
    );
    final restore = GestureDetector(
      key: const ValueKey('setupRestore'),
      onTap: _restore,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: kBrandPlate, borderRadius: const BorderRadius.all(_round)),
        child: InkText(l.restore, style: white),
      ),
    );

    // Into the app: the theme color once the privacy row is ticked, grey
    // before (a tap then points at that row).
    final go = GestureDetector(
      key: const ValueKey('setupContinue'),
      onTap: _continue,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: _privacy ? seed : kBrandPlate, borderRadius: const BorderRadius.all(_round)),
        child: InkText(
          l.setupContinue,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _privacy ? onColor(seed) : Colors.white.withValues(alpha: .45),
          ),
        ),
      ),
    );

    // The branding screen's last picture: the lockup where it left it.
    final place = BrandingOverlay.place ?? BrandingOverlay.designedPlace(screen);

    // Light status bar icons on the dark page.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: kSplashBg,
        body: AbsorbPointer(
          absorbing: _saving,
          child: AnimatedBuilder(
            animation: _t,
            builder: (context, _) {
              // The lockup moves up from the branding screen's place to its
              // own (0-700), the subline fading out on the way (0-350); the
              // rows come in under it.
              final move = Curves.easeInOutCubic.transform((_t.value * _total / 700).clamp(0.0, 1.0));
              final fade = (_t.value * _total / 350).clamp(0.0, 1.0);
              final slot = _slotAt;
              final from = slot == null ? Offset.zero : Offset(place.middle - slot.dx, place.top - slot.dy);
              if (_t.value < 1) WidgetsBinding.instance.addPostFrameCallback((_) => _measureSlot());
              Widget enter(int at, Widget child) {
                final t = _span(at, at + 480);
                return Opacity(
                  opacity: t,
                  child: Transform.translate(offset: Offset(0, (1 - t) * _rise), child: child),
                );
              }

              // Centered; scrolling once "More" makes it taller than the
              // screen. Tappable once the rows are coming in.
              return IgnorePointer(
                ignoring: _t.value * _total < 420,
                child: SafeArea(
                  child: LayoutBuilder(
                    builder: (context, box) => NotificationListener<ScrollMetricsNotification>(
                      onNotification: _followEnd,
                      child: SingleChildScrollView(
                        controller: _scroll,
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: (box.maxHeight - 48).clamp(0.0, double.infinity)),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // The mark and the name stay (the subline
                                // fades, its room kept as space).
                                SizedBox(
                                  key: _slot,
                                  child: Transform.translate(
                                    offset: from * (1 - move),
                                    child: BrandLockup(scale: place.scale, sublineOpacity: 1 - fade),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: width,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      enter(420, languages),
                                      const SizedBox(height: 12),
                                      enter(500, more),
                                      const SizedBox(height: 12),
                                      enter(580, privacy),
                                      const SizedBox(height: 8),
                                      // Beside each other, as OpenFinances's
                                      // Tips and Restore, the same height and
                                      // the privacy row's own padding, check,
                                      // gap and type.
                                      enter(
                                        620,
                                        IntrinsicHeight(
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                            children: [
                                              Expanded(child: tutorials),
                                              const SizedBox(width: 8),
                                              Expanded(child: restore),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      enter(660, go),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

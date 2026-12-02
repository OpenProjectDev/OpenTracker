import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:provider/provider.dart';

import '../../app/app_bottom_bar.dart';
import '../../app/bare_app_bar.dart';
import '../../app/branding_screen.dart';
import '../../app/main_page.dart' show kSettingsTab;
import '../../l10n/generated/app_localizations.dart';
import '../../models/period.dart';
import '../../providers/settings_provider.dart';
import '../../shared/digits.dart';
import '../../shared/ui/app_icons.dart';
import '../../shared/ui/app_notice.dart';
import '../../shared/ui/color_picker_page.dart';
import '../../shared/ui/fold_section.dart';
import '../../shared/ui/ink_text.dart';
import '../../shared/ui/surfaces.dart';
import '../../shared/ui/segmented_pills.dart';
import '../../shared/ui/square_chip.dart';
import '../trackers/trackers_page.dart';
import 'about_box.dart';
import 'backup_box.dart';

/// The page's side margin (the list's horizontal padding).
const double _kPageGutter = 12;

/// Settings, as OpenFinances's Settings page: the brand's name at the top,
/// then sections that start closed and open one at a time: Personalization,
/// Data (the way to the trackers page in it) and About. Everything
/// here is a real, working feature or nothing.
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final sp = context.watch<SettingsProvider>();
    final persian = sp.locale.languageCode == 'fa';

    return Scaffold(
      appBar: bareAppBar(),
      // No inline text fields here; don't relayout under add-sheet keyboards.
      resizeToAvoidBottomInset: false,
      body: TabScrollTop(
        tab: kSettingsTab,
        // Tapping this tab again scrolls back up.
        builder: (list) => Builder(
          builder: (context) => ListView(
            controller: list,
            // Clear of the bottom bar it runs under.
            padding: EdgeInsets.fromLTRB(_kPageGutter, 8, _kPageGutter, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              const _AppHeader(),

              // ===== Personalization: look, language, dates, touch =====
              FoldSection(
                id: 'settings.personalization',
                title: l.sectionPersonalization,
                children: [
                  // The theme color as a square, then the theme.
                  SquareRow(
                    leading: SquareChip(
                      key: const ValueKey('settings.themeColor'),
                      tooltip: l.themeColors,
                      onTap: () async {
                        final navigator = Navigator.of(context);
                        final settings = context.read<SettingsProvider>();
                        final picked = await navigator.push<Color>(
                          MaterialPageRoute(
                            builder: (_) => ColorPickerPage(initial: settings.seedColor, isThemeColor: true),
                            fullscreenDialog: true,
                          ),
                        );
                        if (picked != null) settings.setSeedColor(picked);
                      },
                      child: ImageIcon(AppIcons.palette, color: sp.seedColor),
                    ),
                    child: SegmentedPills<ThemeMode>(
                      radius: kSettingsChipRadius,
                      selected: sp.themeMode,
                      onChanged: (m) => context.read<SettingsProvider>().setThemeMode(m),
                      options: {ThemeMode.system: l.system, ThemeMode.light: l.light, ThemeMode.dark: l.dark},
                    ),
                  ),
                  SegmentedPills<String>(
                    radius: kSettingsChipRadius,
                    selected: sp.locale.languageCode,
                    onChanged: (code) => context.read<SettingsProvider>().setLocale(Locale(code)),
                    // The change flips the page's direction: a slide
                    // would cross the whole row.
                    slide: false,
                    options: {'fa': l.persian, 'en': l.english},
                  ),
                  // A font for each language, each row in its own language;
                  // Persian's only in Persian (as OpenFinances has them).
                  if (persian)
                    Directionality(
                      textDirection: TextDirection.rtl,
                      child: SegmentedPills<bool>(
                        radius: kSettingsChipRadius,
                        selected: sp.appFontFa,
                        onChanged: (v) => context.read<SettingsProvider>().setAppFont(fa: true, v: v),
                        options: const {true: 'فونت شبنم', false: 'فونت دستگاه'},
                      ),
                    ),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: SegmentedPills<bool>(
                      radius: kSettingsChipRadius,
                      selected: sp.appFontEn,
                      onChanged: (v) => context.read<SettingsProvider>().setAppFont(fa: false, v: v),
                      options: const {true: 'Manrope font', false: 'Device font'},
                    ),
                  ),
                  SegmentedPills<AppCalendar>(
                    radius: kSettingsChipRadius,
                    selected: sp.calendar,
                    onChanged: (c) => context.read<SettingsProvider>().setCalendar(c),
                    options: {AppCalendar.jalali: l.calendarJalali, AppCalendar.gregorian: l.calendarGregorian},
                  ),
                  // The order of a date's parts: one of three, the calendar's
                  // own until one is picked (no "Default": developer,
                  // 2026-11-14).
                  SegmentedPills<DateOrder>(
                    radius: kSettingsChipRadius,
                    selected: sp.dateOrder,
                    onChanged: (v) => context.read<SettingsProvider>().setDateOrder(v),
                    options: {
                      DateOrder.dmy: l.dateOrderDmy,
                      DateOrder.mdy: l.dateOrderMdy,
                      DateOrder.ymd: l.dateOrderYmd,
                    },
                  ),
                  // Digits: English, or Persian (each shown in itself), in
                  // either language (developer, 2026-12-01).
                  SegmentedPills<DigitStyle>(
                    key: const ValueKey('settings.digits'),
                    radius: kSettingsChipRadius,
                    selected: sp.digitStyle,
                    onChanged: (v) => context.read<SettingsProvider>().setDigitStyle(v),
                    options: const {DigitStyle.persian: '۱۲۳', DigitStyle.english: '123'},
                  ),
                  // The app lock as a square, then what's on or off by itself:
                  // vibration and suggestions, and what the app remembers.
                  SquareRow(
                    leading: SquareChip(
                      key: const ValueKey('settings.lock'),
                      tooltip: l.biometricLock,
                      selected: sp.biometricEnabled,
                      onTap: () => _toggleBiometric(context, !sp.biometricEnabled),
                      child: ImageIcon(
                        AppIcons.fingerprint,
                        color: sp.biometricEnabled ? scheme.onSurface : scheme.onSurfaceVariant,
                      ),
                    ),
                    child: ToggleChips<String>(
                      key: const ValueKey('settings.switches'),
                      radius: kSettingsChipRadius,
                      on: {if (sp.hapticsOn) 'haptics', if (sp.suggestionsOn) 'suggest'},
                      onTap: (k) => k == 'haptics' ? sp.setHapticsOn(!sp.hapticsOn) : sp.setSuggestionsOn(!sp.suggestionsOn),
                      options: {'haptics': l.haptics, 'suggest': l.suggestionsToggle},
                    ),
                  ),
                  // What the app remembers, on a row of its own: beside the
                  // lock and Vibration its labels had to wrap (P15).
                  ToggleChips<String>(
                    radius: kSettingsChipRadius,
                    on: {
                      if (sp.rememberSections) 'folds',
                      if (sp.rememberScroll) 'place',
                    },
                    onTap: (k) => k == 'folds'
                        ? sp.setRememberSections(!sp.rememberSections)
                        : sp.setRememberScroll(!sp.rememberScroll),
                    options: {'folds': l.keepFolds, 'place': l.keepPlace},
                  ),
                  // Tutorials over what can't be seen: off unless turned on
                  // (also on the first page; none are written yet).
                  ToggleChips<String>(
                    key: const ValueKey('settings.tutorials'),
                    radius: kSettingsChipRadius,
                    on: {if (sp.tutorialsOn) 'tutorials'},
                    onTap: (_) => sp.setTutorialsOn(!sp.tutorialsOn),
                    options: {'tutorials': l.showTutorials},
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // ===== Data: the trackers, then backup and restore =====
              FoldSection(
                id: 'settings.data',
                title: l.sectionData,
                children: const [
                  // The list to manage, not a tab (developer, 2026-11-30:
                  // inside Data).
                  _TrackersButton(),
                  // Backup opens upward into its choices; a backup is
                  // always everything, as JSON or Excel.
                  BackupOptions(),
                ],
              ),
              const SizedBox(height: 12),

              // ===== About: credits, licenses =====
              const FoldSection(
                id: 'settings.about',
                title: 'About', // English, as all of it
                children: [AboutBox()],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The way to the trackers page: a row of Data's, as its other buttons.
class _TrackersButton extends StatelessWidget {
  const _TrackersButton();

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          key: const ValueKey('settings.trackers'),
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TrackersPage())),
          child: Builder(
            builder: (context) => Container(
              constraints: const BoxConstraints(minHeight: kDataRowHeight),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.raised,
                borderRadius: BorderRadius.circular(kSettingsChipRadius),
              ),
              child: InkText(
                AppLocalizations.of(context)!.trackers,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      );
}

/// Turns the app lock on or off, after the person's fingerprint (or screen
/// lock) says so: OpenFinances's toggle.
Future<void> _toggleBiometric(BuildContext context, bool wantEnable) async {
  final l = AppLocalizations.of(context)!;
  final spRead = context.read<SettingsProvider>();
  final notice = AppNotice.of(context);
  final auth = LocalAuthentication();

  if (wantEnable == spRead.biometricEnabled) return;

  try {
    final supported = await auth.isDeviceSupported();
    if (!supported) {
      notice.show(l.deviceNoBiometry, kind: NoticeKind.failure);
      return;
    }

    final ok = await auth.authenticate(
      localizedReason: wantEnable ? l.biometricEnableReason : l.biometricDisableReason,
      persistAcrossBackgrounding: true,
      sensitiveTransaction: true,
    );

    if (!ok) {
      notice.show(l.authFailed, kind: NoticeKind.failure);
      return;
    }

    spRead.markBiometricJustAuthed();
    await spRead.setBiometricEnabled(wantEnable);
  } on LocalAuthException catch (e) {
    // local_auth 3 reports typed codes.
    final msg = switch (e.code) {
      LocalAuthExceptionCode.noBiometricHardware ||
      LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable =>
        l.biomNotAvailable,
      LocalAuthExceptionCode.noBiometricsEnrolled => l.biomNotEnrolled,
      LocalAuthExceptionCode.noCredentialsSet => l.passcodeNotSet,
      LocalAuthExceptionCode.temporaryLockout => l.lockedOut,
      LocalAuthExceptionCode.biometricLockout => l.permanentlyLockedOut,
      LocalAuthExceptionCode.userCanceled ||
      LocalAuthExceptionCode.systemCanceled ||
      LocalAuthExceptionCode.timeout =>
        l.authFailed,
      _ => l.authUnavailable,
    };
    notice.show(msg, kind: NoticeKind.failure);
  } catch (_) {
    notice.show(l.authUnavailable, kind: NoticeKind.failure);
  }
}

/// "OpenTracker" at the top of Settings, exactly as the branding screen
/// writes it ([BrandName]: its font, size and colors; "Open" in the text
/// color on a light theme), centered, "What gets measured gets managed" small and faint
/// under it (OpenFinances's header has its motto there).
class _AppHeader extends StatelessWidget {
  const _AppHeader();

  /// How far Manrope's tallest letters here ("O", "T", "k") reach above the
  /// baseline, as a share of the font size (OpenFinances's measure).
  static const double _inkTop = .735;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    const size = BrandLockup.kNameSize;
    final name = TextPainter(
      text: TextSpan(text: 'OpenTracker', style: BrandName.style(size, FontWeight.w600, Colors.white)),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
    )..layout();
    final nameWidth = name.width;
    // From the top of the name's box down to the top of its letters.
    final above = name.computeDistanceToActualBaseline(TextBaseline.alphabetic) - size * _inkTop;
    name.dispose();

    // The same air above the name's letters (from the status bar) and below
    // the subline as from the name to the screen's sides. Above, the page's
    // 8 dp bar and the list's own 8 count.
    return LayoutBuilder(
      builder: (context, box) {
        final side = _kPageGutter + (box.maxWidth - nameWidth) / 2;
        return Padding(
          padding: EdgeInsets.only(
            top: (side - 16 - above).clamp(0, 400).toDouble(),
            bottom: side.clamp(0, 400).toDouble(),
          ),
          child: Column(
            children: [
              BrandName(size: size, openColor: dark ? Colors.white : scheme.onSurface),
              const SizedBox(height: 4),
              Text(
                'What gets measured gets managed',
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                textScaler: TextScaler.noScaling,
                style: BrandName.style(10.5, FontWeight.w500, scheme.onSurfaceVariant.withValues(alpha: .55)),
              ),
            ],
          ),
        );
      },
    );
  }
}

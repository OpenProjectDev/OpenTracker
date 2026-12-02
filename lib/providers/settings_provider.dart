import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';


import '../app/theme.dart';
import '../models/period.dart';
import '../shared/digits.dart';

const _themeModeKey = 'settings.themeMode';
const _calendarKey = 'settings.calendar';
const _localeKey = 'settings.locale'; // 'fa' | 'en'
const _seedColorKey = 'settings.seedColor';
// Per language: true = the app's font (Shabnam / Manrope), false = device.
const _appFontFaKey = 'settings.appFontFa';
const _appFontEnKey = 'settings.appFontEn';
const _digitsKey = 'settings.digits'; // DigitStyle's name
const _dateOrderKey = 'settings.dateOrder'; // DateOrder's name
const _hapticsKey = 'settings.hapticsOn';
const _suggestionsKey = 'settings.suggestionsOn';
const _tutorialsKey = 'settings.tutorialsOn';
const _biometricKey = 'settings.biometric';
const _rememberSectionsKey = 'settings.rememberSections';
const _rememberScrollKey = 'settings.rememberScroll';
const _scrollLearnedKey = 'settings.scrollLearnedV1';
const _sectionOpenPrefix = 'settings.sectionOpen.';
const _scrollPrefix = 'settings.scroll.';
// A new key (was settings.chooserSort): a pick made before last added became
// the default starts over from it once (developer, 2026-11-11).
const _chooserSortKey = 'settings.chooserSort2';

/// The "+" chooser's order until one is picked: last added, most recent
/// first.
const kDefaultChooserSort = 'lastAdded:desc';

/// What Home's Now box can show under its clock, in its default order:
/// the weekday, the date in the Jalali and in the Gregorian calendar.

/// The app's settings, as OpenFinances keeps them: what the app shell and
/// the shared widgets read (language, theme, fonts, digits, calendar,
/// haptics, remembered sections and scroll spots, scroll hints). Nothing
/// goes here before it is a real feature.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider() {
    ready = load(); // async; defaults apply until loaded
  }

  /// Done loading the saved settings (main awaits it before the first
  /// frame, so pages start with them: fonts, remembered scroll spots, ...).
  late final Future<void> ready;

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  // Jalali by default (the user's home calendar, same default as OpenFinances).
  AppCalendar _calendar = AppCalendar.jalali;
  AppCalendar get calendar => _calendar;

  /// The app language: English by default (developer, 2026-11-07);
  /// Persian is chosen in Settings.
  Locale _locale = const Locale('en');
  Locale get locale => _locale;

  /// The theme color: the brand's blue by default.
  static const Color _defaultSeed = kBrandBlue;
  Color _seedColor = _defaultSeed;
  Color get seedColor => _seedColor;

  // Font: the app's own font for each language, or the device font.
  bool _appFontFa = true;
  bool _appFontEn = true;

  /// Whether Persian text uses the app's font (Shabnam) or the device's.
  bool get appFontFa => _appFontFa;

  /// Whether English text uses the app's font (Manrope) or the device's.
  bool get appFontEn => _appFontEn;

  /// Whether numbers are written in Persian digits.
  bool get _faDigits => appDigitStyle == DigitStyle.persian;

  /// The family all text starts from: English letters come from it (the
  /// app's Manrope, or the device font when null); Persian letters, which it
  /// doesn't have, from [fontFamilyFallback]. So each language gets its own
  /// choice, also mixed in one line. With the app's English font on, the
  /// DIGIT fonts come first: numbers in Persian digits from Vazirmatn (when
  /// the app's Persian font is on too), the rest, and every number in
  /// English digits, from Manrope's own digit cut; they hold only digits and
  /// their separators, so the letters fall through.
  String? get fontFamily => !_appFontEn
      ? null
      : (_faDigits && _appFontFa)
      ? 'VazirNum'
      : 'ManropeNum';

  /// Where the rest comes from, in order: the other digit font, Manrope's
  /// letters, Persian letters from Shabnam, or (empty) the device font.
  /// The same list object while it's the same (the app shell compares it
  /// by identity: a new one each time rebuilt the shell and both themes,
  /// and faded every page's theme, on any settings change).
  List<String> get fontFamilyFallback {
    final list = [
      if (_appFontEn) ...[
        if (_faDigits && _appFontFa)
          'ManropeNum'
        else if (_appFontFa)
          'VazirNum',
        'Manrope',
      ],
      if (_appFontFa) 'Shabnam',
    ];
    final had = _fallback;
    if (had != null && listEquals(had, list)) return had;
    return _fallback = List.unmodifiable(list);
  }

  List<String>? _fallback;

  // ---- Digits: English until Persian is picked, in either language ----
  /// The language has no say (developer, 2026-12-01).
  DigitStyle get digitStyle => appDigitStyle;

  // ---- The order of a date's parts ----
  DateOrder get dateOrder => appDateOrder;

  /// The order picked by hand; null: the calendar's own (Shamsi writes Y/M/D,
  /// Gregorian D/M/Y; developer, 2026-11-29).
  DateOrder? _pickedOrder;

  void _applyOrder() =>
      appDateOrder = _pickedOrder ?? (_calendar == AppCalendar.jalali ? DateOrder.ymd : DateOrder.dmy);

  /// The app lock (BiometricLockGate): off until turned on in Settings.
  bool _biometricEnabled = false;
  bool get biometricEnabled => _biometricEnabled;

  /// When Settings last checked the person's fingerprint (turning the lock
  /// on or off): the lock doesn't ask again right after. Not saved.
  DateTime? _lastBiometricAuthAt;
  DateTime? get lastBiometricAuthAt => _lastBiometricAuthAt;

  /// Felt touches ([Haptics]): on by default, as in OpenFinances.
  bool _hapticsOn = true;
  bool get hapticsOn => _hapticsOn;

  /// Trackers suggested for the moment, in the "+" chooser and Home's
  /// Suggested now (`lib/stats/suggestions.dart`): on by default; the person
  /// can turn them off (developer, 2026-11-10).
  bool _suggestionsOn = true;
  bool get suggestionsOn => _suggestionsOn;

  /// Tutorials over what can't be seen (off unless turned on on the first
  /// page or in Settings, as OpenFinances's tips; developer, 2026-11-18). None
  /// are written yet: the developer will say what they hold.
  bool _tutorialsOn = false;
  bool get tutorialsOn => _tutorialsOn;

  // ---- What the app remembers (all on by default, as in OpenFinances) ----
  bool _rememberSections = true;
  bool _rememberScroll = true;
  Map<String, bool> _sectionsOpen = const {};
  Map<String, double> _scroll = const {};

  /// Sections stay open / closed as left, even after a restart (off: each
  /// run starts from their defaults).
  bool get rememberSections => _rememberSections;

  /// Lists and pages come back where they were scrolled to, even after a
  /// restart.
  bool get rememberScroll => _rememberScroll;

  /// Whether section [id] was left open (null: never saved).
  bool? sectionOpen(String id) => _rememberSections ? _sectionsOpen[id] : null;

  /// Where scrollable [id] was left (0 if not remembered).
  double scrollOffset(String id) => _rememberScroll ? (_scroll[id] ?? 0) : 0;

  /// The kinds of scrolling boxes the user has scrolled by hand: theirs no
  /// longer show that they scroll ([ScrollHint]).
  Set<String> _scrollLearned = const {};
  bool scrollLearned(String id) => _scrollLearned.contains(id);

  /// The period the pages show, steps back from the current one (not
  /// persisted; [PeriodPlace] keeps the page's place when it changes).
  int _periodOffset = 0;
  int get periodOffset => _periodOffset;

  /// How the "+" chooser's All sorts its trackers: a field
  /// ([kTrackerSorts]) and, but for custom, a direction, as "name:asc"
  /// (developer, 2026-11-10: OpenFinances's budget sort).
  /// Last added first unless picked otherwise (developer, 2026-11-11).
  String _chooserSort = kDefaultChooserSort;
  String get chooserSort => _chooserSort;

  Future<void> setChooserSort(String v) async {
    _chooserSort = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chooserSortKey, v);
  }

  /// What Statistics was left showing, per part of the page (`calendar`,
  /// `graph`, `bars` and their spans): the series picked, by id.
  static const String _statsPrefix = 'settings.stats.';
  Map<String, List<String>> _statsPicks = {};

  /// [key]'s picks (null: never picked).
  List<String>? statsPicks(String key) => _statsPicks[key];

  Future<void> setStatsPicks(String key, List<String> picks) async {
    _statsPicks = {..._statsPicks, key: picks};
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('$_statsPrefix$key', picks);
  }

  /// A Journal tool's color (by the tool's name), set by holding it; none: the
  /// theme's (developer, 2026-12-01).
  static const String _toolColorPrefix = 'settings.toolColor.';
  Map<String, int> _toolColors = {};

  int? toolColor(String tool) => _toolColors[tool];

  Future<void> setToolColor(String tool, int? color) async {
    _toolColors = {..._toolColors}..remove(tool);
    if (color != null) _toolColors[tool] = color;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    color == null
        ? await prefs.remove('$_toolColorPrefix$tool')
        : await prefs.setInt('$_toolColorPrefix$tool', color);
  }

  /// Reads the saved settings (again, after a restore).
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final storedTheme = prefs.getString(_themeModeKey);
    _themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == storedTheme,
      orElse: () => ThemeMode.system,
    );
    _calendar = prefs.getString(_calendarKey) == 'gregorian' ? AppCalendar.gregorian : AppCalendar.jalali;
    activeCalendar = _calendar;

    final lc = prefs.get(_localeKey);
    _locale = Locale(lc == 'fa' ? 'fa' : 'en');

    final seed = prefs.get(_seedColorKey);
    _seedColor = seed is int ? Color(seed) : _defaultSeed;

    bool appFont(String key) {
      final v = prefs.get(key);
      return v is bool ? v : true;
    }

    _appFontFa = appFont(_appFontFaKey);
    _appFontEn = appFont(_appFontEnKey);

    final digits = prefs.get(_digitsKey);
    appDigitStyle = DigitStyle.values.firstWhere((d) => d.name == digits, orElse: () => DigitStyle.english);

    final order = prefs.get(_dateOrderKey);
    // Anything else ("standard", the old Default) is no pick.
    _pickedOrder = DateOrder.values.where((o) => o.name == order).firstOrNull;
    _applyOrder();

    _biometricEnabled = prefs.get(_biometricKey) == true;
    final haptics = prefs.get(_hapticsKey);
    _hapticsOn = haptics is bool ? haptics : true;
    _suggestionsOn = prefs.get(_suggestionsKey) != false; // default: on
    _tutorialsOn = prefs.get(_tutorialsKey) == true; // default: off
    final sort = prefs.get(_chooserSortKey);
    _chooserSort = sort is String ? sort : kDefaultChooserSort;
    _rememberSections = prefs.get(_rememberSectionsKey) != false; // default: on
    _rememberScroll = prefs.get(_rememberScrollKey) != false; // default: on
    final learned = prefs.get(_scrollLearnedKey);
    _scrollLearned = learned is List ? {for (final s in learned) '$s'} : {};
    _toolColors = {
      for (final k in prefs.getKeys())
        if (k.startsWith(_toolColorPrefix))
          if (prefs.get(k) case final int v) k.substring(_toolColorPrefix.length): v,
    };
    _statsPicks = {
      for (final k in prefs.getKeys())
        if (k.startsWith(_statsPrefix))
          if (prefs.get(k) case final List v) k.substring(_statsPrefix.length): [for (final s in v) '$s'],
    };
    _sectionsOpen = {
      for (final k in prefs.getKeys())
        if (k.startsWith(_sectionOpenPrefix) && prefs.get(k) is bool) k.substring(_sectionOpenPrefix.length): prefs.getBool(k)!,
    };
    _scroll = {
      for (final k in prefs.getKeys())
        if (k.startsWith(_scrollPrefix) && prefs.get(k) is double) k.substring(_scrollPrefix.length): prefs.getDouble(k)!,
    };
    notifyListeners();
  }

  Future<void> setCalendar(AppCalendar calendar) async {
    _calendar = calendar;
    activeCalendar = calendar;
    _applyOrder();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_calendarKey, calendar.name);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, mode.name);
  }

  Future<void> setLocale(Locale loc) async {
    if (_locale == loc) return;
    _locale = loc;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_localeKey, loc.languageCode); // 'fa' | 'en'
  }

  Future<void> setSeedColor(Color c) async {
    _seedColor = c;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_seedColorKey, c.toARGB32());
  }

  /// The app's font (true) or the device's for Persian ([fa]) or English
  /// text.
  Future<void> setAppFont({required bool fa, required bool v}) async {
    if (fa) {
      _appFontFa = v;
    } else {
      _appFontEn = v;
    }
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(fa ? _appFontFaKey : _appFontEnKey, v);
  }

  Future<void> setDigitStyle(DigitStyle v) async {
    if (appDigitStyle == v) return;
    appDigitStyle = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_digitsKey, v.name);
  }


  /// A pick, also of the order already in effect: it stays on either calendar.
  Future<void> setDateOrder(DateOrder v) async {
    if (_pickedOrder == v) return;
    _pickedOrder = v;
    _applyOrder();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dateOrderKey, v.name);
  }

  Future<void> setBiometricEnabled(bool v) async {
    _biometricEnabled = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_biometricKey, v);
  }

  /// Call after Settings checked the fingerprint, so the lock doesn't ask a
  /// second time.
  void markBiometricJustAuthed() {
    _lastBiometricAuthAt = DateTime.now();
    notifyListeners();
  }

  Future<void> setHapticsOn(bool v) async {
    _hapticsOn = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hapticsKey, v);
  }

  Future<void> setTutorialsOn(bool v) async {
    _tutorialsOn = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_tutorialsKey, v);
  }

  Future<void> setSuggestionsOn(bool v) async {
    _suggestionsOn = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_suggestionsKey, v);
  }

  Future<void> setRememberSections(bool v) async {
    _rememberSections = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberSectionsKey, v);
    // Off: the saved states go (the next run starts from the defaults).
    if (!v) {
      for (final k in prefs.getKeys().where((k) => k.startsWith(_sectionOpenPrefix)).toList()) {
        await prefs.remove(k);
      }
      _sectionsOpen = {};
    }
  }

  Future<void> setRememberScroll(bool v) async {
    _rememberScroll = v;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberScrollKey, v);
    if (!v) {
      for (final k in prefs.getKeys().where((k) => k.startsWith(_scrollPrefix)).toList()) {
        await prefs.remove(k);
      }
      _scroll = {};
    }
  }

  /// Saves section [id]'s state (only while sections are remembered; no
  /// rebuild needed: the section shows it already).
  Future<void> saveSectionOpen(String id, bool open) async {
    if (!_rememberSections) return;
    _sectionsOpen = {..._sectionsOpen, id: open};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_sectionOpenPrefix$id', open);
  }

  /// Saves where scrollable [id] is (only while scroll spots are
  /// remembered).
  Future<void> saveScrollOffset(String id, double offset) async {
    if (!_rememberScroll) return;
    _scroll = {..._scroll, id: offset};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('$_scrollPrefix$id', offset);
  }

  /// Heard by nothing (the hints ask when they'd show).
  Future<void> markScrollLearned(String id) async {
    if (_scrollLearned.contains(id)) return;
    _scrollLearned = {..._scrollLearned, id};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_scrollLearnedKey, _scrollLearned.toList());
  }

  /// Sets the period the pages show (steps back from the current one).
  void setPeriodOffset(int offset) {
    if (_periodOffset == offset) return;
    _periodOffset = offset;
    notifyListeners();
  }
}

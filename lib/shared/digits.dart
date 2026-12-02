// lib/shared/digits.dart
// Which digits the app writes numbers in: English (0123), unless the user
// picks Persian (۰۱۲۳; Settings > Personalization). The language has no say:
// Persian text keeps English digits until picked, and the pick holds in
// English too (developer, 2026-12-01; OpenFinances ties it to Persian).
// Every place that turns 0-9 into ۰-۹ asks [faDigitsFor], and
// the widgets that do depend on [DigitsScope] (through isFaUi) so they
// rewrite their numbers when the choice changes (the owner, 2026-10-28: the
// Upcoming total stayed in Persian digits until it was rebuilt by other
// means).

import 'package:flutter/widgets.dart';

/// The digits numbers are written in.
enum DigitStyle {
  /// ۰۱۲۳.
  persian,

  /// 0123 (the default).
  english,
}

/// The digits in effect (SettingsProvider keeps it in step with its pref).
DigitStyle appDigitStyle = DigitStyle.english;

/// The order of a date's parts (Settings > Personalization; the owner,
/// 2026-11-04), in words and in numbers alike. Day first by default. (A
/// fourth, "Default", wrote the day first in words and the year first in
/// numbers: not one of the three, and "default" read as "follow the
/// global setting" in the global setting itself; developer, 2026-11-14.)
enum DateOrder { dmy, mdy, ymd }

/// The current choice (SettingsProvider keeps it in step with its pref).
DateOrder appDateOrder = DateOrder.ymd;

const _kFaDigits = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
const _kEnDigits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];

/// [s] with its 0-9 written as ۰-۹. (In OpenFinances this lives in
/// money_input.dart; here it's on its own, so the date helpers and the
/// sheets' fields don't import each other.)
String toFaDigits(String s) {
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(_kEnDigits[i], _kFaDigits[i]);
  }
  return s;
}

/// [s] with its ۰-۹ written as 0-9.
String faToEnDigits(String s) {
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(_kFaDigits[i], _kEnDigits[i]);
  }
  return s;
}

/// Whether numbers are written in Persian digits ([faUi], the UI language,
/// has no say: only [appDigitStyle]).
bool faDigitsFor(bool faUi) => appDigitStyle == DigitStyle.persian;

/// The digit choice, for widgets to depend on: when it changes, whoever
/// called [watch] is rebuilt (a const subtree isn't, by its parent).
class DigitsScope extends InheritedWidget {
  const DigitsScope({
    super.key,
    required this.style,
    this.order = DateOrder.ymd,
    required super.child,
  });
  final DigitStyle style;

  /// Dates are written by whoever writes digits: they're rebuilt for this too.
  final DateOrder order;

  static void watch(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DigitsScope>();

  @override
  bool updateShouldNotify(DigitsScope old) =>
      old.style != style || old.order != order;
}

// A text field's hold menu (Cut, Copy, Paste, Select all) in the phone's own
// language, not the one the app is set to (developer, 2026-12-01: "the hold
// text menu should be in the default android language"). Every text field
// takes it as its `contextMenuBuilder`.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// The phone's language, English where the menu has no words for it.
Locale _phoneLocale() {
  final locale = WidgetsBinding.instance.platformDispatcher.locale;
  return GlobalMaterialLocalizations.delegate.isSupported(locale) ? locale : const Locale('en');
}

Widget deviceTextMenu(BuildContext context, EditableTextState field) => Localizations.override(
      context: context,
      locale: _phoneLocale(),
      delegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      child: Builder(builder: (context) => AdaptiveTextSelectionToolbar.editableText(editableTextState: field)),
    );

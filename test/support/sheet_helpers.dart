import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:opentracker/shared/ui/entry_fields.dart';

/// The text field whose faint placeholder ([InkField]'s hint) reads [hint]:
/// sheets have no labels, so a module's field is found by its name.
Finder fieldWithHint(String hint) => find.descendant(
      of: find.ancestor(of: find.text(hint), matching: find.byType(InkField)),
      matching: find.byType(TextField),
    );

/// The entry sheet's Save.
final Finder saveEntry = find.byKey(const ValueKey('saveEntry'));

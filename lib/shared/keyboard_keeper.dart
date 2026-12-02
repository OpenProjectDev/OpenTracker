// The keyboard stays up while the person is writing (developer, 2026-12-01:
// "ensure keyboard remains open no matter what"). Only what the person does to
// put it away does: Back, the keyboard's own Done, a field's close mark, or
// leaving the page its field is on. So a tap beside a field folds nothing the
// field is in ([foldUnlessWritten]), and a picker, a page or a sheet opened
// over a field gives the keyboard back when it closes ([KeyboardKeeper]).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// [node] belongs to a text field.
bool isTextField(FocusNode? node) {
  final context = node?.context;
  if (context == null || !context.mounted) return false;
  return context.widget is EditableText || context.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// The text field being written in, if one is.
FocusNode? writtenField() {
  final node = FocusManager.instance.primaryFocus;
  return isTextField(node) ? node : null;
}

/// How long a field tapped has to take the focus before the one left is
/// judged.
const Duration _kSettle = Duration(milliseconds: 40);

/// A tap outside what holds [node]'s field, which would [fold] it away: folded
/// when nobody is writing in it, or another field takes the focus; else it
/// stays, and the keyboard with it. A timer returned is the caller's to cancel
/// when it goes.
Timer? foldUnlessWritten(FocusNode node, VoidCallback fold) {
  if (!node.hasFocus) {
    fold();
    return null;
  }
  return Timer(_kSettle, () {
    if (!node.hasFocus && writtenField() != null) fold();
  });
}

/// The keyboard's "next": on to the next text field of the same page or sheet;
/// with none after it, the field keeps the keyboard.
void focusNextField(FocusNode from) {
  final scope = from.enclosingScope;
  if (scope == null) return;
  var past = false;
  for (final node in scope.traversalDescendants) {
    if (node == from) {
      past = true;
    } else if (past && isTextField(node)) {
      node.requestFocus();
      return;
    }
  }
}

/// A route opened over a field being written in (a date picker, the color or
/// icon page, a question) gives that field the keyboard back when it goes.
class KeyboardKeeper extends NavigatorObserver {
  final Map<Route<dynamic>, FocusNode> _left = {};

  static bool get _keyboardUp {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    return views.isNotEmpty && views.first.viewInsets.bottom > 0;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final node = writtenField();
    if (node != null && _keyboardUp) _left[route] = node;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final node = _left.remove(route);
    if (node == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Gone with what changed meanwhile, or another field took over.
      if (node.context?.mounted != true || !node.canRequestFocus) return;
      final other = writtenField();
      if (other != null && other != node) return;
      node.requestFocus();
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _left.remove(route);
}

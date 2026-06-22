import 'package:flutter/material.dart';

/// Signals when the main solution list is idle so math can render safely.
class SolutionScrollScope extends InheritedNotifier<ValueNotifier<bool>> {
  const SolutionScrollScope({
    super.key,
    required ValueNotifier<bool> super.notifier,
    required super.child,
  });

  static ValueNotifier<bool> of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<SolutionScrollScope>();
    return scope?.notifier ?? ValueNotifier<bool>(true);
  }

  static ValueNotifier<bool>? maybeOf(BuildContext context) {
    final scope = context
        .getInheritedWidgetOfExactType<SolutionScrollScope>();
    return scope?.notifier;
  }
}

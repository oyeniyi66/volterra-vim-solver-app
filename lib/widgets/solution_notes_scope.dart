import 'package:flutter/material.dart';
import '../solution_math.dart';

/// Toggles step notes without rebuilding equation widgets.
class SolutionNotesScope extends InheritedNotifier<ValueNotifier<bool>> {
  const SolutionNotesScope({
    super.key,
    required ValueNotifier<bool> super.notifier,
    required super.child,
  });
}

/// Rebuilds only when notes visibility changes.
class ContextualStepNote extends StatelessWidget {
  final String text;
  final TextStyle style;

  const ContextualStepNote({
    super.key,
    required this.text,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<SolutionNotesScope>();
    final listenable = scope?.notifier;
    if (listenable == null || text.isEmpty) {
      return const SizedBox.shrink();
    }

    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        if (!listenable.value) return const SizedBox.shrink();
        // Notes are narrative text, but the model sometimes ignores the
        // "no LaTeX" instruction for explanatory asides even when it follows
        // it correctly in the math lines. This widget renders plain Text
        // with no math typesetting, so any raw \frac{}/\sqrt{} etc left in
        // here would otherwise show up literally — convert defensively.
        final readable = SolutionMath.toReadablePlain(text);
        final display = readable.isEmpty ? text : readable;
        return Padding(
          padding: const EdgeInsets.only(left: 12, right: 8),
          child: Text(
            '• $display',
            style: style,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        );
      },
    );
  }
}

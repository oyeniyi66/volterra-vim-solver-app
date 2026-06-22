import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import 'readable_math_text.dart';

/// Merges multiple [Listenable]s (e.g. text controllers) into one.
class MergedListenable extends ChangeNotifier {
  MergedListenable(Iterable<Listenable> sources)
      : _sources = List<Listenable>.from(sources) {
    for (final source in _sources) {
      source.addListener(notifyListeners);
    }
  }

  final List<Listenable> _sources;

  @override
  void dispose() {
    for (final source in _sources) {
      source.removeListener(notifyListeners);
    }
    super.dispose();
  }
}

/// Live equation preview — debounced, isolated from parent rebuilds.
class DebouncedLatexPreview extends StatefulWidget {
  final Listenable inputListenable;
  final String Function() textForPreview;
  final Duration debounce;
  final double maxFontSize;
  final TextAlign align;
  final Widget? emptyPlaceholder;

  const DebouncedLatexPreview({
    super.key,
    required this.inputListenable,
    required this.textForPreview,
    this.debounce = const Duration(milliseconds: 320),
    this.maxFontSize = 12,
    this.align = TextAlign.left,
    this.emptyPlaceholder,
  });

  @override
  State<DebouncedLatexPreview> createState() => _DebouncedLatexPreviewState();
}

class _DebouncedLatexPreviewState extends State<DebouncedLatexPreview> {
  Timer? _debounce;
  String _text = '';
  late VoidCallback _onInput;

  @override
  void initState() {
    super.initState();
    _text = widget.textForPreview().trim();
    _onInput = _scheduleUpdate;
    widget.inputListenable.addListener(_onInput);
  }

  @override
  void didUpdateWidget(covariant DebouncedLatexPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.inputListenable != widget.inputListenable) {
      oldWidget.inputListenable.removeListener(_onInput);
      widget.inputListenable.addListener(_onInput);
      _scheduleUpdate();
    }
  }

  void _scheduleUpdate() {
    _debounce?.cancel();
    _debounce = Timer(widget.debounce, () {
      if (!mounted) return;
      final next = widget.textForPreview().trim();
      if (next == _text) return;
      setState(() => _text = next);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    widget.inputListenable.removeListener(_onInput);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_text.isEmpty) {
      return widget.emptyPlaceholder ?? const SizedBox.shrink();
    }
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final boxH = h.isFinite && h > 0 ? h : 102.0;
          return ClipRect(
            child: SizedBox(
              width: w.isFinite && w > 0 ? w : double.infinity,
              height: boxH,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: widget.align == TextAlign.center
                    ? Alignment.center
                    : Alignment.centerLeft,
                child: ReadableMathText(
                  key: ValueKey(_text),
                  source: _text,
                  fontSize: widget.maxFontSize,
                  align: widget.align,
                  mathStyle: MathStyle.display,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

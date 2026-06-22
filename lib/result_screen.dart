import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:provider/provider.dart';
import 'equation_utils.dart';
import 'solution_parser.dart';
import 'solution_math.dart';
import 'welcome_screen.dart';
import 'solution_worker.dart';
import 'widgets/readable_math_text.dart';
import 'widgets/solution_notes_scope.dart';
import 'widgets/solution_scroll_scope.dart';
import 'theme_provider.dart';
import 'settings_helper.dart';
import 'history_screen.dart';
import 'app_router.dart';
import 'theme/app_theme.dart';
import 'theme/solution_typography.dart';
import 'theme/volterra_ui.dart';
import 'volterra_notation.dart';
import 'widgets/app_widgets.dart';

class ResultScreen extends StatefulWidget {
  final List<String> solutionSteps;
  final String equation;
  final EquationInput? equationInput;
  final int requestedIterations;
  final bool isFromHistory;
  final PreparedResultScreen? prefetched;

  const ResultScreen({
    super.key,
    required this.solutionSteps,
    this.equation = '',
    this.equationInput,
    this.requestedIterations = EquationInput.defaultIterations,
    this.isFromHistory = false,
    this.prefetched,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  final ValueNotifier<bool> _notesVisible = ValueNotifier(false);
  bool _historySaved = false;
  bool _isPreparing = true;
  String? _prepareError;
  List<SolutionSection> _sections = const [];
  Map<String, PreparedSectionBoard> _boardBySection = const {};
  Timer? _scrollDebounceTimer;
  VolterraNotation? _notation;
  final GlobalKey _captureKey = GlobalKey();
  final ScrollController _solutionScrollController = ScrollController();
  final ValueNotifier<bool> _scrollIdle = ValueNotifier(true);

  String get _problemEquation => widget.equationInput != null
      ? (widget.equationInput!.usesRawEquation
          ? widget.equationInput!.normalizedRawEquation
          : widget.equationInput!.buildBackend())
      : widget.equation;

  @override
  void initState() {
    super.initState();
    _notation = _resolveNotation();
    final cached = widget.prefetched;
    if (cached != null) {
      _applyPrepared(cached);
    } else {
      _prepareSolutionData();
    }
  }

  void _applyPrepared(PreparedResultScreen prepared) {
    final sections = prepared.sections;
    final board = prepared.boardStepsBySection;
    setState(() {
      _sections = sections;
      _boardBySection = board;
      _isPreparing = false;
      _prepareError = null;
    });
    if (!widget.isFromHistory) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _saveToHistory();
      });
    }
  }

  Future<void> _prepareSolutionData() async {
    try {
      final prepared = await SolutionWorker.prepareResultScreen(
        rawSteps: widget.solutionSteps,
        equationInput: widget.equationInput,
        requestedIterations: widget.equationInput?.effectiveIterations ??
            widget.requestedIterations,
        isFromHistory: widget.isFromHistory,
      );
      if (!mounted) return;
      _applyPrepared(prepared);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isPreparing = false;
        _prepareError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  void dispose() {
    _scrollDebounceTimer?.cancel();
    _notesVisible.dispose();
    _scrollIdle.dispose();
    _solutionScrollController.dispose();
    super.dispose();
  }

  VolterraNotation? _resolveNotation() {
    final input = widget.equationInput;
    if (input != null && input.activeYTerm.isNotEmpty) {
      return VolterraNotation.fromEquationInput(input);
    }
    if (widget.equation.trim().isNotEmpty) {
      return VolterraNotation.fromEquation(widget.equation);
    }
    return null;
  }

  bool get _isFirstKind =>
      widget.equationInput?.isFirstKind ??
      EquationParser.isFirstKind(widget.equation);

  Future<void> _saveToHistory() async {
    if (widget.equation.isEmpty) return;
    await HistoryStorage.add(HistoryEntry(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      equation: widget.equation,
      solution: widget.solutionSteps,
      timestamp: DateTime.now(),
    ));
    if (mounted) setState(() => _historySaved = true);
  }

  bool get _canCopy =>
      !_isPreparing &&
      (_sections.isNotEmpty || widget.solutionSteps.isNotEmpty);

  String _clipboardText() {
    if (_sections.isNotEmpty) {
      return buildSolutionClipboardText(
        sections: _sections,
        equation: widget.equation,
        includeNotes: _notesVisible.value,
        notation: _notation,
      );
    }
    final b = StringBuffer()
      ..writeln('Volterra VIM — Solution')
      ..writeln('─' * 32);
    if (widget.equation.isNotEmpty) {
      b.writeln('Equation: ${widget.equation}\n');
    }
    for (final line in expandRawSolutionLines(widget.solutionSteps)) {
      final t = line.trim();
      if (t.isEmpty || t.startsWith('##')) continue;
      if (SolutionMath.isBareStepLabel(t)) continue;
      b.writeln(SolutionMath.toReadablePlain(t));
    }
    b.writeln('Method: Variational Iteration Method');
    return b.toString();
  }

  Future<void> _copyToClipboard() async {
    if (!_canCopy) return;
    try {
      final text = _clipboardText().trim();
      if (text.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nothing to copy yet'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Solution copied to clipboard'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not copy to clipboard'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Selector<ThemeProvider, bool>(
      selector: (_, provider) => provider.isDarkMode,
      builder: (context, isDark, _) {
        final scheme = AppTheme.colorSchemeFor(isDark);
        final isFirstKind = _isFirstKind;

        return SolutionScrollScope(
          notifier: _scrollIdle,
          child: SolutionNotesScope(
            notifier: _notesVisible,
            child: Stack(
              children: [
                Theme(
                  data: AppTheme.themeFor(isDark),
                  child: Scaffold(
                    backgroundColor: scheme.surface,
                    body: VolterraScreenBackdrop(
                      isDarkMode: isDark,
                      child: Column(
                        children: [
                          _buildChrome(context, scheme, isFirstKind),
                          Expanded(
                            child: RepaintBoundary(
                              key: _captureKey,
                              child: ColoredBox(
                                color: scheme.surface,
                                child: _buildSolutionBody(),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            child: VolterraCompactOutlineButton(
                              label: 'New Problem',
                              icon: Icons.add_rounded,
                              expanded: true,
                              onPressed: () => Navigator.pushAndRemoveUntil(
                                context,
                                AppRouter.fadeRoute(const WelcomeScreen()),
                                (r) => false,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSolutionBody() {
    if (_isPreparing) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Preparing solution…'),
            ],
          ),
        ),
      );
    }
    if (_prepareError != null) {
      return EmptyState(
        icon: Icons.error_outline,
        title: 'Could not prepare solution',
        subtitle: _prepareError!,
      );
    }
    if (_sections.isEmpty) {
      return const EmptyState(
        icon: Icons.functions_outlined,
        title: 'No solution steps',
        subtitle: 'The solver did not return formatted steps.',
      );
    }
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: Scrollbar(
        controller: _solutionScrollController,
        thumbVisibility: true,
        trackVisibility: true,
        interactive: true,
        thickness: 10,
        radius: const Radius.circular(6),
        child: ListView.builder(
        key: const ValueKey('solution_sections_list'),
        controller: _solutionScrollController,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        cacheExtent: 400,
        addAutomaticKeepAlives: true,
        addRepaintBoundaries: true,
        physics: const ClampingScrollPhysics(),
        itemCount: _sections.length,
        itemBuilder: (context, index) {
          final section = _sections[index];
          return _KeepAliveSection(
            key: ValueKey(section.sectionKey),
            section: section,
            notation: _notation,
            preparedBoard:
                _boardBySection[section.sectionKey] ?? PreparedSectionBoard.empty,
            keepAlive: true,
          );
        },
        ),
      ),
    );
  }

  Widget _buildChrome(
    BuildContext context,
    ColorScheme scheme,
    bool isFirstKind,
  ) {
    return Column(
      children: [
        VolterraAppBar(
            title: 'Solution Resource',
            subtitle: EquationInput.iterationCountLabel(
              widget.equationInput?.effectiveIterations ??
                  widget.requestedIterations,
            ),
            showBack: false,
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: ListenableBuilder(
                  listenable: _notesVisible,
                  builder: (context, _) {
                    final notesOn = _notesVisible.value;
                    return TextButton.icon(
                      onPressed: () =>
                          _notesVisible.value = !_notesVisible.value,
                      style: TextButton.styleFrom(
                        backgroundColor: notesOn
                            ? scheme.primary.withValues(alpha: 0.12)
                            : scheme.surfaceContainerHighest
                                .withValues(alpha: 0.4),
                        side: BorderSide(
                          color: notesOn
                              ? scheme.primary.withValues(alpha: 0.65)
                              : VolterraUi.strokeBorder(context),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                      ),
                      icon: Icon(
                        notesOn ? Icons.notes : Icons.notes_outlined,
                        size: 18,
                        color: notesOn
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                      label: Text(
                        'Notes',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: notesOn
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  },
                ),
              ),
              IconButton(
                icon: const Icon(Icons.history_rounded, size: 22),
                tooltip: 'History',
                onPressed: () => Navigator.push(
                  context,
                  AppRouter.fadeRoute(const HistoryScreen()),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 22),
                tooltip: 'Copy',
                onPressed: _canCopy ? _copyToClipboard : null,
              ),
              const SettingsIconButton(),
            ],
          ),
        if (widget.equation.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: _ProblemCard(
              isFirstKind: isFirstKind,
              problemEquation: _problemEquation,
              historySaved: _historySaved,
              notation: _notation,
            ),
          ),
      ],
    );
  }
}

/// Problem header — plain readable equation (no LaTeX).
class _ProblemCard extends StatelessWidget {
  final bool isFirstKind;
  final String problemEquation;
  final bool historySaved;
  final VolterraNotation? notation;

  const _ProblemCard({
    required this.isFirstKind,
    required this.problemEquation,
    required this.historySaved,
    this.notation,
  });

  @override
  Widget build(BuildContext context) {
    return Selector<ThemeProvider, bool>(
      selector: (_, p) => p.isDarkMode,
      builder: (context, isDark, mathChild) =>
          _buildCard(AppTheme.colorSchemeFor(isDark), isDark, mathChild: mathChild),
      child: ReadableMathText(
        key: const ValueKey('problem_equation'),
        source: problemEquation,
        fontSize: SolutionTypography.problemMath,
        align: TextAlign.left,
      ),
    );
  }

  /// Math.tex never wraps, so a long equation must shrink to fit the card
  /// width instead of overflowing it.
  Widget _shrinkToFitMath(Widget mathText) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: mathText,
    );
  }

  Widget _buildCard(
    ColorScheme scheme,
    bool isDark, {
    Widget? mathChild,
  }) {
    return VolterraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              EquationKindChip(isFirstKind: isFirstKind),
              const SizedBox(width: 8),
              Text(
                'Problem',
                style: TextStyle(
                  fontSize: 11,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              if (historySaved)
                Text(
                  'Saved',
                  style: TextStyle(
                    fontSize: 11,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _shrinkToFitMath(
            mathChild ??
                ReadableMathText(
                  source: problemEquation,
                  fontSize: SolutionTypography.problemMath,
                  align: TextAlign.left,
                ),
          ),
        ],
      ),
    );
  }
}

/// Keeps section + equation board state when scrolled off-screen.
class _KeepAliveSection extends StatefulWidget {
  final SolutionSection section;
  final VolterraNotation? notation;
  final PreparedSectionBoard preparedBoard;
  final bool keepAlive;

  const _KeepAliveSection({
    super.key,
    required this.section,
    required this.notation,
    required this.preparedBoard,
    this.keepAlive = true,
  });

  @override
  State<_KeepAliveSection> createState() => _KeepAliveSectionState();
}

class _KeepAliveSectionState extends State<_KeepAliveSection>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.keepAlive;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RepaintBoundary(
      child: _SectionCard(
        section: widget.section,
        notation: widget.notation,
        preparedBoard: widget.preparedBoard,
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final SolutionSection section;
  final VolterraNotation? notation;
  final PreparedSectionBoard preparedBoard;

  const _SectionCard({
    super.key,
    required this.section,
    this.notation,
    required this.preparedBoard,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = AppTheme.colorSchemeFor(isDark);
    final isFinal = section.isFinal;
    final accent = _SectionSteps._accentFor(section, scheme);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: VolterraUi.cardDecoration(
            context,
            fill: isDark ? scheme.surfaceContainerLow : Colors.white,
            borderColor: isDark
                ? (isFinal
                    ? accent.withValues(alpha: 0.55)
                    : scheme.outline.withValues(alpha: 0.35))
                : VolterraUi.lightStroke,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              VolterraUi.topAccentLine(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.08),
                ),
                child: Text(
                  section.titleFor(
                    notation: notation,
                    outerVar: notation?.outerVar ?? 'x',
                  ),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: isFinal ? 15 : 14,
                    color: isFinal ? accent : scheme.onSurface,
                  ),
                ),
              ),
              _SectionSteps(
                section: section,
                notation: notation,
                preparedBoard: preparedBoard,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionSteps extends StatelessWidget {
  final SolutionSection section;
  final VolterraNotation? notation;
  final PreparedSectionBoard preparedBoard;

  const _SectionSteps({
    required this.section,
    required this.notation,
    required this.preparedBoard,
  });

  static Color _accentFor(SolutionSection section, ColorScheme scheme) {
    if (section.sectionKey == 'ans' || section.isFinal) {
      return const Color(0xFF15803D);
    }
    if (section.sectionKey == 'y0') return scheme.primary;
    final m = RegExp(r'^y(\d+)$').firstMatch(section.sectionKey);
    if (m != null) {
      switch ((int.parse(m.group(1)!) - 1) % 3) {
        case 0:
          return scheme.secondary;
        case 1:
          return scheme.tertiary;
        default:
          return scheme.primary.withValues(alpha: 0.8);
      }
    }
    return scheme.outline;
  }

  TextStyle _noteStyle(ColorScheme scheme) => TextStyle(
        fontSize: SolutionTypography.noteText,
        fontWeight: FontWeight.w400,
        height: 1.35,
        color: scheme.onSurfaceVariant.withValues(alpha: 0.85),
        fontStyle: FontStyle.italic,
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = AppTheme.colorSchemeFor(isDark);
    final isFinal = section.isFinal;
    final accent = _accentFor(section, scheme);
    final fontSize = isFinal
        ? SolutionTypography.finalStepMath
        : SolutionTypography.stepMath;

    if (section.steps.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          'No steps in this section.',
          style: TextStyle(
            fontSize: 13,
            color: scheme.onSurfaceVariant,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(14),
      child: RepaintBoundary(
        child: _SectionEquationBoard(
          steps: preparedBoard.steps,
          longestLineRight: preparedBoard.longestLineRight,
          sectionKey: section.sectionKey,
          notation: notation,
          fontSize: fontSize,
          isDark: isDark,
          emphasize: isFinal,
          accent: accent,
          scheme: scheme,
          noteStyle: _noteStyle(scheme),
        ),
      ),
    );
  }
}

class _SectionEquationBoard extends StatefulWidget {
  static const double equationStart = 12;
  /// Extra swipe room past the longest equation — dividers do not extend into this.
  static const double lineEndPad = 100;

  final List<PreparedBoardStep> steps;
  final double longestLineRight;
  final String sectionKey;
  final VolterraNotation? notation;
  final double fontSize;
  final bool isDark;
  final bool emphasize;
  final Color accent;
  final ColorScheme scheme;
  final TextStyle noteStyle;

  const _SectionEquationBoard({
    required this.steps,
    required this.longestLineRight,
    required this.sectionKey,
    required this.notation,
    required this.fontSize,
    required this.isDark,
    required this.emphasize,
    required this.accent,
    required this.scheme,
    required this.noteStyle,
  });

  @override
  State<_SectionEquationBoard> createState() => _SectionEquationBoardState();
}

class _SectionEquationBoardState extends State<_SectionEquationBoard> {
  final ScrollController _scrollController = ScrollController();

  /// Precomputed in isolate — no live measure/rebuild during scroll.
  double get _longestRight => math.max(
        _SectionEquationBoard.equationStart,
        widget.longestLineRight,
      );

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildMathLineWidget({
    required PreparedBoardStep block,
    required int lineIndex,
    required PreparedBoardLine line,
  }) {
    return ReadableMathText(
      key: ValueKey('${block.stepKey}_$lineIndex'),
      source: line.text,
      fontSize: widget.fontSize,
      align: TextAlign.left,
      fontWeight: widget.emphasize ? FontWeight.w500 : FontWeight.w400,
      notation: widget.notation,
      sectionKey: widget.sectionKey,
      mathStyle: MathStyle.display,
    );
  }

  /// Swipe stops at longest equation + [lineEndPad] — never beyond.
  double _scrollExtentEnd(double blockW) {
    final swipeEnd = _longestRight + _SectionEquationBoard.lineEndPad;
    return swipeEnd <= blockW + 0.5 ? blockW : swipeEnd;
  }

  bool _needsHorizontalScroll(double blockW) =>
      _scrollExtentEnd(blockW) > blockW + 0.5;

  /// Step dividers stop at the longest equation in this section (not the swipe pad).
  double _dividerBodyWidth() {
    return math.max(
      _longestRight - _SectionEquationBoard.equationStart,
      1,
    );
  }

  Widget _divider(double blockW) {
    final scheme = widget.scheme;
    final isDark = widget.isDark;
    final color = isDark
        ? Colors.white.withValues(alpha: 0.52)
        : scheme.outline.withValues(alpha: 0.42);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(width: _SectionEquationBoard.equationStart),
          SizedBox(
            width: _dividerBodyWidth(),
            height: 1,
            child: ColoredBox(color: color),
          ),
        ],
      ),
    );
  }

  Widget _mathLine(
    PreparedBoardStep block,
    int lineIndex,
    PreparedBoardLine line,
    double blockW,
    double scrollExtentEnd,
  ) {
    final slotW = math.max(
      (_needsHorizontalScroll(blockW) ? scrollExtentEnd : blockW) - line.leftPad,
      1.0,
    );
    return Padding(
      padding: EdgeInsets.only(left: line.leftPad),
      child: SizedBox(
        width: slotW,
        child: UnconstrainedBox(
          constrainedAxis: Axis.vertical,
          alignment: Alignment.centerLeft,
          clipBehavior: Clip.hardEdge,
          child: _buildMathLineWidget(
            block: block,
            lineIndex: lineIndex,
            line: line,
          ),
        ),
      ),
    );
  }

  /// Returns next global line index after this step block.
  int _appendStepBlock(
    List<Widget> children,
    PreparedBoardStep block,
    int stepIndex,
    double blockW,
    double scrollExtentEnd,
    int globalLineStart,
  ) {
    var globalLine = globalLineStart;

    if (stepIndex > 0) {
      children.addAll([
        const SizedBox(height: 4),
        _divider(blockW),
        const SizedBox(height: 4),
      ]);
    }

    if (block.noteText.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(
            left: _SectionEquationBoard.equationStart,
            right: 8,
          ),
          child: SizedBox(
            width: math.max(blockW - _SectionEquationBoard.equationStart - 8, 1),
            child: ContextualStepNote(
              text: block.noteText,
              style: widget.noteStyle,
            ),
          ),
        ),
      );
      children.add(const SizedBox(height: 4));
    }

    for (var j = 0; j < block.lines.length; j++) {
      if (j > 0) {
        children.addAll([
          const SizedBox(height: 4),
          _divider(blockW),
          const SizedBox(height: 4),
        ]);
      }
      children.add(
        _mathLine(block, j, block.lines[j], blockW, scrollExtentEnd),
      );
      globalLine++;
    }

    if (stepIndex < widget.steps.length - 1) {
      children.add(const SizedBox(height: 4));
    }

    return globalLine;
  }

  Widget _buildMathColumn(double blockW, double scrollExtentEnd) {
    final children = <Widget>[];
    var globalLine = 0;
    for (var i = 0; i < widget.steps.length; i++) {
      globalLine = _appendStepBlock(
        children,
        widget.steps[i],
        i,
        blockW,
        scrollExtentEnd,
        globalLine,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 36),
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: widget.isDark
            ? VolterraUi.cardInner
                .withValues(alpha: widget.emphasize ? 0.95 : 0.85)
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.isDark
              ? (widget.emphasize
                  ? widget.accent.withValues(alpha: 0.35)
                  : widget.scheme.outline.withValues(alpha: 0.35))
              : VolterraUi.lightStroke,
          width: 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final blockW = constraints.maxWidth;
          final scrollExtentEnd = _scrollExtentEnd(blockW);
          final canScroll = _needsHorizontalScroll(blockW);

          return ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              overscroll: false,
              physics: const ClampingScrollPhysics(),
            ),
            child: Scrollbar(
              controller: _scrollController,
              thumbVisibility: canScroll,
              trackVisibility: false,
              interactive: canScroll,
              thickness: 6,
              radius: const Radius.circular(3),
              child: SingleChildScrollView(
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.hardEdge,
                physics: canScroll
                    ? const ClampingScrollPhysics()
                    : const NeverScrollableScrollPhysics(),
                child: SizedBox(
                  width: scrollExtentEnd,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: ClipRect(
                      child: _buildMathColumn(blockW, scrollExtentEnd),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

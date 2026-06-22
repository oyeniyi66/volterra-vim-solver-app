import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'result_screen.dart';
import 'equation_utils.dart';
import 'solution_parser.dart';
import 'solution_worker.dart';
import 'volterra_solver.dart';
import 'settings_helper.dart';
import 'app_router.dart';
import 'theme/app_theme.dart';
import 'theme/volterra_ui.dart';
import 'theme_provider.dart';
import 'widgets/app_widgets.dart';
import 'volterra_notation.dart';

/// Smooth loading bar — width animates in sync with the % counter.
class _AnimatedProgressTrack extends StatelessWidget {
  final int progress;
  final Color trackColor;

  static const _trackWidth = 280.0;
  static const _trackHeight = 6.0;

  const _AnimatedProgressTrack({
    required this.progress,
    required this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final fraction = (progress / 100).clamp(0.0, 1.0);
    return SizedBox(
      width: _trackWidth,
      height: _trackHeight,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            ColoredBox(
              color: trackColor,
              child: const SizedBox(
                width: _trackWidth,
                height: _trackHeight,
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              width: _trackWidth * fraction,
              height: _trackHeight,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [VolterraUi.purple, VolterraUi.tealBright],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StageChip extends StatelessWidget {
  final String label;
  final bool active;
  final Color? activeColor;

  const _StageChip({
    required this.label,
    required this.active,
    this.activeColor,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = activeColor ?? scheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: active ? color : scheme.outline.withValues(alpha: 0.5),
          width: 1,
        ),
        color: active ? color.withValues(alpha: 0.08) : Colors.transparent,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: active ? color : scheme.onSurfaceVariant.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}

class _MathLoader extends StatelessWidget {
  final Color color;
  final int progress;
  final int iterationCount;

  const _MathLoader({
    required this.color,
    required this.progress,
    this.iterationCount = EquationInput.defaultIterations,
  });

  int get _stageIndex {
    if (progress < 25) return 0;
    if (progress < 50) return 1;
    if (progress < 75) return 2;
    if (progress < 92) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stage = _stageIndex;
    const subtitles = [
      'Reading the equation structure…',
      'Expanding kernel and y-terms…',
      'Evaluating Volterra integrals…',
      'Applying VIM iterations…',
      'Formatting the solution…',
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const VolterraComputingOrb(size: 156),
        const SizedBox(height: 28),
        Text(
          'Solving…',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          EquationInput.vimIterationsRequested(iterationCount),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primary,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                subtitles[stage],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _AnimatedProgressTrack(
          progress: progress,
          trackColor: scheme.surfaceContainerHighest,
        ),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$progress',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w300,
                  color: scheme.onSurface,
                ),
              ),
              TextSpan(
                text: '%',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w400,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            _StageChip(label: 'Parse', active: stage >= 0, activeColor: scheme.primary),
            _StageChip(
              label: 'Expand',
              active: stage >= 1,
              activeColor: VolterraUi.purple,
            ),
            _StageChip(label: 'Integrate', active: stage >= 2),
            _StageChip(label: 'Iterate', active: stage >= 3),
            _StageChip(label: 'Format', active: stage >= 4),
          ],
        ),
      ],
    );
  }
}

class CountdownScreen extends StatefulWidget {
  final String question;
  final bool isFirstKind;
  final EquationInput? equationInput;

  const CountdownScreen({
    super.key,
    required this.question,
    this.isFirstKind = false,
    this.equationInput,
  });
  @override
  State<CountdownScreen> createState() => _CountdownScreenState();
}

class _CountdownScreenState extends State<CountdownScreen> {
  final ValueNotifier<int> _progress = ValueNotifier(0);
  Timer? progressTimer;
  bool isFetching = false;
  bool solutionReady = false;
  bool apiFinished = false;
  bool hasError = false;
  String? errorMessage;
  List<String>? solutionSteps;
  PreparedResultScreen? preparedSolution;

  @override
  void initState() {
    super.initState();
    startFetching();
  }

  VolterraNotation? _resolveNotation() {
    final input = widget.equationInput;
    if (input != null && input.activeYTerm.isNotEmpty) {
      return VolterraNotation.fromEquationInput(input);
    }
    if (widget.question.trim().isNotEmpty) {
      return VolterraNotation.fromEquation(widget.question);
    }
    return null;
  }

  void startFetching() {
    progressTimer?.cancel();
    _progress.value = 0;
    setState(() {
      isFetching = true;
      solutionReady = false;
      apiFinished = false;
      hasError = false;
      errorMessage = null;
      solutionSteps = null;
      preparedSolution = null;
    });
    startFakeProgress();
    fetchSolution();
  }

  void startFakeProgress() {
    progressTimer = Timer.periodic(const Duration(milliseconds: 400), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (!apiFinished) {
        if (_progress.value < 92) _progress.value++;
      } else {
        if (_progress.value < 100) {
          _progress.value = (_progress.value + 4).clamp(0, 100);
        } else {
          timer.cancel();
          setState(() {
            solutionReady = true;
            isFetching = false;
          });
        }
      }
    });
  }

  Future<void> fetchSolution() async {
    try {
      final solver = context.read<VolterraSolver>();
      final result = widget.equationInput != null
          ? await solver.solveInput(widget.equationInput!)
          : await solver.solve(
              widget.question,
              isFirstKind: widget.isFirstKind,
            );
      if (!mounted) return;
      final prepared = await SolutionWorker.prepareResultScreen(
        rawSteps: result,
        equationInput: widget.equationInput,
        requestedIterations:
            widget.equationInput?.effectiveIterations ??
                EquationInput.defaultIterations,
      );
      if (!mounted) return;
      setState(() {
        solutionSteps = result;
        preparedSolution = prepared;
        apiFinished = true;
      });
    } catch (e) {
      progressTimer?.cancel();
      if (!mounted) return;
      setState(() {
        isFetching = false;
        hasError = true;
        errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void openSolution() {
    if (solutionSteps == null) return;
    Navigator.pushReplacement(
      context,
      AppRouter.scaleRoute(
        ResultScreen(
          solutionSteps: solutionSteps!,
          prefetched: preparedSolution,
          equation: widget.question,
          equationInput: widget.equationInput,
          requestedIterations:
              widget.equationInput?.effectiveIterations ??
                  EquationInput.defaultIterations,
        ),
      ),
    );
  }

  @override
  void dispose() {
    progressTimer?.cancel();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: const VolterraAppBar(
        title: 'Computing Solution',
        showBack: false,
        actions: [SettingsIconButton()],
      ),
      body: VolterraScreenBackdrop(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: isFetching
                ? ValueListenableBuilder<int>(
                    valueListenable: _progress,
                    builder: (context, progress, _) => _MathLoader(
                      color: scheme.primary,
                      progress: progress,
                      iterationCount:
                          widget.equationInput?.effectiveIterations ??
                              EquationInput.defaultIterations,
                    ),
                  )
                : hasError
                    ? EmptyState(
                        icon: Icons.cloud_off_rounded,
                        title: 'Could not solve',
                        subtitle: errorMessage ??
                            'Check your connection and API key, then try again.',
                        action: SmartActionBar(
                          children: [
                            VolterraPrimaryButton(
                              label: 'Retry',
                              icon: Icons.refresh_rounded,
                              onPressed: startFetching,
                            ),
                            VolterraSecondaryButton(
                              label: 'Back',
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                      )
                    : solutionReady
                        ? _SolutionReadyPanel(
                            onView: openSolution,
                            equationInput: widget.equationInput,
                            solutionSteps: solutionSteps,
                          )
                        : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

class _SolutionReadyPanel extends StatelessWidget {
  final VoidCallback onView;
  final EquationInput? equationInput;
  final List<String>? solutionSteps;

  const _SolutionReadyPanel({
    required this.onView,
    this.equationInput,
    this.solutionSteps,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final kind = equationInput?.isFirstKind == true ? '1st' : '2nd';
    final requested = equationInput?.effectiveIterations ??
        EquationInput.defaultIterations;
    final delivered = solutionSteps == null
        ? 0
        : highestDeliveredIterateIndex(solutionSteps!);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 120,
          height: 120,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.25),
                    width: 2,
                  ),
                ),
              ),
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primary.withValues(alpha: 0.1),
                ),
              ),
              Icon(Icons.check_circle_rounded, size: 56, color: scheme.primary),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Solution Ready',
          style: VolterraUi.screenTitle(context).copyWith(fontSize: 24),
        ),
        const SizedBox(height: 8),
        Text(
          EquationInput.solutionReadyWithIterations(requested),
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                value: '$requested',
                label: 'REQUESTED',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(
                value: delivered > 0 ? '$delivered' : '…',
                label: 'DELIVERED',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatCard(value: kind, label: 'KIND'),
            ),
          ],
        ),
        const SizedBox(height: 28),
        VolterraPrimaryButton(
          label: 'View Solution',
          icon: Icons.visibility_outlined,
          expanded: true,
          onPressed: onView,
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;

  const _StatCard({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: VolterraUi.tealDim,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

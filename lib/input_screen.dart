import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'history_screen.dart';
import 'preview_screen.dart';
import 'equation_utils.dart';
import 'openai_service.dart';
import 'theme_provider.dart';
import 'settings_helper.dart';
import 'app_router.dart';
import 'theme/volterra_ui.dart';
import 'widgets/app_widgets.dart';
import 'widgets/input_responsive.dart';
import 'widgets/readable_math_text.dart';

/// Text-field sizing (+20% from compact base). Excludes live preview & sign row.
abstract final class _FieldUi {
  static const minHeight = 59.0;
  static const kindMinHeight = 61.0;
  static const valueSlot = 31.0;
  static const kindValueSlot = 29.0;
  static const kindValueSlotActive = 26.0;
  static const padding = EdgeInsets.fromLTRB(12, 11, 12, 6);
  static const kindPadding = EdgeInsets.fromLTRB(12, 12, 12, 6);
  static const bottomGap = 7.0;
  static const radius = 14.0;
  static const labelSize = 11.0;
  static const inputSize = 17.0;
  static const hintSize = 16.0;
  static const kindHintSize = 14.0;
  static const letterSpacing = 0.6;
}

/// Sign-before-∫ row (−40% from compact base).
abstract final class _SignRowUi {
  static const padding = EdgeInsets.fromLTRB(6, 5, 6, 4);
  static const bottomGap = 4.0;
  static const radius = 7.0;
  static const labelSize = 5.0;
  static const buttonSize = 8.0;
  static const hintSize = 7.0;
  static const gapSm = 3.0;
  static const gapMd = 4.0;
}

class InputScreen extends StatefulWidget {
  const InputScreen({super.key});
  @override
  State<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends State<InputScreen> {
  final equationController = TextEditingController();

  // Field-by-field
  final fxController = TextEditingController();
  final lhsController = TextEditingController();
  final kernelController = TextEditingController();
  final yTermFirstKindController = TextEditingController();
  final yTermSecondKindController = TextEditingController();
  final lowerLimitController = TextEditingController();
  final upperLimitController = TextEditingController();
  final integrationVarController = TextEditingController();

  final iterationCountController = TextEditingController(text: '3');

  String? _activeKind = 'first';
  final FocusNode _firstYFocus = FocusNode();
  final FocusNode _secondYFocus = FocusNode();
  final FocusNode _lhsFocus = FocusNode();
  bool _lhsAutoFilled = true;
  bool _showFieldGuide = false;
  String _integralSign = '+';
  bool _inFieldEquationSync = false;
  Timer? _equationSyncDebounce;
  Timer? _fieldsSyncDebounce;
  late final MergedListenable _previewInputs;

  File? snappedImage;
  bool isLoadingOCR = false;
  String? ocrStatusMessage;
  final _picker = ImagePicker();

  bool get _firstYHas => yTermFirstKindController.text.trim().isNotEmpty;
  bool get _secondYHas => yTermSecondKindController.text.trim().isNotEmpty;

  String? get _highlightedKind {
    if (_firstYHas) return 'first';
    if (_secondYHas) return 'second';
    return _activeKind;
  }

  @override
  void initState() {
    super.initState();
    _previewInputs = MergedListenable([
      equationController,
      fxController,
      lhsController,
      kernelController,
      yTermFirstKindController,
      yTermSecondKindController,
      lowerLimitController,
      upperLimitController,
      integrationVarController,
    ]);
    lowerLimitController.text = '0';
    upperLimitController.text = 'x';
    integrationVarController.text = 't';
    _firstYFocus.addListener(_onYFocusChange);
    _secondYFocus.addListener(_onYFocusChange);
    fxController.addListener(_onFxChanged);
    equationController.addListener(_onEquationEdited);
    fxController.addListener(_onManualFieldEdited);
    kernelController.addListener(_onManualFieldEdited);
    yTermFirstKindController.addListener(_onManualFieldEdited);
    yTermSecondKindController.addListener(_onManualFieldEdited);
    lhsController.addListener(_onManualFieldEdited);
    lowerLimitController.addListener(_onManualFieldEdited);
    upperLimitController.addListener(_onManualFieldEdited);
    integrationVarController.addListener(_onManualFieldEdited);
  }

  void _onEquationEdited() {
    if (_inFieldEquationSync) return;
    _equationSyncDebounce?.cancel();
    _equationSyncDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted || _inFieldEquationSync) return;
      _inFieldEquationSync = true;
      try {
        _syncFieldsFromEquation();
      } finally {
        _inFieldEquationSync = false;
      }
    });
  }

  void _onManualFieldEdited() {
    if (_inFieldEquationSync) return;
    _fieldsSyncDebounce?.cancel();
    _fieldsSyncDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted || _inFieldEquationSync) return;
      _inFieldEquationSync = true;
      try {
        _syncEquationFromFields();
      } finally {
        _inFieldEquationSync = false;
      }
    });
  }

  /// Rebuilds the full-equation field from structured inputs.
  void _syncEquationFromFields() {
    final m = _manualInput;
    if (!m.hasAnyData) return;
    final built = EquationParser.resolvedOcrEquation({
      'rawEquation': '',
      'unknownLhs': m.unknownLhsOverride,
      'fx': m.fx,
      'kernel': m.kernel,
      'yTerm': m.activeYTerm,
      'lowerLimit': m.effectiveLower,
      'upperLimit': m.effectiveUpper,
      'integrationVar': m.effectiveVar,
      'integralSign': m.effectiveIntegralSign,
      'equationType': m.isSecondKind ? 'secondKind' : 'firstKind',
    });
    if (built.trim().isEmpty) return;
    equationController.text = built;
  }

  /// Parses the full-equation field back into structured inputs.
  void _syncFieldsFromEquation() {
    final raw = equationController.text.trim();
    if (raw.isEmpty) return;
    final norm = LatexUtils.normalizeUserEquation(raw);
    if (!norm.contains('=')) return;
    if (!norm.contains('∫') && !norm.toLowerCase().contains(r'\int')) return;
    _applyParsedFields(EquationParser.fieldsFromEquation(norm));
  }

  void _selectKindFocus(String kind) {
    if (_firstYHas || _secondYHas) return;
    setState(() => _activeKind = kind);
  }

  void _onYFocusChange() {
    if (_firstYHas || _secondYHas) return;
    final next = _firstYFocus.hasFocus
        ? 'first'
        : (_secondYFocus.hasFocus ? 'second' : _activeKind);
    if (next != _activeKind) setState(() => _activeKind = next);
  }

  void _onFxChanged() {
    if (_highlightedKind != 'second') return;
    _syncLhsFromInputs();
  }

  String _defaultLhsFromInputs() {
    final outer = EquationParser.outerVarFromFx(
      fxController.text,
      fallback: upperLimitController.text.trim().isEmpty
          ? 'x'
          : upperLimitController.text.trim(),
    );
    final head = EquationParser.functionHeadFromYTerm(
      yTermSecondKindController.text,
    );
    return '$head($outer)';
  }

  String _rewriteLhsKeepingLinks(String current) {
    final desired = _defaultLhsFromInputs().trim();
    if (desired.isEmpty) return current;

    final dm = RegExp(r'^([A-Za-z]+)\s*\(\s*([A-Za-z])\s*\)')
        .firstMatch(desired);
    final desiredHead = dm?.group(1) ?? 'y';
    final desiredArg = (dm?.group(2) ?? 'x').toLowerCase();

    final t = current.trim();
    if (t.isEmpty) return '$desiredHead($desiredArg)';

    final call = RegExp(r'([A-Za-z]+)\s*\(\s*([A-Za-z])[^)]*\)');
    final m = call.firstMatch(t);
    if (m == null) return t;
    final before = t.substring(0, m.start);
    final after = t.substring(m.end);
    return '$before$desiredHead($desiredArg)$after';
  }

  void _syncLhsFromInputs() {
    if (_highlightedKind != 'second') return;
    final next = _rewriteLhsKeepingLinks(lhsController.text);
    if (next != lhsController.text) {
      if (!_lhsAutoFilled && lhsController.text.trim().isNotEmpty) return;
      setState(() {
        _lhsAutoFilled = lhsController.text.trim().isEmpty;
        lhsController.text = next;
      });
    }
  }

  EquationInput get _manualInput => EquationInput(
        fx: fxController.text,
        kernel: kernelController.text,
        yTermFirstKind: yTermFirstKindController.text,
        yTermSecondKind: yTermSecondKindController.text,
        unknownLhsOverride:
            _highlightedKind == 'second' ? lhsController.text : '',
        lowerLimit: lowerLimitController.text,
        upperLimit: upperLimitController.text,
        integrationVar: integrationVarController.text,
        iterationCount: EquationInput.parseIterationCount(
              iterationCountController.text,
            ) ??
            EquationInput.defaultIterations,
        kindHint: _highlightedKind,
        integralSign: _integralSign,
      );

  String get _previewText {
    final raw = equationController.text.trim();
    if (raw.isNotEmpty) {
      return LatexUtils.normalizeUserEquation(raw);
    }
    final input = _manualInput;
    if (!input.hasAnyData) return '';
    try {
      return input.buildBackend();
    } catch (_) {
      return '';
    }
  }

  @override
  void dispose() {
    _equationSyncDebounce?.cancel();
    _fieldsSyncDebounce?.cancel();
    _previewInputs.dispose();
    _firstYFocus.removeListener(_onYFocusChange);
    _secondYFocus.removeListener(_onYFocusChange);
    fxController.removeListener(_onFxChanged);
    fxController.removeListener(_onManualFieldEdited);
    kernelController.removeListener(_onManualFieldEdited);
    yTermFirstKindController.removeListener(_onManualFieldEdited);
    yTermSecondKindController.removeListener(_onManualFieldEdited);
    lhsController.removeListener(_onManualFieldEdited);
    lowerLimitController.removeListener(_onManualFieldEdited);
    upperLimitController.removeListener(_onManualFieldEdited);
    integrationVarController.removeListener(_onManualFieldEdited);
    equationController.removeListener(_onEquationEdited);
    _firstYFocus.dispose();
    _secondYFocus.dispose();
    _lhsFocus.dispose();
    for (final c in [
      equationController,
      fxController,
      lhsController,
      kernelController,
      yTermFirstKindController,
      yTermSecondKindController,
      lowerLimitController,
      upperLimitController,
      integrationVarController,
      iterationCountController,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _resetFields() {
    setState(() {
      equationController.clear();
      fxController.clear();
      lhsController.clear();
      _lhsAutoFilled = true;
      kernelController.clear();
      yTermFirstKindController.clear();
      yTermSecondKindController.clear();
      lowerLimitController.text = '0';
      upperLimitController.text = 'x';
      integrationVarController.text = 't';
      iterationCountController.text = '${EquationInput.defaultIterations}';
      _integralSign = '+';
      snappedImage = null;
      ocrStatusMessage = null;
      isLoadingOCR = false;
      _activeKind = 'first';
    });
  }

  Future<void> showImageOptions() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
        ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Camera'),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
        ),
        ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Gallery'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final picked = await _picker.pickImage(source: source, imageQuality: 85);
    if (picked == null || !mounted) return;
    setState(() {
      snappedImage = File(picked.path);
      ocrStatusMessage = null;
    });
  }

  void _applyParsedFields(Map<String, String> data) {
    final sign = (data['integralSign'] ?? '').trim();
    _integralSign = sign == '-'
        ? '-'
        : EquationParser.extractIntegralSignFromEquation(
            data['rawEquation'] ?? '',
          );
    fxController.text = data['fx'] ?? '';
    kernelController.text = data['kernel'] ?? '';
    lowerLimitController.text = data['lowerLimit']?.isNotEmpty == true
        ? data['lowerLimit']!
        : '0';
    upperLimitController.text = data['upperLimit']?.isNotEmpty == true
        ? data['upperLimit']!
        : 'x';
    integrationVarController.text = data['integrationVar']?.isNotEmpty == true
        ? data['integrationVar']!
        : 't';
    final yTerm = data['yTerm'] ?? '';
    final integrationVar = integrationVarController.text.trim().isEmpty
        ? 't'
        : integrationVarController.text.trim();
    final integrand = yTerm.trim().isEmpty ? 'y($integrationVar)' : yTerm;
    final resolved = EquationParser.resolveKindFromOcr(
      rawEquation: data['rawEquation'],
      equationType: data['equationType'],
      fx: fxController.text,
      kernel: kernelController.text,
      yTerm: integrand,
      lowerLimit: lowerLimitController.text,
      upperLimit: upperLimitController.text,
      integrationVar: integrationVar,
    );
    final useSecond = resolved == VolterraEquationKind.second;
    if (useSecond) {
      yTermSecondKindController.text = integrand;
      yTermFirstKindController.clear();
          _activeKind = 'second';
      lhsController.text = (data['unknownLhs'] ?? '').trim();
      _lhsAutoFilled = lhsController.text.trim().isEmpty;
      if (lhsController.text.trim().isEmpty) _syncLhsFromInputs();
        } else {
      yTermFirstKindController.text = integrand;
      yTermSecondKindController.clear();
          _activeKind = 'first';
      lhsController.clear();
    }
  }

  Future<void> extractFromImage() async {
    final file = snappedImage;
    if (file == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Take or choose a photo first.')),
      );
      return;
    }
    setState(() {
      isLoadingOCR = true;
      ocrStatusMessage = 'Reading equation from image…';
    });
    try {
      final data = EquationParser.normalizeOcrFields(
        await context.read<OpenAIService>().imageToStructuredData(file),
      );
      if (!mounted) return;
      setState(() {
        final resolved = EquationParser.resolvedOcrEquation(data);
        _inFieldEquationSync = true;
        try {
          _applyParsedFields(data);
          equationController.text = resolved;
        } finally {
          _inFieldEquationSync = false;
        }
        ocrStatusMessage = 'Equation filled from image.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => ocrStatusMessage = 'Could not extract: $e');
    } finally {
      if (mounted) setState(() => isLoadingOCR = false);
    }
  }

  Future<void> handlePreview() async {
    final iterCount = EquationInput.parseIterationCount(
          iterationCountController.text,
        ) ??
        EquationInput.defaultIterations;
    final iterErr =
        _manualInput.validateIterations(iterationCountController.text);
    if (iterErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(iterErr)));
      return;
    }

  if (equationController.text.trim().isEmpty) {
      _syncEquationFromFields();
    }
    final fullText = equationController.text.trim();
    if (fullText.isNotEmpty) {
      Navigator.push(
        context,
        AppRouter.slideRoute(
          PreviewScreen(
            rawEquation: fullText,
            iterationCount: iterCount,
            snappedImage: snappedImage,
          ),
        ),
      );
      return;
    }

    final manual = _manualInput;
    if (!manual.hasAnyData) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter equation details or scan an image.'),
        ),
      );
      return;
    }
    final error = manual.validate();
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    Navigator.push(
      context,
      AppRouter.slideRoute(
        PreviewScreen(
          fx: manual.fx,
          kernel: manual.kernel,
          yTermFirstKind: manual.yTermFirstKind,
          yTermSecondKind: manual.yTermSecondKind,
          lowerLimit: manual.effectiveLower,
          upperLimit: manual.effectiveUpper,
          integrationVar: manual.effectiveVar,
          lhs: manual.unknownLhsOverride,
          iterationCount: manual.effectiveIterations,
      snappedImage: snappedImage,
          kindHint: _highlightedKind,
          integralSign: _integralSign,
        ),
      ),
    );
  }

  Widget _ocrStatus(String msg) {
    final lower = msg.toLowerCase();
    if (lower.contains('fail') || lower.contains('could not')) {
      return StatusBanner.error(msg);
    }
    if (lower.contains('extracted') || lower.contains('filled from image')) {
      return StatusBanner.success(msg);
    }
    return StatusBanner.info(msg);
  }

  Widget _buildLivePreview(ColorScheme scheme) {
    return VolterraCard(
      title: 'Live preview',
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 51, maxHeight: 102),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          color: VolterraUi.fieldFill(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: VolterraUi.strokeBorder(context)),
        ),
        child: DebouncedLatexPreview(
          inputListenable: _previewInputs,
          textForPreview: () => _previewText,
          maxFontSize: 15,
          emptyPlaceholder: Center(
            child: Text(
              'Preview appears as you type',
              style: TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildManualFields(ThemeProvider theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ManualEntryHeader(onToggleGuide: () {
          setState(() => _showFieldGuide = !_showFieldGuide);
        }),
        if (_showFieldGuide) const _FieldGuideCard(),
        if (_highlightedKind == 'second') ...[
          Row(
            children: [
              Expanded(
                child: _buildDesignField(
                  theme,
                  fxController,
                  label: 'F(X)',
                  tag: 'rhs',
                  mathHintLatex: '1, x, (3/2)x - 1/3, e^x+e-1',
                  onChange: (_) => _syncLhsFromInputs(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildDesignField(
                  theme,
                  lhsController,
                  label: 'LHS',
                  tag: 'optional',
                  mathHintLatex: 'u(x), y(t)',
                  focusNode: _lhsFocus,
                  onChange: (_) => setState(() => _lhsAutoFilled = false),
                ),
              ),
            ],
          ),
          _IntegralSignRow(
            sign: _integralSign,
            onChanged: (s) {
              if (_inFieldEquationSync) return;
              _inFieldEquationSync = true;
              try {
                setState(() => _integralSign = s);
                _syncEquationFromFields();
              } finally {
                _inFieldEquationSync = false;
              }
            },
          ),
        ] else ...[
          _buildDesignField(
            theme,
            fxController,
            label: 'F(X)',
            tag: 'rhs',
            mathHintLatex: 'x, (1/6)x³, x³+√x',
          ),
        ],
        _buildDesignField(
          theme,
          kernelController,
          label: 'KERNEL K(X,T)',
          mathHintLatex: 'x-t, 1, 1/√(x-t)',
        ),
        _KindSection(
          theme: theme,
          firstCtrl: yTermFirstKindController,
          secondCtrl: yTermSecondKindController,
          highlightedKind: _highlightedKind,
          firstFocus: _firstYFocus,
          secondFocus: _secondYFocus,
          firstLocked: _secondYHas,
          secondLocked: _firstYHas,
          onSelectFirst: () => _selectKindFocus('first'),
          onSelectSecond: () => _selectKindFocus('second'),
          onFirstChanged: (v) => setState(() {
            if (v.trim().isNotEmpty) {
              _activeKind = 'first';
              yTermSecondKindController.clear();
              final ev = EquationParser.extractIntegrationVariable(v);
              if (ev != null && ev.isNotEmpty) {
                integrationVarController.text = ev;
              }
            } else if (!_secondYHas) {
              _onYFocusChange();
            } else {
              _activeKind = 'second';
            }
          }),
          onSecondChanged: (v) => setState(() {
            if (v.trim().isNotEmpty) {
              _activeKind = 'second';
              yTermFirstKindController.clear();
              final ev = EquationParser.extractIntegrationVariable(v);
              if (ev != null && ev.isNotEmpty) {
                integrationVarController.text = ev;
              }
              _syncLhsFromInputs();
            } else if (!_firstYHas) {
              _onYFocusChange();
            } else {
              _activeKind = 'first';
            }
          }),
        ),
        Row(
          children: [
            Expanded(
              child: _buildDesignField(
                theme,
                lowerLimitController,
                label: 'LOWER',
                mathHintLatex: '0',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildDesignField(
                theme,
                upperLimitController,
                label: 'UPPER',
                mathHintLatex: 'x, 1, π/2',
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _buildDesignField(
                theme,
                iterationCountController,
                label: 'ITERATIONS',
                tag: 'VIM',
                hint: '${EquationInput.defaultIterations}',
                keyboardType: TextInputType.number,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildDesignField(
                theme,
                integrationVarController,
                label: 'VARIABLE',
                mathHintLatex: 't, τ, ξ',
                onChange: (v) {
                  if (v.isEmpty) return;
                  if (_highlightedKind == 'second') _syncLhsFromInputs();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const VolterraSectionHeading('Full equation'),
        const SizedBox(height: 6),
        Text(
          'Built from the fields above — edit here before preview. Fractions, π, √, and singular kernels are supported.',
          style: TextStyle(
            fontSize: 12,
            height: 1.35,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        _EquationField(controller: equationController, theme: theme),
      ],
    );
  }

  Widget _buildDesignField(
    ThemeProvider theme,
    TextEditingController controller, {
    required String label,
    String? tag,
    String? hint,
    String? mathHintLatex,
    bool enabled = true,
    TextInputType? keyboardType,
    void Function(String)? onChange,
    FocusNode? focusNode,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: _FieldUi.bottomGap),
      child: Container(
        padding: _FieldUi.padding,
        constraints: const BoxConstraints(minHeight: _FieldUi.minHeight),
        decoration: BoxDecoration(
          color: VolterraUi.fieldFill(context),
          borderRadius: BorderRadius.circular(_FieldUi.radius),
          border: Border.all(color: VolterraUi.strokeBorder(context), width: 1),
          boxShadow: VolterraUi.isDark(context)
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: _FieldUi.labelSize,
                    fontWeight: FontWeight.w700,
                    letterSpacing: _FieldUi.letterSpacing,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                if (tag != null) ...[
                  const SizedBox(width: 6),
                  VolterraTagChip(label: tag),
                ],
              ],
            ),
            _VolterraFieldValue(
              height: _FieldUi.valueSlot,
              theme: theme,
              controller: controller,
              mathHintLatex: mathHintLatex,
              hint: hint,
              enabled: enabled,
              keyboardType: keyboardType,
              onChanged: onChange,
              focusNode: focusNode,
              mathHintFontSize: _FieldUi.hintSize,
              inputFontSize: _FieldUi.inputSize,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Selector<ThemeProvider, bool>(
      selector: (_, p) => p.isDarkMode,
      builder: (context, isDark, _) {
        final theme = context.read<ThemeProvider>();
        final scheme = Theme.of(context).colorScheme;
        return _buildScaffold(theme, scheme);
      },
    );
  }

  Widget _buildScaffold(ThemeProvider theme, ColorScheme scheme) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: VolterraAppBar(
        title: 'Enter Equation',
        subtitle: 'Volterra VIM Solver',
        actions: [
          VolterraCircleIconButton(
            icon: Icons.history_rounded,
            tooltip: 'History',
            onPressed: () => Navigator.push(
              context,
              AppRouter.fadeRoute(const HistoryScreen()),
            ),
          ),
          const SettingsIconButton(),
        ],
      ),
      body: VolterraScreenBackdrop(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RepaintBoundary(
                      child: _ReferenceStructure(
                        theme: theme,
                        activeKind: _highlightedKind,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const VolterraSectionHeading('Scan equation'),
                    const SizedBox(height: 8),
                    VolterraAccentCard(
                      topAccent: false,
        padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 88),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                VolterraScanPhotoButton(
                                  onPressed:
                                      isLoadingOCR ? null : showImageOptions,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    'Handwritten or printed equation',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.35,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                if (snappedImage != null)
                                  IconButton(
                                    icon: Icon(
                                      Icons.refresh_rounded,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    tooltip: 'Reset',
                                    onPressed: _resetFields,
                                  ),
                              ],
                            ),
                          ),
            if (snappedImage != null) ...[
              const SizedBox(height: 12),
                            ScannedImagePreview(
                              imageFile: snappedImage!,
                              height: 200,
                            ),
                            const SizedBox(height: 12),
                            SmartActionBar(
                              children: [
                                VolterraPrimaryButton(
                                  label: isLoadingOCR
                                      ? 'Extracting…'
                                      : 'Extract',
                                  icon: Icons.document_scanner_outlined,
                                  onPressed:
                                      isLoadingOCR ? null : extractFromImage,
                                ),
                              ],
              ),
            ],
            if (isLoadingOCR) ...[
              const SizedBox(height: 12),
                            const LinearProgressIndicator(),
            ],
            if (ocrStatusMessage != null) ...[
              const SizedBox(height: 12),
                            _ocrStatus(ocrStatusMessage!),
                          ],
                        ],
                      ),
                    ),
          const SizedBox(height: 12),
                    RepaintBoundary(child: _buildManualFields(theme)),
                    const SizedBox(height: 12),
                    RepaintBoundary(
                      child: _buildLivePreview(scheme),
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: VolterraPrimaryButton(
                  label: 'Preview Equation',
                  icon: Icons.arrow_forward_rounded,
                  expanded: true,
                  onPressed: handlePreview,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Value row: math hint and input vertically centered in the field body.
class _VolterraFieldValue extends StatelessWidget {
  final double? height;
  final ThemeProvider theme;
  final TextEditingController controller;
  final String? mathHintLatex;
  final String? hint;
  final bool enabled;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int? maxLines;
  final void Function(String)? onChanged;
  final FocusNode? focusNode;
  final VoidCallback? onTap;
  final double mathHintFontSize;
  final double inputFontSize;

  const _VolterraFieldValue({
    this.height,
    required this.theme,
    required this.controller,
    this.mathHintLatex,
    this.hint,
    this.enabled = true,
    this.keyboardType,
    this.textInputAction,
    this.maxLines,
    this.onChanged,
    this.focusNode,
    this.onTap,
    this.mathHintFontSize = _FieldUi.hintSize,
    this.inputFontSize = _FieldUi.inputSize,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final showMathHint =
            mathHintLatex != null && controller.text.trim().isEmpty;
        final field = TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          maxLines: maxLines ?? 1,
          minLines: 1,
          textAlign: TextAlign.start,
          onChanged: onChanged,
          onTap: onTap,
          style: TextStyle(
            color: theme.primaryTextColor,
            fontSize: inputFontSize,
            height: 1.2,
          ),
          decoration: InputDecoration(
            hintText: showMathHint ? null : hint,
            isDense: true,
            isCollapsed: height != null,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            hintStyle: TextStyle(
              color: theme.subtleTextColor,
              fontSize: inputFontSize - 1,
            ),
            contentPadding: height != null
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(vertical: 2),
          ),
        );

        if (height == null) {
          return Align(alignment: Alignment.centerLeft, child: field);
        }

        return SizedBox(
          height: height,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              if (showMathHint)
                IgnorePointer(
                  child: Opacity(
                    opacity: 0.55,
                    child: ReadableMathText(
                      source: mathHintLatex!,
                      fontSize: mathHintFontSize,
                      align: TextAlign.left,
                      isFieldHint: true,
                    ),
                  ),
                ),
              field,
            ],
          ),
        );
      },
    );
  }
}

class _EquationField extends StatelessWidget {
  final TextEditingController controller;
  final ThemeProvider theme;

  const _EquationField({
    required this.controller,
    required this.theme,
  });

  static const _exampleLatex = r'u(x)=1+\int_0^x u(t)\,dt';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isEmpty = controller.text.trim().isEmpty;
        return Padding(
      padding: const EdgeInsets.only(bottom: _FieldUi.bottomGap),
      child: Container(
        padding: _FieldUi.padding,
        constraints: const BoxConstraints(minHeight: _FieldUi.minHeight),
        decoration: BoxDecoration(
          color: VolterraUi.fieldFill(context),
          borderRadius: BorderRadius.circular(_FieldUi.radius),
          border: Border.all(color: VolterraUi.strokeBorder(context), width: 1),
          boxShadow: VolterraUi.isDark(context)
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'EQUATION',
              style: TextStyle(
                fontSize: _FieldUi.labelSize,
                fontWeight: FontWeight.w700,
                letterSpacing: _FieldUi.letterSpacing,
                color: scheme.onSurfaceVariant,
              ),
            ),
            _VolterraFieldValue(
              height: isEmpty ? _FieldUi.valueSlot : null,
              theme: theme,
              controller: controller,
              mathHintLatex: isEmpty ? _exampleLatex : null,
              maxLines: 3,
              keyboardType: TextInputType.multiline,
              textInputAction: TextInputAction.newline,
              mathHintFontSize: _FieldUi.hintSize,
              inputFontSize: _FieldUi.inputSize,
            ),
          ],
        ),
      ),
    );
      },
    );
  }
}

class _IntegralSignRow extends StatelessWidget {
  final String sign;
  final ValueChanged<String> onChanged;

  const _IntegralSignRow({
    required this.sign,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: _SignRowUi.bottomGap),
      child: Container(
        padding: _SignRowUi.padding,
    decoration: BoxDecoration(
          color: VolterraUi.fieldFill(context),
          borderRadius: BorderRadius.circular(_SignRowUi.radius),
          border: Border.all(color: VolterraUi.strokeBorder(context)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'SIGN BEFORE ∫',
              style: TextStyle(
                fontSize: _SignRowUi.labelSize,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: _SignRowUi.gapMd),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: '+', label: Text('+')),
                ButtonSegment(value: '-', label: Text('−')),
              ],
              selected: {sign},
              onSelectionChanged: (s) => onChanged(s.first),
              style: ButtonStyle(
                visualDensity: VisualDensity.compact,
                padding: WidgetStateProperty.all(
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                ),
                textStyle: WidgetStateProperty.all(
                  const TextStyle(
                    fontSize: _SignRowUi.buttonSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: _SignRowUi.gapSm),
            Center(
              child: ReadableMathText(
                source: sign == '-'
                    ? r'y(t)=1-\int_0^x y(\tau)\,d\tau'
                    : r'y(x)=f(x)+\int_0^x K(x,t)\,y(t)\,dt',
                fontSize: _SignRowUi.hintSize,
                align: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ManualEntryHeader extends StatelessWidget {
  final VoidCallback onToggleGuide;

  const _ManualEntryHeader({required this.onToggleGuide});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          const VolterraSectionHeading('Field by field'),
          const SizedBox(width: 8),
          TextButton.icon(
            onPressed: onToggleGuide,
            icon: const Icon(Icons.help_outline, size: 16),
            label: const Text('Field guide'),
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              textStyle: const TextStyle(fontSize: 12),
              foregroundColor: scheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldGuideCard extends StatelessWidget {
  const _FieldGuideCard();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How fields map to your equation',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
          const SizedBox(height: 8),
          _guideLine(
            scheme,
            '2nd kind',
            r'u(x)=1+\int_0^x u(t)\,dt',
            'LHS: u(x) · F(x): 1 · K: (empty) · y: u(t) · 0 → x',
          ),
          _guideLine(
            scheme,
            'Minus before ∫',
            r'y(t)=1-\int_0^x (t-\tau)\,y(\tau)\,dt',
            'F(x): 1 · sign: − · K: (t−τ) · y: y(τ)',
          ),
          _guideLine(
            scheme,
            '1st kind',
            r'x=\int_0^x (1+x-t)\,u(t)\,dt',
            'F(x): x · K: (x−t) · y: u(t) · 0 → x',
          ),
          _guideLine(
            scheme,
            'Example 5',
            r'u(x)=\frac{3}{2}x-\frac{1}{3}-\int_0^1 (x-t)\,u(t)\,dt',
            'LHS: u(x) · F(x): 3/2 x − ⅓ · K: (x−t) · y: u(t) · upper: 1',
          ),
          _guideLine(
            scheme,
            'Singular K',
            r'\int_0^x \frac{1}{\sqrt{x-t}}\,u(t)\,dt',
            'K: 1/√(x−t) · y: u(t) · or use Full equation',
          ),
        ],
      ),
    );
  }

  Widget _guideLine(
    ColorScheme scheme,
    String tag,
    String equation,
    String fields,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              VolterraTagChip(label: tag),
              const SizedBox(width: 8),
              Expanded(
                child: ReadableMathText(
                  source: equation,
                  fontSize: 12.5,
                  align: TextAlign.center,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            fields,
            style: TextStyle(
              fontSize: 11,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReferenceStructure extends StatelessWidget {
  final ThemeProvider theme;
  final String? activeKind;

  const _ReferenceStructure({required this.theme, this.activeKind});

  @override
  Widget build(BuildContext context) {
    return VolterraAccentCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Reference structure',
            style: VolterraUi.sectionLabel(context),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _ReferenceBox(
                  title: '1st Kind',
                  plain: r'\int_0^x K(x,t)\,y(t)\,dt = f(x)',
                  theme: theme,
                  selected: activeKind == 'first',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ReferenceBox(
                  title: '2nd Kind',
                  plain: r'y(x)=f(x)+\int_0^x K(x,t)\,y(t)\,dt',
                  theme: theme,
                  selected: activeKind == 'second',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReferenceBox extends StatelessWidget {
  final String title;
  final String plain;
  final ThemeProvider theme;
  final bool selected;
  final double mathFontSize;

  const _ReferenceBox({
    required this.title,
    required this.plain,
    required this.theme,
    this.selected = false,
    this.mathFontSize = 13,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 128),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: selected
            ? (VolterraUi.isDark(context)
                ? VolterraUi.tealDark.withValues(alpha: 0.12)
                : VolterraUi.teal.withValues(alpha: 0.08))
            : VolterraUi.fieldFill(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected
              ? (VolterraUi.isDark(context)
                  ? VolterraUi.tealDark
                  : VolterraUi.tealDim)
              : VolterraUi.strokeBorder(context),
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: selected
                  ? (VolterraUi.isDark(context)
                      ? VolterraUi.tealDark
                      : VolterraUi.tealDim)
                  : theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 8),
          ClipRect(
            child: SizedBox(
              height: 62,
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.center,
                child: ReadableMathText(
                  source: plain,
                  fontSize: mathFontSize,
                  align: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KindField extends StatelessWidget {
  final ThemeProvider theme;
  final TextEditingController ctrl;
  final String label;
  final String? tag;
  final String hint;
  final String? mathHintLatex;
  final FocusNode focusNode;
  final bool locked, active;
  final VoidCallback onTap;
  final ValueChanged<String> onChanged;

  const _KindField({
    required this.theme,
    required this.ctrl,
    required this.label,
    this.tag,
    required this.hint,
    this.mathHintLatex,
    required this.focusNode,
    required this.locked,
    required this.active,
    required this.onTap,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final accent =
        VolterraUi.isDark(context) ? VolterraUi.tealDark : VolterraUi.tealDim;
    return AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
      opacity: locked ? 0.42 : 1.0,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: locked ? null : onTap,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: _FieldUi.kindPadding,
            constraints: const BoxConstraints(minHeight: _FieldUi.kindMinHeight),
            decoration: BoxDecoration(
              color: VolterraUi.fieldFill(context),
              borderRadius: BorderRadius.circular(_FieldUi.radius),
              border: Border.all(
                color: active ? accent : VolterraUi.strokeBorder(context),
                width: active ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (active)
                  Container(
                    height: 2,
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                Row(
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: _FieldUi.labelSize,
                        fontWeight: FontWeight.w700,
                        letterSpacing: _FieldUi.letterSpacing,
                        color: active ? accent : theme.secondaryTextColor,
                      ),
                    ),
                    if (tag != null) ...[
                      const SizedBox(width: 6),
                      VolterraTagChip(label: tag!),
                    ],
                  ],
                ),
                _VolterraFieldValue(
                  height: active
                      ? _FieldUi.kindValueSlotActive
                      : _FieldUi.kindValueSlot,
                  theme: theme,
                  controller: ctrl,
                  mathHintLatex: mathHintLatex,
                  hint: hint,
                  enabled: !locked,
                  onChanged: onChanged,
                  focusNode: focusNode,
                  onTap: locked ? null : onTap,
                  mathHintFontSize: _FieldUi.kindHintSize,
                  inputFontSize: _FieldUi.inputSize,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KindSection extends StatelessWidget {
  final ThemeProvider theme;
  final TextEditingController firstCtrl, secondCtrl;
  final String? highlightedKind;
  final FocusNode firstFocus, secondFocus;
  final bool firstLocked, secondLocked;
  final VoidCallback onSelectFirst, onSelectSecond;
  final ValueChanged<String> onFirstChanged, onSecondChanged;

  const _KindSection({
    required this.theme,
    required this.firstCtrl,
    required this.secondCtrl,
    required this.highlightedKind,
    required this.firstFocus,
    required this.secondFocus,
    required this.firstLocked,
    required this.secondLocked,
    required this.onSelectFirst,
    required this.onSelectSecond,
    required this.onFirstChanged,
    required this.onSecondChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _KindField(
              theme: theme,
              ctrl: firstCtrl,
              label: '1ST KIND',
              tag: 'y-term',
              hint: '',
              mathHintLatex: 'u(t), (x-t)·u(t)',
              focusNode: firstFocus,
              locked: firstLocked,
              active: highlightedKind == 'first',
              onTap: onSelectFirst,
              onChanged: onFirstChanged,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _KindField(
              theme: theme,
              ctrl: secondCtrl,
              label: '2ND KIND',
              tag: 'y-term',
              hint: '',
              mathHintLatex: 'u(t), x·u(t)',
              focusNode: secondFocus,
              locked: secondLocked,
              active: highlightedKind == 'second',
              onTap: onSelectSecond,
              onChanged: onSecondChanged,
            ),
          ),
        ],
      ),
    );
  }
}

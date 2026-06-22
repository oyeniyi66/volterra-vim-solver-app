import 'dart:math';

import 'package:flutter/material.dart';

import 'package:google_fonts/google_fonts.dart';

import 'package:provider/provider.dart';

import 'input_screen.dart';

import 'history_screen.dart';

import 'theme_provider.dart';

import 'profile_helper.dart';
import 'settings_helper.dart';

import 'app_router.dart';

import 'theme/volterra_ui.dart';

import 'widgets/app_widgets.dart';



class _FloatingSymbol {

  double x, y, speed, angle, fontSize, opacity;

  String text;

  _FloatingSymbol({

    required this.x,

    required this.y,

    required this.speed,

    required this.angle,

    required this.fontSize,

    required this.opacity,

    required this.text,

  });

}



class _MathBackgroundPainter extends CustomPainter {

  final List<_FloatingSymbol> symbols;

  final Color color;

  _MathBackgroundPainter({required this.symbols, required this.color});



  @override

  void paint(Canvas canvas, Size size) {

    for (final s in symbols) {

      final tp = TextPainter(

        text: TextSpan(

          text: s.text,

          style: TextStyle(

            fontSize: s.fontSize,

            color: color.withValues(alpha: s.opacity),

            fontWeight: FontWeight.w700,

            fontStyle: FontStyle.italic,

          ),

        ),

        textDirection: TextDirection.ltr,

      )..layout();

      canvas.save();

      canvas.translate(s.x, s.y);

      canvas.rotate(s.angle);

      tp.paint(canvas, Offset.zero);

      canvas.restore();

    }

  }



  @override

  bool shouldRepaint(_MathBackgroundPainter old) => false;

}



class WelcomeScreen extends StatefulWidget {

  const WelcomeScreen({super.key});

  @override

  State<WelcomeScreen> createState() => _WelcomeScreenState();

}



class _WelcomeScreenState extends State<WelcomeScreen>

    with TickerProviderStateMixin {

  late final AnimationController _fadeController;

  late final Animation<double> _fadeAnim;

  final List<_FloatingSymbol> _symbols = [];

  // Fixed seed — the background symbol layout should look the same every
  // time the app opens, not reshuffle on each launch.
  final Random _rng = Random(7);



  // Volterra integral equation / VIM notation only — matches what the
  // solver itself produces (see vim_prompts.dart), not generic calculus.
  static const _texts = [
    '∫', 'λ', 'δ', 'ε',
    'K(x,t)', 'y(x)', 'y(t)', 'u(x)', 'u(t)', 'f(x)', 'g(x)',
    'VIM', 'Volterra', 'Picard', 'kernel', 'iterate', 'residual', 'correction',
    'y₀', 'y₁', 'y₂', 'y₃', 'yₙ', 'R_j', 'J_n', 'y_{n+1}',
    '∫₀ˣ', '∫₀¹', '∫₀ˣ K(x,t)y(t)dt', '∫₀ˣ (x−t)y(t)dt',
    '(x−t)', '(x−t)²', '(x−t)ⁿ',
    'dy/dt', 'x²', 'x³', 'x⁴', '√x',
    '1st kind', '2nd kind', 'ans', 'converge',
    'y_{n+1}=f+∫Ky_n', 'λ(x,t)', 'linear', 'nonlinear',
  ];

  double _fontSizeFor(String text) {
    if (text.length <= 2) return 26 + _rng.nextDouble() * 10;
    if (text.length <= 4) return 20 + _rng.nextDouble() * 8;
    if (text.length <= 8) return 16 + _rng.nextDouble() * 6;
    return 11 + _rng.nextDouble() * 4;
  }

  void _initSymbols(Size size) {
    // On the first frame after a cold start/resume, MediaQuery can briefly
    // report a zero/near-zero size before the real viewport is laid out.
    // Computing positions from that collapses every symbol into the
    // top-left corner — and since this only ever ran once, it stayed wrong
    // for the rest of the screen's lifetime. Skip until we see a real size.
    if (size.width < 100 || size.height < 100) return;
    if (_symbols.isNotEmpty) return;

    const cols = 6;
    const rows = 11;
    final cellW = size.width / cols;
    final cellH = size.height / rows;

    // The content column (hero → chips) sits *centered* in its available
    // space, so there's real slack above the hero and below the chips —
    // that slack was wrongly treated as off-limits before, leaving it
    // empty. Keep clear only the icon row (top), a tight band right around
    // the hero/title/description/chip text (middle), and the button +
    // version footer (bottom) — everything else, including that slack and
    // the space hugging closer to the text, is open.
    final iconRowBottom = size.height * 0.06;
    final heroLeft = size.width * 0.2;
    final heroRight = size.width * 0.8;
    final heroTop = size.height * 0.28;
    final heroBottom = size.height * 0.72;
    final buttonZoneTop = size.height * 0.88;

    var idx = 0;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final cellCx = c * cellW + cellW / 2;
        final cellCy = r * cellH + cellH / 2;
        final inIconRow = cellCy < iconRowBottom;
        final inButtonZone = cellCy > buttonZoneTop;
        final inHeroBand = cellCx > heroLeft &&
            cellCx < heroRight &&
            cellCy > heroTop &&
            cellCy < heroBottom;
        if (!inIconRow && !inButtonZone && !inHeroBand) {
          final text = _texts[idx % _texts.length];
          const margin = 0.16; // breathing room from the cell edge and
          // from the literal screen border alike.
          _symbols.add(_FloatingSymbol(
            x: c * cellW +
                cellW * margin +
                _rng.nextDouble() * cellW * (1 - margin * 2),
            y: r * cellH +
                cellH * margin +
                _rng.nextDouble() * cellH * (1 - margin * 2),
            speed: 0.1 + _rng.nextDouble() * 0.2,
            angle: (_rng.nextDouble() * 20 - 10) * pi / 180,
            fontSize: _fontSizeFor(text),
            opacity: 0.06 + _rng.nextDouble() * 0.08,
            text: text,
          ));
        }
        idx++;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _fadeController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override

  Widget build(BuildContext context) {

    final theme = context.watch<ThemeProvider>();

    final scheme = Theme.of(context).colorScheme;

    final size = MediaQuery.of(context).size;

    _initSymbols(size);



    final isDark = theme.isDarkMode;

    final titleStyle = GoogleFonts.playfairDisplay(
      fontSize: isDark ? 30 : 32,
      fontWeight: FontWeight.w600,
      color: scheme.onSurface,
      height: 1.0,
    );

    return Scaffold(

      body: VolterraScreenBackdrop(

        child: Stack(

          children: [

            Positioned.fill(

              child: CustomPaint(

                painter: _MathBackgroundPainter(

                  symbols: _symbols,

                  color: theme.primaryTextColor,

                ),

              ),

            ),

            SafeArea(

              child: Column(

                children: [

                  Padding(

                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),

                    child: Row(

                      mainAxisAlignment: MainAxisAlignment.end,

                      children: [

                        const ProfileIconButton(),

                        const SizedBox(width: 8),

                        const SettingsIconButton(),

                      ],

                    ),

                  ),

                  Expanded(

                    child: FadeTransition(

                      opacity: _fadeAnim,

                      child: Center(

                        child: SingleChildScrollView(

                          padding: const EdgeInsets.symmetric(horizontal: 28),

                          child: Column(

                            mainAxisSize: MainAxisSize.min,

                            children: [
                              const _WelcomeHero(),
                              const SizedBox(height: 28),
                              Text(
                                'Volterra VIM Solver',
                                textAlign: TextAlign.center,
                                style: titleStyle,
                              ),
                              Text(
                                'VARIATIONAL ITERATION METHOD',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: isDark
                                      ? VolterraUi.tealDark
                                      : VolterraUi.tealDim,
                                  letterSpacing: 2.4,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'Solve linear and non-linear Volterra\n'
                                'integral equations with elegant\n'
                                'step-by-step solutions.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  height: 1.5,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 22),
                              const _WelcomeFeatureChips(),
                            ],

                          ),

                        ),

                      ),

                    ),

                  ),

                  Padding(

                    padding: const EdgeInsets.fromLTRB(28, 4, 28, 6),

                    child: VolterraPrimaryButton(

                      label: 'Get Started',

                      icon: Icons.play_arrow_rounded,

                      expanded: true,

                      onPressed: () => Navigator.push(

                        context,

                        AppRouter.slideRoute(const InputScreen()),

                      ),

                    ),

                  ),

                  Text(

                    'VERSION 1.0 · VOLTERRA',

                    style: TextStyle(

                      fontSize: 10,

                      letterSpacing: 1.3,

                      fontWeight: FontWeight.w600,

                      color: scheme.onSurfaceVariant.withValues(alpha: 0.6),

                    ),

                  ),

                  const SizedBox(height: 12),

                ],

              ),

            ),

          ],

        ),

      ),

    );

  }

}



/// Circular ∫ hero with rings — same layout in light and dark mode.
class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero();

  @override
  Widget build(BuildContext context) {
    final dark = VolterraUi.isDark(context);
    final ringColor = dark ? VolterraUi.tealDark : VolterraUi.tealDim;
    return SizedBox(
      width: 168,
      height: 168,
      child: Stack(
        alignment: Alignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 112 + i * 24.0,
              height: 112 + i * 24.0,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: ringColor.withValues(alpha: 0.38 - i * 0.08),
                  width: 1.2,
                ),
              ),
            ),
          const BouncingIntegralLogo(size: 108, symbolSize: 50),
        ],
      ),
    );
  }
}

/// VIM + OCR row, History centered below (both themes).
class _WelcomeFeatureChips extends StatelessWidget {
  const _WelcomeFeatureChips();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _FeatureChip(
                icon: Icons.grid_view_rounded,
                label: 'VIM Solver',
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: _FeatureChip(
                icon: Icons.qr_code_scanner_rounded,
                label: 'OCR Input',
              ),
            ),
          ],
        ),
        SizedBox(height: 10),
        _FeatureChip(
          icon: Icons.history_rounded,
          label: 'History',
          onTap: true,
        ),
      ],
    );
  }
}



class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool onTap;

  const _FeatureChip({
    required this.icon,
    required this.label,
    this.onTap = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = VolterraUi.isDark(context);
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: dark ? scheme.surfaceContainerLow : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: VolterraUi.strokeBorder(context), width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 15,
            color: dark ? VolterraUi.tealDark : VolterraUi.tealDim,
          ),

          const SizedBox(width: 5),

          Flexible(

            child: Text(

              label,

              overflow: TextOverflow.ellipsis,

              style: TextStyle(

                fontSize: 11,

                fontWeight: FontWeight.w600,

                color: scheme.onSurfaceVariant,

              ),

            ),

          ),

        ],
      ),
    );

    if (!onTap) return chip;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        AppRouter.fadeRoute(const HistoryScreen()),
      ),
      child: chip,
    );
  }
}



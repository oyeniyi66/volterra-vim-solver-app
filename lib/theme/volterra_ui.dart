import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Visual design tokens matching the app mockups (UI only).
abstract final class VolterraUi {
  static const bgDeep = Color(0xFF0B0E14);
  static const bgElevated = Color(0xFF121820);
  static const card = Color(0xFF1A2030);
  static const cardInner = Color(0xFF111820);
  /// Dark-mode accents (original app look).
  static const tealDark = Color(0xFF4FD1C5);
  static const purpleDark = Color(0xFF7F9CF5);

  /// Light-mode accents (mockups).
  static const teal = Color(0xFF14B8A6);
  static const tealBright = Color(0xFF2DD4BF);
  static const tealDim = Color(0xFF0D9488);
  static const purple = Color(0xFF6366F1);
  static const purpleSoft = Color(0xFF818CF8);

  /// Crisp borders on white backgrounds (inputs, buttons, cards).
  static const lightStroke = Color(0xFF0F172A);
  static const coral = Color(0xFFE879A6);
  static const border = Color(0xFF2A3344);

  /// Light-mode UI (mockup): pale teal → lavender gradients.
  static const lightGradStart = Color(0xFFCCFBF1);
  static const lightGradEnd = Color(0xFFE9D5FF);
  static const lightGradMid = Color(0xFFDDD6FE);
  static const lightBtnText = Color(0xFF134E4A);
  static const lightMintFill = Color(0xFFD1FAE5);

  static LinearGradient get lightButtonGradient => const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [lightGradStart, lightGradEnd],
      );

  static LinearGradient get lightHeroGradient => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [tealBright, purpleSoft],
      );

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color strokeBorder(BuildContext context) =>
      isDark(context) ? border.withValues(alpha: 0.9) : lightStroke;

  static Color fieldFill(BuildContext context) =>
      isDark(context)
          ? Theme.of(context).colorScheme.surfaceContainerLow
          : Colors.white;

  static TextStyle sectionLabel(BuildContext context) => TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.25,
        color: isDark(context) ? tealDark : tealDim,
      );

  static TextStyle screenTitle(BuildContext context) =>
      GoogleFonts.playfairDisplay(
        fontSize: 26,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
        height: 1.15,
      );

  static BoxDecoration cardDecoration(
    BuildContext context, {
    Color? fill,
    Color? borderColor,
    double radius = 16,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final dark = isDark(context);
    return BoxDecoration(
      color: fill ?? (dark ? scheme.surfaceContainerLow : Colors.white),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? (dark ? border.withValues(alpha: 0.85) : lightStroke),
        width: 1,
      ),
      boxShadow: dark
          ? [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ]
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
    );
  }

  static Widget topAccentLine({double height = 2.5}) => Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          gradient: LinearGradient(
            colors: [
              teal.withValues(alpha: 0.9),
              teal.withValues(alpha: 0.15),
              Colors.transparent,
            ],
          ),
        ),
      );
}

/// Full-screen gradient backdrop used behind scrollable content.
class VolterraScreenBackdrop extends StatelessWidget {
  final Widget child;
  final bool? isDarkMode;

  const VolterraScreenBackdrop({super.key, required this.child, this.isDarkMode});

  @override
  Widget build(BuildContext context) {
    final isDark =
        isDarkMode ?? Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [VolterraUi.bgDeep, Color(0xFF0E1219), VolterraUi.bgDeep],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFFFFF),
                  Color(0xFFF8FAFC),
                  Color(0xFFF0F9FF),
                  Color(0xFFF5F3FF),
                ],
                stops: [0.0, 0.35, 0.7, 1.0],
              ),
      ),
      child: child,
    );
  }
}

/// Card shell with optional teal top accent — wraps existing child unchanged.
class VolterraAccentCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool topAccent;
  final double radius;

  const VolterraAccentCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.topAccent = true,
    this.radius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        decoration: VolterraUi.cardDecoration(
          context,
          fill: scheme.surfaceContainerLow,
          radius: radius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (topAccent) VolterraUi.topAccentLine(),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// Slow-bouncing ∫ logo with glow shadow (welcome & countdown).
class BouncingIntegralLogo extends StatefulWidget {
  final double size;
  final double symbolSize;

  const BouncingIntegralLogo({
    super.key,
    this.size = 108,
    this.symbolSize = 52,
  });

  @override
  State<BouncingIntegralLogo> createState() => _BouncingIntegralLogoState();
}

class _BouncingIntegralLogoState extends State<BouncingIntegralLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce;

  @override
  void initState() {
    super.initState();
    _bounce = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _bounce,
      builder: (context, child) {
        final t = _bounce.value;
        final dy = sin(t * pi) * -10;
        final shadowBlur = 24 + sin(t * pi) * 16;
        final shadowY = 10 + sin(t * pi) * 6;
        return Transform.translate(
          offset: Offset(0, dy),
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [VolterraUi.teal, Color(0xFF7C9CF5)],
              ),
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.45),
                  blurRadius: shadowBlur,
                  spreadRadius: 1,
                  offset: Offset(0, shadowY),
                ),
              ],
            ),
            child: Center(
              child: Text(
                '∫',
                style: TextStyle(
                  fontSize: widget.symbolSize,
                  color: VolterraUi.bgDeep,
                  fontWeight: FontWeight.w400,
                  height: 1,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Uppercase section heading (REFERENCE STRUCTURE, SCAN EQUATION, …).
class VolterraSectionHeading extends StatelessWidget {
  final String text;

  const VolterraSectionHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: VolterraUi.sectionLabel(context),
    );
  }
}

/// Small label chip on design fields (e.g. rhs, y-term).
class VolterraTagChip extends StatelessWidget {
  final String label;

  const VolterraTagChip({required this.label, super.key});

  @override
  Widget build(BuildContext context) {
    final accent = VolterraUi.isDark(context) ? VolterraUi.tealDark : VolterraUi.tealDim;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
          color: accent,
        ),
      ),
    );
  }
}

/// Circular icon button for app bars (back / settings).
class VolterraCircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  const VolterraCircleIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: VolterraUi.strokeBorder(context)),
        minimumSize: const Size(40, 40),
        shape: const CircleBorder(),
      ),
      icon: Icon(icon, size: 20),
    );
  }
}

/// Countdown loader: 4 evenly spaced colored arcs chasing around the bouncing ∫.
class VolterraComputingOrb extends StatefulWidget {
  final double size;

  const VolterraComputingOrb({super.key, this.size = 156});

  @override
  State<VolterraComputingOrb> createState() => _VolterraComputingOrbState();
}

class _VolterraComputingOrbState extends State<VolterraComputingOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final logoSize = widget.size * 0.72;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _spin,
            builder: (_, __) => CustomPaint(
              size: Size.square(widget.size),
              painter: _QuadrupleChaseArcPainter(
                rotation: _spin.value * 2 * pi,
                isDark: isDark,
              ),
            ),
          ),
          BouncingIntegralLogo(
            size: logoSize,
            symbolSize: logoSize * 0.46,
          ),
        ],
      ),
    );
  }
}

class _QuadrupleChaseArcPainter extends CustomPainter {
  final double rotation;
  final bool isDark;

  _QuadrupleChaseArcPainter({required this.rotation, required this.isDark});

  static const _arcCount = 4;
  /// Arc length (+40% vs base); gap between arcs stays > 0 (no touch/overlap).
  static const _sweep = pi / _arcCount * 0.812;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.46;
    final colors = isDark
        ? [
            VolterraUi.tealDark,
            VolterraUi.purpleDark,
            const Color(0xFF60A5FA),
            VolterraUi.coral,
          ]
        : [
            VolterraUi.tealBright,
            VolterraUi.purple,
            const Color(0xFF3B82F6),
            const Color(0xFFF472B6),
          ];

    for (var i = 0; i < _arcCount; i++) {
      final paint = Paint()
        ..color = colors[i]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.25
        ..strokeCap = StrokeCap.round;
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawArc(
        rect,
        rotation + i * (2 * pi / _arcCount),
        _sweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_QuadrupleChaseArcPainter old) =>
      old.rotation != rotation;
}

/// Welcome hero: pill / keyhole shape overlapping the title (light mockup).
class WelcomePillHero extends StatefulWidget {
  const WelcomePillHero({super.key});

  @override
  State<WelcomePillHero> createState() => _WelcomePillHeroState();
}

class _WelcomePillHeroState extends State<WelcomePillHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce;

  @override
  void initState() {
    super.initState();
    _bounce = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _bounce,
      builder: (context, _) {
        final dy = sin(_bounce.value * pi) * -8;
        return Transform.translate(
          offset: Offset(0, dy),
          child: Container(
            width: 88,
            height: 118,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(44),
              gradient: VolterraUi.lightHeroGradient,
              boxShadow: [
                BoxShadow(
                  color: VolterraUi.teal.withValues(alpha: 0.35),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                SizedBox(height: 22),
                Text(
                  '∫',
                  style: TextStyle(
                    fontSize: 44,
                    color: Colors.white,
                    height: 1,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

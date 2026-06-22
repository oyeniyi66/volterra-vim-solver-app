import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import '../theme/volterra_ui.dart';
import '../volterra_notation.dart';
import 'readable_math_text.dart';

/// Full photo preview — entire image visible, no crop/zoom (input & preview screens).
class ScannedImagePreview extends StatelessWidget {
  final File imageFile;
  final double height;
  final BorderRadius borderRadius;

  const ScannedImagePreview({
    super.key,
    required this.imageFile,
    this.height = 200,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: borderRadius,
      child: Container(
        width: double.infinity,
        height: height,
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        alignment: Alignment.center,
        child: Image.file(
          imageFile,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          width: double.infinity,
          height: double.infinity,
          alignment: Alignment.center,
        ),
      ),
    );
  }
}

/// Branded app bar used across screens.
class VolterraAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final bool showBack;
  final List<Widget>? actions;

  const VolterraAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.showBack = true,
    this.actions,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppBar(
      title: subtitle != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            )
          : Text(title),
      automaticallyImplyLeading: false,
      leading: showBack
          ? VolterraCircleIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Back',
              onPressed: () => Navigator.maybePop(context),
            )
          : null,
      actions: [
        ...?actions,
        const SizedBox(width: 4),
      ],
      backgroundColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
    );
  }
}

/// Soft glass-style bordered card.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? accentColor;
  final bool elevated;
  final double borderRadius;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.accentColor,
    this.elevated = true,
    this.borderRadius = 16,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = accentColor ?? scheme.primary;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: double.infinity,
        decoration: VolterraUi.cardDecoration(
          context,
          fill: isDark ? scheme.surfaceContainerLow : Colors.white,
          borderColor: isDark
              ? accent.withValues(alpha: 0.25)
              : VolterraUi.lightStroke,
          radius: borderRadius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            VolterraUi.topAccentLine(height: 2),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// Elevated surface card with optional title.
class VolterraCard extends StatelessWidget {
  final String? title;
  final String? subtitle;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const VolterraCard({
    super.key,
    this.title,
    this.subtitle,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Text(
              title!,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

BoxDecoration _primaryButtonDecoration(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  if (isDark) {
    final scheme = Theme.of(context).colorScheme;
    return BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      gradient: LinearGradient(
        colors: [
          scheme.primary.withValues(alpha: 0.22),
          scheme.surfaceContainerHighest.withValues(alpha: 0.9),
        ],
      ),
      border: Border.all(color: scheme.primary.withValues(alpha: 0.75), width: 1.2),
      boxShadow: [
        BoxShadow(
          color: scheme.primary.withValues(alpha: 0.18),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
  return BoxDecoration(
    borderRadius: BorderRadius.circular(28),
    gradient: VolterraUi.lightButtonGradient,
    border: Border.all(color: VolterraUi.lightStroke, width: 1),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.06),
        blurRadius: 8,
        offset: const Offset(0, 3),
      ),
    ],
  );
}

Color _primaryButtonForeground(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? Theme.of(context).colorScheme.onSurface
      : VolterraUi.lightBtnText;
}

Color _primaryButtonIconColor(BuildContext context) {
  return Theme.of(context).brightness == Brightness.dark
      ? _primaryButtonForeground(context)
      : VolterraUi.tealDim;
}

BoxDecoration _secondaryButtonDecoration(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    borderRadius: BorderRadius.circular(28),
    color: isDark
        ? scheme.surfaceContainerHighest.withValues(alpha: 0.55)
        : const Color(0xFFF1F5F9),
    border: Border.all(
      color: isDark
          ? scheme.outline.withValues(alpha: 0.65)
          : VolterraUi.lightStroke,
      width: 1,
    ),
  );
}

/// Tap-scale wrapper for subtle press feedback.
class _ScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;

  const _ScaleTap({required this.child, this.onPressed});

  @override
  State<_ScaleTap> createState() => _ScaleTapState();
}

class _ScaleTapState extends State<_ScaleTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.onPressed == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onPressed == null
          ? null
          : (_) {
              setState(() => _pressed = false);
              widget.onPressed?.call();
            },
      onTapCancel: widget.onPressed == null
          ? null
          : () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Primary CTA — compact width by default.
class VolterraPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expanded;

  const VolterraPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = _primaryButtonForeground(context);
    final btn = Container(
      padding: EdgeInsets.symmetric(
        horizontal: expanded ? 24 : 22,
        vertical: expanded ? 14 : 12,
      ),
      decoration: _primaryButtonDecoration(context),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: expanded ? 20 : 18, color: _primaryButtonIconColor(context)),
            const SizedBox(width: 10),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: expanded ? 16 : 15,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );

    final wrapped = _ScaleTap(onPressed: onPressed, child: btn);
    if (expanded) return SizedBox(width: double.infinity, child: wrapped);
    return wrapped;
  }
}

/// Compact teal-outlined scan control (input screen mockup).
class VolterraScanPhotoButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const VolterraScanPhotoButton({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final dark = VolterraUi.isDark(context);
    return _ScaleTap(
      onPressed: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: dark ? VolterraUi.tealDark : VolterraUi.lightStroke,
            width: 1,
          ),
          color: dark
              ? VolterraUi.tealDark.withValues(alpha: 0.08)
              : Colors.white,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.qr_code_scanner_rounded,
              size: 18,
              color: dark ? VolterraUi.tealDark : VolterraUi.tealDim,
            ),
            const SizedBox(width: 8),
            Text(
              'Scan Photo',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: dark ? VolterraUi.tealDark : VolterraUi.tealDim,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width outlined CTA (e.g. “+ New Problem” on results mockup).
class VolterraCompactOutlineButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool expanded;

  const VolterraCompactOutlineButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.expanded = true,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = VolterraUi.isDark(context);
    final btn = Container(
      width: expanded ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: dark ? scheme.surfaceContainerLow : Colors.white,
        border: Border.all(
          color: dark
              ? scheme.outline.withValues(alpha: 0.65)
              : VolterraUi.lightStroke,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: VolterraUi.tealDim),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: VolterraUi.tealDim,
            ),
          ),
        ],
      ),
    );
    return _ScaleTap(onPressed: onPressed, child: btn);
  }
}

class VolterraSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expanded;

  const VolterraSecondaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final btn = Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: _secondaryButtonDecoration(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: scheme.onSurfaceVariant),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
            ),
          ),
        ],
      ),
    );
    final wrapped = _ScaleTap(onPressed: onPressed, child: btn);
    if (expanded) return SizedBox(width: double.infinity, child: wrapped);
    return wrapped;
  }
}

/// Row of compact buttons — centered by default, or start-aligned.
class SmartActionBar extends StatelessWidget {
  final List<Widget> children;
  final double spacing;
  final bool alignStart;

  const SmartActionBar({
    super.key,
    required this.children,
    this.spacing = 10,
    this.alignStart = false,
  });

  @override
  Widget build(BuildContext context) {
    final wrap = Wrap(
      alignment: alignStart ? WrapAlignment.start : WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: spacing,
      runSpacing: spacing,
      children: children,
    );
    if (alignStart) {
      return Align(alignment: Alignment.centerLeft, child: wrap);
    }
    return Center(child: wrap);
  }
}

class EquationKindChip extends StatelessWidget {
  final bool isFirstKind;

  const EquationKindChip({super.key, required this.isFirstKind});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = isFirstKind ? scheme.primary : scheme.secondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        isFirstKind ? '1st Kind' : '2nd Kind',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: color,
        ),
      ),
    );
  }
}

class LatexDisplay extends StatelessWidget {
  final String latex;
  final double fontSize;
  final TextAlign align;
  final bool fitToWidth;
  final bool scrollOnOverflow;
  final VolterraNotation? notation;
  final String? sectionKey;

  const LatexDisplay({
    super.key,
    required this.latex,
    this.fontSize = 18,
    this.align = TextAlign.left,
    this.fitToWidth = false,
    this.scrollOnOverflow = true,
    this.notation,
    this.sectionKey,
  });

  @override
  Widget build(BuildContext context) {
    final child = ReadableMathText(
      source: latex,
      fontSize: fontSize,
      align: align,
      mathStyle: MathStyle.display,
    );
    if (!fitToWidth) {
      if (!scrollOnOverflow) return child;
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: child,
      );
    }
    return SizedBox(
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: align == TextAlign.center
            ? Alignment.center
            : Alignment.centerLeft,
        child: child,
      ),
    );
  }
}

/// Small readable math for field placeholders and guides.
class InlineMathHint extends StatelessWidget {
  final String latex;
  final double fontSize;
  final double opacity;
  final AlignmentGeometry alignment;

  const InlineMathHint({
    super.key,
    required this.latex,
    this.fontSize = 15,
    this.opacity = 0.62,
    this.alignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Opacity(
      opacity: opacity,
      child: Align(
        alignment: alignment,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: ReadableMathText(
            source: latex,
            fontSize: fontSize,
            color: color,
            isFieldHint: true,
          ),
        ),
      ),
    );
  }
}

/// Scales equation text down so it stays inside a fixed preview box.
class AutoFitLatexDisplay extends StatelessWidget {
  final String latex;
  final double maxFontSize;
  final TextAlign align;
  final VolterraNotation? notation;

  const AutoFitLatexDisplay({
    super.key,
    required this.latex,
    this.maxFontSize = 26,
    this.align = TextAlign.center,
    this.notation,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final display = LatexDisplay(
          latex: latex,
          fontSize: maxFontSize,
          align: align,
          scrollOnOverflow: false,
          notation: notation,
        );
        if (!w.isFinite || w <= 0) return display;
        final boxH = h.isFinite && h > 0 ? h : 160.0;
        return ClipRect(
          child: SizedBox(
            width: w,
            height: boxH,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: align == TextAlign.center
                  ? Alignment.center
                  : Alignment.centerLeft,
              child: display,
            ),
          ),
        );
      },
    );
  }
}

/// Solid horizontal rule between solution steps (edge-to-edge in the board).
class StepDividerLine extends StatelessWidget {
  /// Fixed width in horizontal scroll areas; use [spanWidth] for full-bleed boards.
  final double? width;

  const StepDividerLine({super.key, this.width});

  static const _verticalPad = 4.0;
  static const _lineHeight = 1.0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark
        ? Colors.white.withValues(alpha: 0.52)
        : scheme.outline.withValues(alpha: 0.42);

    final line = ColoredBox(color: color, child: const SizedBox(height: _lineHeight));

    if (width != null && width! > 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: _verticalPad),
        child: SizedBox(width: width, child: line),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: _verticalPad),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          if (!w.isFinite || w <= 0) {
            return const SizedBox(height: _lineHeight);
          }
          return SizedBox(width: w, child: line);
        },
      ),
    );
  }

}

class StatusBanner extends StatelessWidget {
  final String message;
  final StatusBannerType type;

  const StatusBanner({
    super.key,
    required this.message,
    this.type = StatusBannerType.info,
  });

  factory StatusBanner.success(String msg) =>
      StatusBanner(message: msg, type: StatusBannerType.success);
  factory StatusBanner.error(String msg) =>
      StatusBanner(message: msg, type: StatusBannerType.error);
  factory StatusBanner.info(String msg) =>
      StatusBanner(message: msg, type: StatusBannerType.info);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg, icon) = switch (type) {
      StatusBannerType.success => (
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer,
          Icons.check_circle_outline,
        ),
      StatusBannerType.error => (
          scheme.errorContainer,
          scheme.onErrorContainer,
          Icons.error_outline,
        ),
      StatusBannerType.info => (
          scheme.primaryContainer,
          scheme.onPrimaryContainer,
          Icons.info_outline,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: fg, height: 1.45, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

enum StatusBannerType { success, error, info }

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 48,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  height: 1.5,
                  fontSize: 13,
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'countdown_screen.dart';
import 'widgets/readable_math_text.dart';

import 'equation_utils.dart';

import 'settings_helper.dart';

import 'app_router.dart';

import 'theme/volterra_ui.dart';

import 'widgets/app_widgets.dart';



class PreviewScreen extends StatelessWidget {

  final String fx;
  final String kernel;
  final String yTermSecondKind;
  final String yTermFirstKind;
  final String lowerLimit;
  final String upperLimit;
  final String integrationVar;
  final String lhs;
  final String rawEquation;

  final int iterationCount;

  final File? snappedImage;

  final String? kindHint;
  final String integralSign;

  const PreviewScreen({
    super.key,
    this.fx = '',
    this.kernel = '',
    this.yTermSecondKind = '',
    this.yTermFirstKind = '',
    this.lowerLimit = '0',
    this.upperLimit = 'x',
    this.integrationVar = 't',
    this.lhs = '',
    this.rawEquation = '',
    this.iterationCount = EquationInput.defaultIterations,
    this.snappedImage,
    this.kindHint,
    this.integralSign = '+',
  });

  EquationInput get _input {
    if (rawEquation.trim().isNotEmpty) {
      return EquationInput.fromRaw(
        rawEquation,
        iterationCount: iterationCount,
      );
    }
    return EquationInput(
      fx: fx,
      kernel: kernel,
      yTermFirstKind: yTermFirstKind,
      yTermSecondKind: yTermSecondKind,
      unknownLhsOverride: lhs,
      lowerLimit: lowerLimit,
      upperLimit: upperLimit,
      integrationVar: integrationVar,
      iterationCount: iterationCount,
      kindHint: kindHint,
      integralSign: integralSign,
    );
  }



  @override

  Widget build(BuildContext context) {

    final input = _input;

    final scheme = Theme.of(context).colorScheme;

    final equationSource = input.usesRawEquation
        ? input.normalizedRawEquation
        : input.buildBackend();

    final isFirst = input.isFirstKind;
    final dark = VolterraUi.isDark(context);

    return Scaffold(

      appBar: const VolterraAppBar(

        title: 'Preview',

        actions: [SettingsIconButton()],

      ),

      body: VolterraScreenBackdrop(

        child: Column(

          children: [

            Expanded(

              child: SingleChildScrollView(

                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),

                child: Column(

                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [

                    if (snappedImage != null) ...[

                      VolterraCard(

                        title: 'Scanned image',

                        child: ScannedImagePreview(

                          imageFile: snappedImage!,

                          height: 220,

                        ),

                      ),

                      const SizedBox(height: 16),

                    ],

                    VolterraCard(

                      title: 'YOUR EQUATION',

                      child: Column(

                        crossAxisAlignment: CrossAxisAlignment.start,

                        children: [

                          Row(

                            children: [

                              EquationKindChip(isFirstKind: isFirst),

                              const SizedBox(width: 8),

                              VolterraTagChip(
                                label: '${input.effectiveIterations} iter',
                              ),

                              const SizedBox(width: 10),

                              VolterraTagChip(
                                label:
                                    '${LatexUtils.equationToReadable('∫_${input.effectiveLower}^${input.effectiveUpper}')} d${input.effectiveVar}',
                              ),

                            ],

                          ),

                          const SizedBox(height: 18),

                          Container(
                            width: double.infinity,
                            constraints: const BoxConstraints(
                              minHeight: 132,
                              maxHeight: 220,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            clipBehavior: Clip.hardEdge,
                            decoration: BoxDecoration(
                              color: dark
                                  ? VolterraUi.cardInner
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: VolterraUi.strokeBorder(context),
                                width: 1,
                              ),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: ReadableMathText(
                                source: equationSource,
                                fontSize: 18,
                                align: TextAlign.center,
                              ),
                            ),
                          ),

                        ],

                      ),

                    ),

                    const SizedBox(height: 12),

                    Container(

                      width: double.infinity,

                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),

                      decoration: BoxDecoration(
                        color: dark
                            ? VolterraUi.purpleDark.withValues(alpha: 0.12)
                            : VolterraUi.purple.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: dark
                              ? VolterraUi.purpleDark.withValues(alpha: 0.35)
                              : VolterraUi.strokeBorder(context),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 20,
                            color: dark ? VolterraUi.purpleDark : VolterraUi.purple,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              EquationInput.previewIterationsNote(
                                input.effectiveIterations,
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: dark
                                    ? scheme.onSurfaceVariant
                                    : VolterraUi.purple.withValues(alpha: 0.9),
                                height: 1.45,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),

                    ),

                  ],

                ),

              ),

            ),

            SafeArea(

              top: false,

              child: Padding(

                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),

                child: Row(

                  children: [

                    Expanded(

                      flex: 2,

                      child: VolterraSecondaryButton(

                        label: 'Edit',

                        icon: Icons.edit_outlined,

                        expanded: true,

                        onPressed: () => Navigator.pop(context),

                      ),

                    ),

                    const SizedBox(width: 12),

                    Expanded(

                      flex: 3,

                      child: VolterraPrimaryButton(

                        label: 'Solve',

                        icon: Icons.play_arrow_rounded,

                        expanded: true,

                        onPressed: () {

                          final err = input.validate();

                          if (err != null) {

                            ScaffoldMessenger.of(context).showSnackBar(

                              SnackBar(content: Text(err)),

                            );

                            return;

                          }

                          final solveInput = input.forSolve();

                          Navigator.push(

                            context,

                            AppRouter.slideRoute(

                              CountdownScreen(

                                question: solveInput.buildBackend(),

                                isFirstKind: solveInput.isFirstKind,

                                equationInput: solveInput,

                              ),

                            ),

                          );

                        },

                      ),

                    ),

                  ],

                ),

              ),

            ),

          ],

        ),

      ),

    );

  }

}



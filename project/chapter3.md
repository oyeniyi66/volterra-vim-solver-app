# CHAPTER THREE: SYSTEM DESIGN AND IMPLEMENTATION (FLUTTER APP)

## Introduction

This chapter presents the system design and implementation of the Volterra VIM Solver as a cross-platform Flutter application. While Chapter Two established the mathematical basis of the Variational Iteration Method (VIM), this chapter explains how that methodology is translated into software architecture, prompt-driven iterative solving, robust parsing, user interface flow, and production-oriented testing.

The implementation is intentionally structured so that mathematical correctness and software usability reinforce one another. The application is not a general computer algebra system (CAS), and it does not run symbolic VIM algebra locally with a bespoke algebra engine. Instead, it orchestrates phased VIM reasoning through controlled API calls, validates and repairs intermediate outputs, and renders student-readable mathematics through a strict pipeline. This design choice is central to the architecture: the app acts as a mathematically constrained orchestration and presentation layer over a model-assisted reasoning backend.

The chapter has six objectives. First, it presents the high-level architecture and component interactions. Second, it explains dependency injection and application startup behaviour. Third, it documents each major implementation file, covering purpose, operation, and role in the VIM workflow. Fourth, it maps the full user workflow from input to history recall. Fifth, it analyses error handling, retries, and solution quality control, including the configured retry bounds. Sixth, it presents the testing strategy and current quality baseline.

## Design Requirements and Engineering Principles

The software implementation was guided by five practical requirements:

1. **Cross-platform delivery:** one codebase for Android, iOS, desktop, and web-style Flutter targets.
2. **Mathematical traceability:** each iterate should be visible as a named section (e.g., $y_0$, $y_1$, $\ldots$, ans), with pedagogical labels.
3. **Equation flexibility:** support free-form equations and field-by-field structured entry, including OCR-assisted extraction.
4. **Solver robustness:** detect malformed model responses and recover with targeted retries.
5. **Readable output:** display mathematics in student-friendly notation rather than exposing raw response syntax.

From these requirements, the following engineering principles were adopted:

- **Separation of concerns:** UI screens, solver orchestration, parsing/normalisation, prompt logic, and theming are separated into dedicated files.
- **Deterministic orchestration:** the app enforces section-level sequencing and validates section integrity before proceeding.
- **Dependency injection via Provider:** services and solver dependencies are centrally configured in application startup.
- **Defensive post-processing:** model outputs pass through quality checks, notation alignment, and parser-based reconstruction before rendering.
- **User transparency:** every major stage has clear UI progression (input, preview, computing, results, history).

## System Architecture Overview

### Architectural Style

The implemented system follows a layered architecture with pragmatic service orchestration:

1. **Presentation layer:** Flutter screens and reusable widgets handle data entry, progress, output visualisation, and navigation.
2. **Application/service layer:** solver orchestration, prompt generation, retry logic, API clients, and background processing.
3. **Domain/math-processing layer:** equation parsing, notation mapping, quality heuristics, section parsing, and maths sanitisation.
4. **Persistence/configuration layer:** local history storage and runtime model configuration.

The architecture is not an over-generalised enterprise pattern; it is focused on clarity and thesis-level reproducibility. The key technical flow is:

$$
\texttt{UI} \rightarrow \texttt{EquationInput} \rightarrow \texttt{VolterraSolver} \rightarrow \texttt{IterationSolver} \rightarrow \texttt{OpenAIService}
$$

followed by:

$$
\texttt{OpenAI raw sections} \rightarrow \texttt{SolutionQuality / SolutionMath / SolutionParser} \rightarrow \texttt{ResultScreen}
$$

### Architecture Figure Placeholder

**Figure: System Architecture of the Volterra VIM Solver**

*Suggested final diagram content:*

- **Top layer (UI):** `WelcomeScreen`, `InputScreen`, `PreviewScreen`, `CountdownScreen`, `ResultScreen`, `HistoryScreen`
- **Dependency Injection:** `MultiProvider` in `main.dart` injecting `ThemeProvider`, `OpenAIService`, `VolterraSolver`
- **Solver core chain:** `volterra_solver.dart` $\rightarrow$ `iteration_solver.dart` $\rightarrow$ `openai_service.dart`
- **Prompt and parsing modules:** `vim_prompts.dart`, `equation_utils.dart`, `solution_parser.dart`, `solution_quality.dart`, `solution_math.dart`, `solution_worker.dart`
- **Rendering support:** `volterra_notation.dart`, `step_explanation.dart`, `readable_math_text.dart`
- **Persistence/config:** `history_screen.dart` storage helper, `app_config.dart`
- **External API:** OpenAI Chat Completions endpoint (solver and OCR models)

*Caption: High-level architecture of the Flutter-based Volterra VIM solver.*

## Dependency Injection and Application Bootstrap

### Startup Sequence in `main.dart`

Application startup is implemented in `main.dart` with a deterministic initialisation path:

1. Flutter binding is initialised.
2. `ThemeProvider.load()` restores persisted theme mode.
3. A `MultiProvider` tree is built.
4. `MaterialApp` is launched with `WelcomeScreen` as home.

The provider configuration implements both direct and derived dependency patterns:

- `ChangeNotifierProvider<ThemeProvider>` exposes theme state.
- `Provider<OpenAIService>` builds and disposes API service.
- `ProxyProvider<OpenAIService, VolterraSolver>` injects API service into solver orchestration.

The dependency graph is therefore explicit and testable. Solver logic never directly instantiates API clients inside screens; screens consume solver/services via provider context, reducing hidden couplings.

```dart
runApp(
  MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
      Provider(create: (_) => OpenAIService(apiKey: OPENAI_API_KEY)),
      ProxyProvider<OpenAIService, VolterraSolver>(
        update: (_, openAI, __) => VolterraSolver(openAI: openAI),
      ),
    ],
    child: const MyApp(),
  ),
);
```

### Model Configuration in `app_config.dart`

The application separates runtime model names from solving logic. `app_config.dart` defines:

- `openAiSolveModel = 'gpt-4.1'` for phased VIM solving.
- `openAiVisionModel = 'gpt-4o-mini'` for OCR extraction from images.

For thesis reporting and security hygiene, the API key should be described as a *configured API key* and not disclosed.

```dart
final String OPENAI_API_KEY = "<configured API key>";
const String openAiSolveModel = 'gpt-4.1';
const String openAiVisionModel = 'gpt-4o-mini';
```

## Presentation Layer: Screen-by-Screen Design and Implementation

### `welcome_screen.dart`

**Purpose:** Entry screen and navigation anchor.

**How it works:** It renders branded introductory content, animated mathematical background symbols, and direct calls-to-action. It provides two main navigation actions: `Get Started` to input flow and `History` to prior solutions.

**Role in VIM workflow:** It initiates the user journey but does not execute solving. It functions as a gateway into the equation capture stage.

### `input_screen.dart`

**Purpose:** Capture equation data through free-form entry, structured fields, or OCR image extraction.

**How it works:**

- Maintains parallel input modes: a full equation text field and decomposed fields ($f(x)$, kernel, $y$-term, limits, integral variable, LHS override, iteration count).
- Synchronises both directions:
  - `_syncFieldsFromEquation()` parses full equation into structured fields.
  - `_syncEquationFromFields()` assembles full equation from fields.
- Supports OCR via `OpenAIService.imageToStructuredData(file)` and post-normalisation through `EquationParser.normalizeOcrFields(...)`.
- Validates iteration count and equation completeness before transition.
- Routes to `PreviewScreen` with a constructed `EquationInput`.

**Role in VIM workflow:** This file is the boundary where raw user intent becomes a normalised equation object. The quality of this normalisation strongly affects subsequent prompt correctness and iterate consistency.

### `preview_screen.dart`

**Purpose:** Confirm equation interpretation before API solving.

**How it works:**

- Builds an `EquationInput` from either `rawEquation` or structured fields.
- Renders equation with `ReadableMathText`.
- Displays equation kind and requested iteration metadata.
- On solve command, validates and canonicalises input using `input.forSolve()`.
- Navigates to `CountdownScreen` with prepared solver payload.

**Role in VIM workflow:** Acts as a pre-solve integrity gate, reducing malformed requests and preventing accidental solver invocation on ambiguous equations.

### `countdown_screen.dart`

**Purpose:** Handle asynchronous solving lifecycle with progress and error states.

**How it works:**

- Starts dual processes: synthetic progress animation and real solver execution.
- Calls `VolterraSolver.solveInput(...)` (or `solve(...)` fallback).
- Prepares display-ready sections via `SolutionWorker.prepareResultScreen(...)` in background isolate.
- Handles transient failure with retry action and retains explicit user feedback.
- Routes to `ResultScreen` using precomputed prepared solution to reduce perceived latency.

**Role in VIM workflow:** Operational orchestration stage where phased API solving is executed and transformed into render-ready structures.

### `result_screen.dart`

**Purpose:** Present parsed VIM steps, final answer, notes, and sharing actions.

**How it works:**

- Consumes prepared sections generated by `SolutionWorker`.
- Resolves notation context via `VolterraNotation`.
- Supports clipboard export through `buildSolutionClipboardText(...)`.
- Writes successful results to history storage (unless opened from history).
- Uses structured section/step rendering rather than raw response text.

**Role in VIM workflow:** Final pedagogical presentation layer where validated phased output becomes user-facing mathematical explanation.

### `history_screen.dart`

**Purpose:** Persist and retrieve solved equations and their sectioned outputs.

**How it works:**

- Stores entries in `SharedPreferences` under a dedicated key.
- Uses JSON serialisation with recency sorting.
- Enforces deduplication by equation text and caps history size (50 entries).
- Supports single deletion and clear-all flows with confirmation dialogs.
- Reopens prior solution states via navigation to `ResultScreen`.

**Role in VIM workflow:** Post-solve persistence and recall, enabling repeated study of prior VIM derivations.

## Navigation and Transition Control

### `app_router.dart`

**Purpose:** Centralise custom route transitions.

**How it works:** Provides `fadeRoute`, `slideRoute`, and `scaleRoute` wrappers over `PageRouteBuilder` with explicit timing and easing curves.

**Role in VIM workflow:** Supports perceived continuity across the sequential mathematical workflow:

$$
\texttt{Welcome} \rightarrow \texttt{Input} \rightarrow \texttt{Preview} \rightarrow
\texttt{Countdown} \rightarrow \texttt{Result} \rightarrow \texttt{History}
$$

The transitions reinforce stage boundaries without breaking user context.

## Core Solver Chain and Mathematical Orchestration

### Overall Chain

The computational core is intentionally linear and explicit:

$$
\texttt{volterra\_solver.dart} \rightarrow \texttt{iteration\_solver.dart} \rightarrow \texttt{openai\_service.dart}
$$

Each file has a distinct responsibility, and each contributes to VIM reliability in a different way.

### `volterra_solver.dart`

**Purpose:** Top-level solve orchestration and global quality refinement.

**How it works:**

- Converts user payload into a canonical `EquationInput`.
- Builds shared solve context from `VimPrompts.solveContext(input)`.
- Invokes `IterationSolver.solve(...)` for phased section generation.
- Detects missing sections and requests targeted fills ($y_0$, $y_k$, ans).
- Applies global quality refinement loops and ans verification pass.
- Normalises final steps via `SolutionWorker.normalizeSolutionSteps(...)`.

**Role in VIM workflow:** Acts as conductor of the complete VIM lifecycle, ensuring that section order, completeness, and final answer coherence are enforced end-to-end.

### `iteration_solver.dart`

**Purpose:** Execute deterministic phased section-by-section solving.

**How it works:**

- Solves in sequence: `y0`, `y1...yN`, `ans`.
- For each phase, performs local retry attempts using `SolutionQuality.sectionIssues(...)`.
- Uses dynamic correction prompts when section defects are detected.
- Supports targeted section re-solving through `retrySections(...)`.
- Determines heavy phases (compound integrands, fixed limits, squared LHS) to increase token budgets.

**Role in VIM workflow:** Implements strict phased API orchestration so the method follows VIM structure rather than free-form model monologue.

### `openai_service.dart`

**Purpose:** External API client for both OCR and VIM section solving.

**How it works:**

- Sends OCR prompt with image payload to `gpt-4o-mini`.
- Sends phased solving requests to `gpt-4.1`.
- Applies deterministic request settings (`temperature = 0`) for reproducibility.
- Parses raw text into clean line lists with `parseVimResponseInIsolate(...)`.
- Handles HTTP and payload errors with explicit exception messages.

**Role in VIM workflow:** Provides model interaction primitives but does not decide mathematical policy; policy remains in prompt and quality modules.

## Prompt Engineering and VIM Phase Construction

### `vim_prompts.dart`

**Purpose:** Encode shape-aware VIM methodology into reusable prompt templates.

**How it works:**

- Classifies equation shape into six categories: `firstKindLinear`, `firstKindCompound`, `secondKindLinear`, `secondKindCompound`, `secondKindSquaredLhs`, `secondKindCompoundLhs`.
- Builds a locked context containing:
  - equation lock line,
  - method constraints (VIM only),
  - symbol contracts,
  - integration algorithm checklist,
  - output format rules.
- Provides specialised phase prompts: `phasePromptY0`, `phasePromptIteration`, `phasePromptAns`, `phasePromptVerify`.
- Produces correction blocks for retries when output violates constraints.

**Role in VIM workflow:** This is the formal method-specification layer. It translates textbook VIM requirements into machine-readable constraints for each phase.

### Phased API Strategy Instead of Local CAS

The implementation deliberately avoids embedding a full symbolic CAS in Flutter. Rather than symbolic differentiation/integration engines locally, it applies controlled model-assisted phases:

1. Build equation-specific VIM context.
2. Request one section at a time (`##SECTION:y0`, `y1...yN`, `ans`).
3. Validate each section; retry only defective parts.
4. Merge, normalise, and render.

This strategy combines flexibility across equation forms with operational constraints that preserve method identity.

## Equation Parsing, Classification, and Normalisation

### `equation_utils.dart`

**Purpose:** Unified equation domain model and parser toolkit.

**How it works:**

- Defines `EquationInput`, the canonical transport object for solve context.
- Implements equation-kind classification (first vs second kind) from structure, not only user hint.
- Detects fixed-upper-limit forms, compound integrands, plain/compound LHS, squared LHS patterns.
- Provides OCR repair and normalisation routines:
  - bracket repairs,
  - sign-before-integral corrections,
  - component extraction and reconstruction.
- Offers LaTeX conversion and student-readable equation conversions.

**Role in VIM workflow:** Guarantees that the solver chain operates on a mathematically coherent representation of the user equation regardless of input modality.

## Section Parsing, Notation Control, and Mathematical Rendering Pipeline

### `solution_parser.dart`

**Purpose:** Parse sectioned raw output into UI-ready section and step objects.

**How it works:**

- Splits merged raw lines into `SolutionSection` blocks using `##SECTION`.
- Associates `##LABEL` and notes with maths lines.
- Sorts sections deterministically ($y_0$, $y_1$, ..., ans).
- Provides helper utilities for section snippets, iterate extraction, and merging partial retries.

**Role in VIM workflow:** Structural bridge between raw phased responses and pedagogical step display.

### `solution_math.dart`

**Purpose:** Enforce display-safe maths, notation consistency, and artefact repair.

**How it works:**

- Repairs malformed fractions, integral limits, duplicated equals signs, and sqrt artefacts.
- Aligns iterate symbols with user notation and section index.
- Removes narrative/prose lines from mathematical boxes.
- Converts slash-style expressions to renderable `\frac` forms.
- Repairs final-answer forms for compound or squared LHS equations.

**Role in VIM workflow:** Final mathematical hygiene layer before rendering and export.

### `volterra_notation.dart`

**Purpose:** Encapsulate variable roles and symbol identity.

**How it works:**

- Tracks function head, outer variable, inner variable, integrand, and LHS form.
- Distinguishes plain vs compound LHS to avoid destructive simplification.
- Derives notation context from `EquationInput` or equation text.

**Role in VIM workflow:** Prevents symbol drift (e.g., changing user-defined unknown heads or variable roles across steps).

### `step_explanation.dart`

**Purpose:** Generate concise explanatory notes per step.

**How it works:**

- Maps labels and maths patterns to contextual one-line pedagogical hints.
- Uses section index and notation context to describe current iterate intent.

**Role in VIM workflow:** Enhances interpretability of phased outputs for learners.

### `solution_worker.dart`

**Purpose:** Move expensive parsing and preparation off the UI thread.

**How it works:**

- Uses isolates (`compute`) for parsing, normalisation, and result-board preparation.
- Returns `PreparedResultScreen` with prestructured boards and width estimates.
- Supports both fresh solve view and history replay.

**Role in VIM workflow:** Ensures responsive UI during post-solve transformation.

### `widgets/readable_math_text.dart`

**Purpose:** Robust mathematics rendering wrapper over `flutter_math_fork`.

**How it works:**

- Converts source strings into multiple candidate render attempts.
- Applies notation-aware sanitisation where available.
- Falls back to readable plain text if LaTeX parsing fails.

**Role in VIM workflow:** Last-mile display component that ensures users see typeset equations, not raw prompt residue.

### `widgets/app_widgets.dart`

**Purpose:** Shared UI primitives and consistent visual language.

**How it works:**

- Provides app bars, cards, buttons, chips, status banners, and display wrappers.
- Standardises interactions and style across all screens.

**Role in VIM workflow:** Delivers consistent interface semantics across all VIM stages (capture, compute, display, review).

## Quality Assurance and Error-Resilient Solving

### `solution_quality.dart`

**Purpose:** Detect defective sections and drive retry policies.

**How it works:**

- Enforces exact-fraction expectations (flags decimal approximations).
- Detects method mismatch (first-kind formula used in second-kind or vice versa).
- Detects unevaluated integrals in final answer.
- Detects symbol hallucinations and compound-integrand defects.
- Produces section-specific issue lists for targeted correction prompts.

**Role in VIM workflow:** Serves as mathematical quality gate between API output and accepted iteration state.

### Configured Retry Bounds

The implementation explicitly constrains retries at two levels:

```dart
static const int maxPhasedRetries = 3;
static const int maxSolutionRefinements = 3;
```

- **`maxPhasedRetries = 3`:** per-section local retry attempts in `IterationSolver._call(...)` when defects are detected.
- **`maxSolutionRefinements = 3`:** full-solution refinement loops in `VolterraSolver.solveInput(...)` after section merging.

These limits provide balance between robustness and runtime control. Unlimited retries could produce excessive latency and unstable user experience; fixed bounded retries preserve predictability.

### Global and Local Error Handling

Error handling is distributed across layers:

- **Input layer:** validation prevents empty or malformed equations from entering solve flow.
- **API layer:** HTTP failures and empty responses become explicit exceptions.
- **Countdown screen:** failures produce retry-ready UI state.
- **Solver layer:** missing sections trigger selective backfill calls.
- **Result preparation layer:** isolate exceptions are surfaced as user-readable errors.

This layered strategy avoids silent failures and provides actionable recovery paths.

## Theme and UI Infrastructure

### `theme_provider.dart`

**Purpose:** Runtime theme state and persistence.

**How it works:**

- Stores dark-mode flag and exposes active theme.
- Persists preference to `SharedPreferences`.
- Notifies listeners for immediate UI updates.

**Role in VIM workflow:** Non-mathematical but essential for accessibility and prolonged use during study sessions.

### `theme/app_theme.dart`

**Purpose:** Material 3 theme definitions and typography system.

**How it works:**

- Builds light and dark colour schemes.
- Integrates font families and component-level defaults.
- Provides reusable theme accessors used across screens.

**Role in VIM workflow:** Keeps equation-focused views readable and visually stable across devices and themes.

## End-to-End User Workflow Mapping

The implemented workflow is linear and pedagogically motivated:

1. **Input stage (`input_screen.dart`):** user enters equation manually or scans an image.
2. **Preview stage (`preview_screen.dart`):** app displays parsed/normalised equation and iteration count.
3. **Countdown/solve stage (`countdown_screen.dart`):** solver runs phased VIM API calls and quality checks.
4. **Result stage (`result_screen.dart`):** app displays sectioned iterates and final answer.
5. **History stage (`history_screen.dart`):** solved items are stored and can be reopened.

This sequence directly corresponds to the methodological chain:

$$
\text{capture} \rightarrow \text{normalise} \rightarrow \text{iterate} \rightarrow
\text{validate} \rightarrow \text{explain} \rightarrow \text{persist}
$$

## File-by-File Role in VIM Workflow (Major Files)

For completeness, table-like prose mapping of each major file requested in this study is provided below.

### `main.dart`

**Purpose:** app bootstrap and provider graph.  
**How it works:** initialises theme, injects services via `MultiProvider`, launches `WelcomeScreen`.  
**VIM role:** enables solver dependency resolution for every solve request.

### `welcome_screen.dart`

**Purpose:** entry point UI.  
**How it works:** branded hero, quick navigation to input/history.  
**VIM role:** starts user path into equation acquisition.

### `input_screen.dart`

**Purpose:** equation capture and OCR orchestration.  
**How it works:** two-way sync between raw and structured forms; validates inputs; routes forward.  
**VIM role:** creates reliable `EquationInput` for method-specific prompts.

### `preview_screen.dart`

**Purpose:** pre-solve confirmation.  
**How it works:** displays readable equation and metadata; invokes solve transition.  
**VIM role:** protects solver from unresolved equation ambiguity.

### `countdown_screen.dart`

**Purpose:** asynchronous execution and progress UX.  
**How it works:** runs solver and background preparation; handles retry/error.  
**VIM role:** operational execution shell for phased solving.

### `result_screen.dart`

**Purpose:** render sectioned derivation and final answer.  
**How it works:** consumes prepared sections, shows notes, enables copy/save.  
**VIM role:** pedagogical endpoint of iterative pipeline.

### `history_screen.dart`

**Purpose:** persistence and retrieval of solved cases.  
**How it works:** JSON serialisation to local preferences with deduplication.  
**VIM role:** supports revision, comparison, and reproducibility.

### `volterra_solver.dart`

**Purpose:** full solve orchestration.  
**How it works:** runs iteration solver, fills missing sections, applies refinements and verification.  
**VIM role:** method lifecycle controller.

### `iteration_solver.dart`

**Purpose:** section-level phased solve engine.  
**How it works:** executes $y_0$, $y_k$, ans sequence with local correction retries.  
**VIM role:** enforces iterative step order and continuity.

### `openai_service.dart`

**Purpose:** API communication (solve and OCR).  
**How it works:** performs chat-completion calls, parses lines, handles errors.  
**VIM role:** model-backed computational backend for section outputs.

### `vim_prompts.dart`

**Purpose:** VIM prompt contracts and recipes.  
**How it works:** shape classification, phase prompts, correction blocks, strict output rules.  
**VIM role:** formal method grammar given to the model each phase.

### `equation_utils.dart`

**Purpose:** equation model + parser + normaliser.  
**How it works:** kind detection, OCR repairs, component extraction, display conversion.  
**VIM role:** ensures prompt inputs reflect true equation structure.

### `solution_parser.dart`

**Purpose:** parse raw lines into sections and steps.  
**How it works:** reads section markers, labels, notes, and ordering semantics.  
**VIM role:** transforms response stream into iteration artefacts.

### `solution_quality.dart`

**Purpose:** quality and defect detection.  
**How it works:** evaluates formula misuse, decimals, missing/invalid sections, unevaluated integrals.  
**VIM role:** gatekeeper for mathematical validity.

### `solution_worker.dart`

**Purpose:** isolate-based preparation.  
**How it works:** background normalisation and rendering preparation.  
**VIM role:** keeps iterative output handling performant and stable.

### `solution_math.dart`

**Purpose:** maths repair and symbol enforcement.  
**How it works:** sanitises malformed LaTeX/text, aligns iterate symbols, fixes final-answer form.  
**VIM role:** assures coherent mathematical notation across all phases.

### `volterra_notation.dart`

**Purpose:** notation context object.  
**How it works:** stores function head, variable roles, LHS constraints, and symbol policy.  
**VIM role:** prevents symbol and variable drift.

### `step_explanation.dart`

**Purpose:** human-readable step notes.  
**How it works:** maps labels/math patterns to concise contextual guidance.  
**VIM role:** supports educational interpretation of each iterate stage.

### `widgets/readable_math_text.dart`

**Purpose:** robust formula rendering.  
**How it works:** tries sanitised render candidates, then plain fallback.  
**VIM role:** ensures mathematical outputs remain legible in UI.

### `widgets/app_widgets.dart`

**Purpose:** common visual components.  
**How it works:** encapsulates app bars, cards, buttons, chips, status and display helpers.  
**VIM role:** provides consistent interaction scaffolding around solver stages.

### `app_router.dart`

**Purpose:** route transitions.  
**How it works:** defines fade/slide/scale routes with timing presets.  
**VIM role:** frames sequential learning flow between stages.

### `theme_provider.dart`

**Purpose:** theme state and persistence.  
**How it works:** change notifier with shared-preferences persistence.  
**VIM role:** user comfort during long-form mathematical reading.

### `theme/app_theme.dart`

**Purpose:** global theme tokens and typography.  
**How it works:** material theme construction for light/dark modes.  
**VIM role:** readability and visual coherence of equation-heavy interfaces.

### `app_config.dart`

**Purpose:** runtime model and API configuration.  
**How it works:** central constants for solve model, vision model, configured API key.  
**VIM role:** binds solver and OCR calls to selected model endpoints.

## Illustrative Solve Orchestration Snippet

```dart
final solver = IterationSolver(openAI: _openAI);
var steps = await solver.solve(input: resolved, ...);

if (!_stepsComplete(steps, n)) {
  steps = await _fillMissingSections(steps, input: resolved, ...);
}

for (var r = 0; r < SolutionQuality.maxSolutionRefinements; r++) {
  final eval = SolutionQuality.evaluate(steps, input: resolved);
  if (!eval.shouldRetry) break;
  steps = await solver.retrySections(merged: steps, ...);
}
```

This design demonstrates an important property: solve execution is not a single opaque call. It is a controlled loop with section-level diagnostics and bounded correction.

## Testing Strategy and Quality Baseline

### Test Scope

The repository includes a substantial automated test suite with both unit and widget tests. At the time of this chapter, at least **117** tests are present (113 `test(...)` definitions plus 4 `testWidgets(...)` definitions), covering major solver and UI-critical modules.

Covered areas include:

- equation parsing and classification (`equation_input_test.dart`, `free_form_equation_test.dart`);
- prompt/quality behaviour (`solution_quality_test.dart`);
- maths normalisation and notation repair (`solution_math_test.dart`, `latex_fraction_test.dart`);
- section parsing and sequencing (`solution_parser_test.dart`);
- explanatory note logic (`step_explanation_test.dart`);
- widget rendering and app smoke checks (`widget_test.dart`).

### Why this test strategy fits the architecture

The architecture depends heavily on string-structured contracts (section tags, labels, equation transforms, and notation repairs). Such systems are vulnerable to subtle regressions when prompt templates or parsing rules change. The chosen test strategy therefore focuses on:

1. **Parser determinism:** ensuring that section ordering and extraction remain stable.
2. **Normalisation correctness:** preventing malformed maths display outputs.
3. **Method integrity:** detecting first-kind/second-kind formula leakage.
4. **UI confidence:** validating critical widget render paths.

In practical terms, this gives high confidence that improvements in one subsystem (for example, OCR field repair) do not silently break another subsystem (for example, result rendering).

## Security and Configuration Considerations

The application consumes external APIs and therefore requires runtime credentials. In formal documentation, the key management posture should be described as follows:

- API operations use a **configured API key**.
- The thesis should not publish raw key values.
- Environment-based or secure-store provisioning is the recommended deployment practice.

This chapter consequently discusses model selection and endpoint behaviour without exposing secret material.

## Implementation Strengths and Current Constraints

### Strengths

- Clear modular separation between UI, solver orchestration, prompt logic, and parsing.
- Strongly constrained phased VIM protocol reduces free-form model drift.
- Extensive post-processing and quality gates improve output reliability.
- Isolate-based preparation preserves UI responsiveness.
- Local history persistence supports iterative study and reproducibility.

### Constraints

- Solve quality depends on upstream model behaviour despite strict prompting.
- Network availability and API responsiveness remain external dependencies.
- Extremely unconventional equation forms may still require additional parser rule extensions.
- The system is not a symbolic proof assistant; it is a constrained iterative tutor-solver.

## Detailed Execution Semantics of the VIM Pipeline

### Phase Semantics and Section Contracts

The most distinctive implementation decision in this project is the adoption of section contracts. Rather than requesting one long narrative response from the model, the solver asks for exactly one section at a time, using strict markers such as:

- `##SECTION:y0`
- `##SECTION:y1`, `##SECTION:y2`, $\ldots$
- `##SECTION:ans`

Within each section, the expected micro-structure is also specified through labels (`Set up`, `Substitute`, `Integrate`, `Simplify`, `Result`). This design gives two concrete advantages. First, it limits uncontrolled drift in model responses. Second, it allows precise defect localisation: if only `y2` is wrong, the system can regenerate `y2` without discarding valid sections.

In first-kind equations, the prompt layer insists on residual-style VIM correction and explicitly forbids second-kind Picard forms. In second-kind equations, the reverse rule is enforced. This bidirectional guard is not merely textual; the `solution_quality.dart` heuristics actively scan generated content for formula-shape violations. Therefore, the phase contract is checked both before generation (via prompt constraints) and after generation (via quality checks).

### Section Completion and Backfilling

After initial phased generation, `volterra_solver.dart` evaluates whether all expected sections are present. Incomplete responses can occur in practical model operation due to context truncation, token budget, or formatting deviations. To handle this, the solver performs selective backfilling:

1. If $y_0$ is missing, request only $y_0$.
2. For each missing $y_k$, request only that iterate using prior section context.
3. If ans is missing, request only ans using latest iterate snippet.

This is computationally more efficient than full regeneration and preserves already valid sections. It also improves user-perceived reliability because partial progress is not discarded.

### Final Answer Verification Pass

After global refinements, a final verification prompt is issued to test ans consistency against the preview equation and latest iterate. Importantly, this is not treated as a separate mathematical method; it remains part of VIM-oriented correction policy. If ans is already coherent, it is retained. If not, ans is regenerated. This strategy improves practical trustworthiness in student use cases where the final boxed expression matters most.

## Input Fidelity: OCR, Parsing, and Symbol Integrity

### OCR-to-Equation Normalisation

OCR extraction is valuable but noisy. The implementation therefore does not feed OCR output directly into solving. Instead, it passes through `EquationParser.normalizeOcrFields(...)` and related utilities that repair known OCR defects:

- misplaced bracket boundaries in compound integrands;
- accidental plus/minus flips before the integral sign;
- confusion between outer and inner variables;
- incomplete LHS reconstruction.

The normaliser can reparse from `rawEquation` when field fragments conflict, using the full expression as the source of truth. This is crucial for preserving equation semantics, especially for compound integrands and non-plain LHS expressions.

### Symbol Integrity and Notation Discipline

The solver prohibits arbitrary symbol invention, including typical drift patterns where the model introduces `J` notation even when not present in the source equation. Through `volterra_notation.dart` and `solution_math.dart`, outputs are mapped back to user-consistent symbols, and suspicious substitutions are flagged by quality checks.

This discipline is essential in educational settings: students should not be forced to mentally translate between changing symbol systems across steps. The implementation preserves one notation contract from input through final answer.

### Inner vs Outer Variable Safety

Volterra integrals require precise handling of inner and outer variables. A common model error is to propagate the outer variable into integrand substitutions or to leave iterate lines in inner-variable form. The codebase directly addresses this with helper routines such as:

- `iterateForInnerVariable(...)` for controlled substitution context;
- checks against bare inner-variable right-hand-side iterate lines;
- section-level corrections enforcing simplified expressions in outer variable for result lines.

By codifying these checks, the app reduces a class of subtle but serious methodological errors that might otherwise pass visual inspection.

## Concurrency, Responsiveness, and User Experience Stability

### Why Isolates are Used

Parsing, line normalisation, section restructuring, and board preparation can become heavy, especially when responses contain multiple long sections. Running these transformations on the UI thread would risk dropped frames and poor interaction quality. `solution_worker.dart` therefore offloads expensive preparation to isolates via `compute`.

This choice supports two goals:

1. responsive user interaction during post-solve preparation;
2. deterministic prepared-data contracts for `ResultScreen`.

The result is a smoother transition from countdown to result rendering.

### Progress Feedback Design in Countdown

The countdown screen uses a hybrid strategy: synthetic progress for continuity and true API completion state for correctness. Synthetic progress alone could be misleading; true completion alone could look stalled on slow networks. Combining both gives better perceived responsiveness while preserving state integrity:

- progress increments gradually until near completion;
- once API and preparation are complete, progress converges to $100\%$;
- errors interrupt progression and expose explicit retry controls.

### Deterministic Navigation Flow

The workflow is intentionally one-directional during solve execution (preview to countdown to result) to reduce state ambiguity. Back navigation remains available where safe (e.g., editing inputs from preview), while irreversible actions such as launching a new problem from result use route reset semantics. This limits stale-state bugs and keeps the workflow understandable to users.

## Maintainability and Extensibility Considerations

### Extending Equation Families

Because equation classification and prompt routing are centralised, extending support for additional Volterra variants (for example, alternative nonlinear operators or specialised kernels) can be done by:

1. adding classification predicates in `equation_utils.dart`;
2. adding shape variants and recipes in `vim_prompts.dart`;
3. adding quality heuristics in `solution_quality.dart`.

This modular path avoids widespread UI rewrites.

### Potential Future Enhancements

The current architecture naturally supports several future improvements:

- **Cached section regeneration:** store intermediate section states to reduce repeated requests after recoverable failures.
- **Adaptive retry strategy:** vary retry bounds by equation complexity class.
- **Offline draft mode:** allow equation capture, validation, and preview without network; defer solving until connectivity is restored.
- **Enhanced analytics for test diagnostics:** integrate richer counters for defect types (symbol drift, integral residue, sign mismatch).
- **Secure key provisioning workflow:** migrate to environment-backed runtime key injection in deployment builds.

### Why the Current Architecture is Thesis-Appropriate

For an academic implementation, there is a balance between industrial over-engineering and demonstrable rigour. This system remains compact enough to be teachable, yet explicit enough to satisfy methodological reproducibility:

- each stage has a named file responsibility;
- each solver transition has a quality check;
- each user-visible output is traceable to sectioned intermediate states;
- each key logic class is covered by automated tests.

This aligns with the objective of producing a deployable research prototype that can be validated, discussed, and extended.

## Chapter Summary

This chapter has documented the full system design and implementation of the Flutter-based Volterra VIM Solver. The application uses Provider-driven dependency injection, a staged screen workflow, and a deterministic solving chain that routes from `volterra_solver.dart` through `iteration_solver.dart` to `openai_service.dart`. The implementation emphasises phased VIM generation, robust output validation, and notation-aware rendering rather than local CAS-style symbolic computation.

Each major file was analysed in terms of purpose, operation, and role in the VIM workflow, showing how UI, solver orchestration, prompt engineering, parsing, quality assurance, theming, and persistence cooperate in one coherent architecture. The configured retry limits (`maxPhasedRetries = 3`, `maxSolutionRefinements = 3`) provide bounded resilience, while the automated test suite (117+ unit/widget tests) supplies regression protection for critical logic.

Overall, the implemented system demonstrates that rigorous numerical-method workflow and practical cross-platform software engineering can be integrated into a transparent, learner-friendly computational tool for Volterra integral equation solving.

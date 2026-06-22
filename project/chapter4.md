# USER INTERFACE AND USER GUIDE

## Introduction

The success of a computational mathematics application is determined not only by the correctness of its underlying numerical method, but also by the quality of its user interface. In the present project, a Flutter-based Volterra Integral Method (VIM) solver was developed to support learning, experimentation, and quick numerical investigation of Volterra integral equations. This chapter documents the user interface design decisions, interaction flow, and practical usage procedure of the system. It also presents representative sample outputs and discusses constraints that should be understood by users, supervisors, and future developers.

From the outset, the software was designed for mixed audiences: undergraduate students who may be encountering Volterra equations for the first time, lecturers who need a classroom demonstration tool, and independent users who require an accessible mobile utility. These groups possess varying levels of mathematical confidence, software experience, and patience for complex interfaces. Consequently, design choices prioritised clarity, guided progression, and transparent feedback. Instead of exposing all controls at once, the application leads users through a sequence of focused screens, each with a specific purpose in the solution workflow.

The user journey is organised as a deliberate pipeline: *Welcome* $\rightarrow$ *Input* $\rightarrow$ *Preview* $\rightarrow$ *Countdown* $\rightarrow$ *Result*. A history feature remains accessible for retrieval and comparison of previous solves. This sequence reflects both pedagogical and engineering goals. Pedagogically, it mirrors how students are taught to solve mathematical problems: first identify the equation, then verify the setup, then execute the method, and finally interpret the result. From a software engineering perspective, the segmented flow allows strong validation at each stage, reducing user errors and avoiding wasted computation.

## User Interface Design Principles

### Adoption of Material Design

Material Design principles were adopted as the baseline interaction model because they provide coherent conventions for hierarchy, spacing, colour usage, and component behaviour. Flutter's native support for Material widgets enables consistency across devices and accelerates reliable implementation. In the thesis application, this consistency is visible in standardised buttons, text fields, app bars, cards, and dialog patterns. Users therefore interact with familiar controls and can transfer expectations from other Android and cross-platform applications.

Material Design also supports strong visual hierarchy through typographic scales and spacing rhythm. The solver interface uses this hierarchy to distinguish among major actions (for example, Solve), secondary actions (for example, Back or Edit), and informational content (equation preview, warnings, method notes). This distinction is especially important in a mathematical application where cognitive load is already high due to symbolic notation.

Another reason for selecting Material Design is its accessibility orientation. Adequate touch targets, contrast-aware colour palettes, and predictable focus order are vital for inclusiveness. While the application is not yet a full accessibility benchmark implementation, adhering to Material conventions establishes a practical foundation for future improvements such as improved screen reader labels and enhanced keyboard navigation for desktop deployments.

### Theme Strategy and Visual Consistency

The theme strategy was intentionally conservative: visual polish was considered important, but not at the expense of mathematical legibility. A coherent colour palette was selected to communicate state and intent. Neutral backgrounds reduce distraction, accent colours highlight call-to-action elements, and status colours are reserved for success, warning, or error feedback. This prevents colour overload and preserves visual meaning.

Typography was configured to favour readability over stylistic experimentation. Body text remains clear at standard mobile viewing distances, while headers create sufficient separation among sections. Where mathematical strings appear, font sizing and spacing were adjusted to avoid visual compression, particularly on smaller devices. In equation-heavy contexts, cramped display quickly produces misreading; therefore, margins and line heights were tuned to support careful interpretation.

Dark and light theme compatibility was considered in component styling choices. For example, containers that hold equation previews and iteration outputs were designed with sufficient contrast in both theme contexts. The intent was not merely cosmetic adaptation but functional durability: users should be able to read equations accurately in classrooms, offices, and low-light environments.

### Readable Mathematical Presentation

Mathematical readability is the central user experience requirement of this project. Even when numerical computations are correct, poor presentation can make outcomes practically unusable. Three core measures were applied:

1. **Structured equation rendering:** equations are displayed with clear separation of terms, kernels, and limits to reduce ambiguity.
2. **Progressive disclosure:** complex derived expressions are shown in preview and result contexts where users expect them, rather than cluttering input fields.
3. **Error-tolerant formatting:** user-entered expressions are normalised where possible and flagged where inconsistent.

The system further supports readable mathematics by offering a confirmation screen before computation. This allows users to inspect parsed content and method parameters, reducing accidental solves caused by typographical mistakes. In practical classroom use, this preview stage became one of the most valuable features for teaching method setup and parameter sensitivity.

## Screen Architecture and Navigation Flow

### High-Level Flow

The navigation architecture is intentionally linear for first-time users, while retaining optional branching through history access. The primary flow is:

$$
\text{Welcome} \rightarrow \text{Input} \rightarrow \text{Preview} \rightarrow \text{Countdown} \rightarrow \text{Result}
$$

At any stage, users can return to the previous screen, revise settings, and continue. This structure supports iterative learning. For example, students can compare behaviour under different iteration counts by modifying only one parameter and rerunning.

### Welcome Screen

The Welcome screen introduces the solver, communicates scope, and offers the principal entry point to begin solving. Its purpose is not to teach VIM theory in full, but to establish orientation and confidence. For novice users, immediate exposure to dense equation forms can be discouraging; the Welcome screen therefore provides a gentle start before technical interaction begins.

**Figure 4.1 Home/Welcome Screen** — *Placeholder for Home/Welcome Screen screenshot.*

### Input Screen

The Input screen is the most interaction-intensive stage. Users provide the integral equation and method parameters through either manual entry or image-assisted OCR extraction. This dual-channel input design responds to practical realities: some users type equations directly, while others work from handwritten or printed materials and prefer image capture.

The input form includes fields for:

- equation expression (manual text or OCR result),
- equation kind selection (for example, first kind or second kind),
- iteration count,
- optional metadata or notes for storage in history.

Validation executes as early as feasible. Empty expressions, invalid iteration values, and malformed structures are flagged before progression. This prevents avoidable failures in later screens.

**Figure 4.2 Input Screen** — *Placeholder for Input Screen screenshot.*

### Preview Screen

The Preview screen is a checkpoint where the application displays the interpreted equation and selected settings. Users confirm whether OCR output was parsed correctly, whether the equation kind is appropriate, and whether the number of iterations aligns with intended accuracy and computation time. This stage converts a potentially opaque black-box process into a transparent workflow.

In educational settings, this screen is particularly useful for discussion. Lecturers can pause before execution and ask students to predict approximate outcomes. This turns the software from a passive calculator into an interactive teaching instrument.

**Figure 4.3 Preview Screen** — *Placeholder for Preview Screen screenshot.*

### Countdown Screen

The Countdown screen indicates that computation is in progress. Instead of an indefinite spinner with no context, a countdown/progress-style presentation offers psychological reassurance that the process is active. It also creates a clear transition between setup and outcome.

This intermediate state is useful for mobile environments where occasional network latency may occur, especially if external services are called for equation interpretation support. Users are less likely to terminate the process prematurely when progress is visibly communicated.

**Figure 4.4 Countdown Screen** — *Placeholder for Countdown Screen screenshot.*

### Result Screen

The Result screen presents computed approximations, intermediate interpretation notes, and user actions for saving, revising, or sharing output where applicable. Numerical and expression results are formatted for clarity, with contextual labels that indicate equation type and iteration settings used.

The screen supports reflective use: users may compare obtained values with expectations, inspect whether the progression appears stable, and decide whether to rerun with adjusted parameters. A direct route back to input or preview supports rapid experimentation.

**Figure 4.5 Result Screen** — *Placeholder for Result Screen screenshot.*

### History Access

History is accessible from the main workflow as a complementary navigation branch. It stores previous solve sessions, including equation strings, selected method settings, timestamps, and outcomes. This feature serves both practical and pedagogical functions:

- practical, because users can revisit previous work without re-entry;
- pedagogical, because learners can compare how iteration counts or equation kind choices influence results.

From a design perspective, history access is intentionally non-intrusive: it is available when needed but does not disrupt first-run simplicity.

## Step-by-Step User Guide

### Step 1: Launch and Orientation

Upon launching the application, the user encounters the Welcome screen. At this point, the user should verify that the app is responsive and that navigation controls are visible. A prominent button invites the user to start a new solve process.

For first-time users, it is advisable to read the short explanatory text before continuing. This introductory content clarifies the app's scope and sets expectations regarding numerical approximation, method assumptions, and interpretation of outputs.

### Step 2: Entering the Equation

The Input screen supports two methods of equation acquisition.

**(a) Manual Entry:**  
The user types the Volterra integral equation directly into the designated text field. This method offers the highest control and is generally recommended when the source expression is already available in digital form. As the user types, formatting and validation checks may identify obvious syntactic inconsistencies. Users should pay careful attention to brackets, powers, and integral terms.

**(b) Image OCR Entry:**  
The user uploads or captures an image containing the equation. OCR processing extracts text and populates the equation input field. This mode is convenient when working from handwritten notes, lecture slides, or printed materials. However, OCR is inherently error-prone for dense mathematical symbols; therefore, extracted expressions must be reviewed before proceeding.

Regardless of input method, the interface permits editing after OCR population. Users should correct recognised symbols, spacing, and function names where required.

### Step 3: Selecting Equation Kind and Iterations

After equation entry, the user selects the equation kind, typically first kind or second kind as supported by the implementation context. Correct classification is essential because the computational pathway and interpretation differ by type.

The user then specifies the number of iterations for the VIM approximation process. A moderate default value provides a practical balance, but users can increase iterations to improve approximation quality where convergence behaviour is favourable. Excessively high iteration counts may increase runtime with diminishing improvement, especially for simple test cases.

Practical guidance includes:

- begin with a moderate iteration count for exploratory runs;
- increase gradually while observing changes in result stability;
- avoid assuming that more iterations always produce meaningful gain.

### Step 4: Preview and Validation

The Preview screen appears after input and parameter selection. At this stage, the user should verify:

1. the displayed equation matches the intended expression;
2. equation kind is correctly selected;
3. iteration count is appropriate;
4. any OCR artefacts have been corrected.

If any element is incorrect, the user returns to the Input screen for adjustment. This explicit validation stage reduces downstream confusion and supports reproducible experimentation.

### Step 5: Solving Process

When the user confirms the preview, the application transitions to the Countdown screen and begins computation. The progress indicator communicates that the process is active. Depending on expression complexity and network conditions (where external services are involved), this phase may complete quickly or take modest additional time.

Users should wait for completion and avoid force-closing the app during active solving unless recovery behaviour is known.

### Step 6: Viewing and Interpreting Results

On completion, the Result screen presents the computed output. The user should inspect:

- the reported approximation,
- contextual labels indicating method configuration,
- optional explanatory or warning notes.

If the result appears unexpected, users may return to previous screens and revise equation form, type selection, or iteration count. This iterative cycle is normal in numerical experimentation and is explicitly supported by the application design.

### Step 7: Using History

After one or more solve sessions, the user can open history to revisit earlier computations. A typical study workflow is:

1. solve equation with baseline iterations,
2. solve again with higher iterations,
3. compare outputs in history,
4. infer convergence tendencies or sensitivity.

This sequence helps learners move from single-result dependence to comparative numerical reasoning.

## Sample Outputs

To demonstrate practical behaviour, two representative output scenarios are discussed: a linear Volterra equation of the second kind and an equation of the first kind. The examples illustrate interface behaviour and interpretation style rather than claiming universal benchmark performance.

### Sample Output A: Linear Volterra Equation of the Second Kind

Consider a second kind equation in generic form:

$$
u(x) = f(x) + \lambda \int_{0}^{x} K(x,t)u(t)\,dt.
$$

For a sample classroom case:

$$
u(x) = 1 + \int_{0}^{x} (x-t)u(t)\,dt.
$$

The user enters the equation manually, selects *Second Kind*, and sets iteration count to 5. After preview confirmation and solve, the Result screen displays an approximate expression and selected point values. A representative output presentation may appear as:

$$
u_5(x) \approx 1 + \frac{x^2}{2} + \frac{x^4}{24}.
$$

At $x = 1$:

$$
u_5(1) \approx 1.5417.
$$

An expanded view may include iteration progression:

| Iteration $n$ | Approximate $u_n(1)$ |
|:---:|:---:|
| 1 | 1.5000 |
| 2 | 1.5417 |
| 3 | 1.5430 |
| 4 | 1.5431 |
| 5 | 1.5431 |

This tabular progression helps users observe stabilisation behaviour. In instructional use, such progression encourages discussion about convergence, truncation, and practical stopping criteria.

### Sample Output B: Volterra Equation of the First Kind

A first kind equation may appear in generic structure:

$$
\int_{0}^{x} K(x,t)u(t)\,dt = g(x).
$$

For a representative case:

$$
\int_{0}^{x} (x-t)u(t)\,dt = x^3.
$$

The user selects *First Kind*, sets an iteration count (for example 6), confirms preview, and runs solve. A representative output display may include:

$$
u_6(x) \approx 6x.
$$

At selected points:

$$
u_6(0.5) \approx 3.0,\quad u_6(1.0) \approx 6.0.
$$

Depending on implementation detail and interpretation path, the app may display warning notes regarding sensitivity of first kind formulations. Such notes are valuable because first kind problems are often more ill-posed and numerically delicate than second kind counterparts. The interface, therefore, not only returns values but also communicates confidence context where appropriate.

### Interpretive Notes on Samples

The two sample categories reveal important practical differences. Second kind equations often present more stable iterative behaviour in introductory examples, making them suitable for early demonstrations. First kind equations, by contrast, may require more careful preprocessing, parameter tuning, or verification against known references. The app's staged interface supports both by making setup explicit and outputs inspectable.

These samples also illustrate why the preview stage is indispensable. Small entry errors can produce materially different outcomes, particularly for first kind forms. By requiring confirmation, the interface promotes better numerical hygiene and reproducibility.

## Pedagogical Value of the Interface

Beyond computation, the interface was designed as a pedagogical scaffold. Many educational mathematics tools fail because they jump directly from input to final number, hiding method structure. In this solver, each screen corresponds to a conceptual phase:

- Welcome: orientation and scope,
- Input: problem definition,
- Preview: analytical verification,
- Countdown: process awareness,
- Result: interpretation and reflection.

This mapping helps learners internalise that numerical solving is not a single-button action but a sequence of reasoned decisions. The history feature reinforces this by enabling side-by-side conceptual comparison across runs.

In classroom deployment scenarios, instructors can use the app to demonstrate how iteration count, equation form, and kernel structure affect output. Students may be asked to submit not only final values but also screenshots of preview and configuration settings, thus emphasising methodological traceability.

## Application Limitations

No software system is complete without transparent acknowledgement of its limitations. The current implementation exhibits several constraints that users must understand when interpreting results.

### LLM Arithmetic Reliability

Where language-model-assisted interpretation or transformation contributes to the computational pipeline, arithmetic and algebraic reliability may vary. Large language models are strong at pattern inference and parsing assistance but are not guaranteed symbolic mathematics engines. As a result, occasional numerical inconsistencies may occur, especially under complex expressions or ambiguous formatting. Users should verify critical outputs independently when used for high-stakes assessment or publication.

### Absence of Full Symbolic CAS Capabilities

The application is not a complete computer algebra system (CAS). It does not provide exhaustive symbolic manipulation, formal theorem-level simplification, or rigorous exact-solution derivation across broad classes of integral equations. Instead, it functions primarily as a guided numerical/approximate pedagogical solver. Users requiring deep symbolic workflows should integrate or cross-check with specialised CAS platforms.

### Network Dependency

Certain operational components may require network connectivity, particularly where external interpretation or OCR services are invoked. In low-connectivity environments, solve latency may increase or requests may fail. This limits reliability for fully offline teaching contexts. A robust offline mode remains a future development priority.

### OCR Recognition Errors

OCR support significantly improves convenience, but mathematical OCR remains imperfect. Confusions such as $1$ versus $l$, $0$ versus $O$, superscript misplacement, missing brackets, or incorrect integral limits are common. For this reason, OCR output should always be treated as a draft requiring verification in the Preview screen. The app design assumes and accommodates this correction step.

### Numerical Sensitivity and Model Scope

As with any iterative numerical method, performance depends on equation properties, kernel behaviour, and selected parameters. Some formulations may converge slowly or exhibit instability. The present application is intended for educational and moderate exploratory use, not for mission-critical scientific computation without independent validation.

## Operational Guidance for Reliable Use

To maximise result reliability, users are advised to follow disciplined practice:

1. Begin with known benchmark equations to validate setup.
2. Use manual entry for final runs when possible.
3. If OCR is used, inspect and correct every symbol in preview.
4. Increase iterations gradually and compare output stability.
5. Use history to record parameter-result relationships.
6. Cross-check important outcomes with textbook or independent computation.

These habits align with numerical analysis best practice and improve educational value by making uncertainty visible rather than hidden.

## Discussion

The interface architecture demonstrates that mathematically sophisticated tools can be delivered in accessible mobile-first form without abandoning rigour. By combining Material Design consistency, readable equation presentation, and progressive workflow staging, the application reduces user friction while preserving methodological awareness.

The navigation pipeline supports both novices and intermediate users. Novices benefit from guided sequencing and validation checkpoints. Intermediate users benefit from iterative experimentation, quick parameter edits, and history-based comparison. In both cases, the Result screen is treated as the conclusion of a process, not an isolated numeric artefact.

Figure placeholders included in this chapter correspond to key screens and should be replaced with actual screenshots during thesis finalisation. It is recommended that each screenshot be captured with representative data and consistent device dimensions to improve visual coherence in the final document.

The sample outputs included in this chapter illustrate expected interaction outcomes for two important equation classes. They should be interpreted as demonstrative rather than exhaustive. In a full evaluation context, additional test suites with known references would strengthen performance claims and provide richer comparative evidence.

## Conclusion

This chapter has presented the user interface and user guide for the Flutter-based Volterra VIM solver. The design is anchored in Material Design principles, coherent theming, and mathematical readability. Navigation follows a clear progression from Welcome to Result, with history accessible for reflective reuse.

A complete user procedure has been documented, including manual and OCR-based equation entry, equation kind and iteration selection, preview validation, solve execution, and result interpretation. Representative outputs for second kind and first kind equations were provided to illustrate practical behaviour.

Finally, significant limitations were transparently identified: possible LLM arithmetic inconsistency, lack of full symbolic CAS capability, network dependency for some features, and OCR recognition errors. These constraints do not invalidate the system's pedagogical utility, but they define the boundaries within which results should be interpreted. Together, the interface and workflow offer a credible educational platform for applying VIM concepts in an accessible and structured digital environment.

## Extended User Scenarios

### Scenario A: Undergraduate Practice Session

An undergraduate student preparing for a numerical methods test uses the application to practise Volterra equation setup and interpretation. The student begins by entering a second kind equation manually, selecting a moderate iteration count, and running the solve. The first output appears plausible but unfamiliar, so the student opens history and reruns with incrementally higher iteration counts.

Through this sequence, the student learns that numerical confidence is not based on a single run. The interface encourages repeated observation, and this repeated observation develops practical judgement about approximation stability. In traditional pen-and-paper settings, such iterative comparison is often too time-consuming for frequent use; the application lowers this friction and therefore broadens exposure to method behaviour.

The student then tests OCR by photographing a notebook equation. The extracted string contains minor symbol errors, which are corrected in preview. This correction act itself becomes a learning moment: the student must parse the equation carefully and notice where meaning changes under small typographical differences. In this way, the app supports not only computation but notation literacy.

### Scenario B: Instructor-Led Demonstration

In a classroom, an instructor projects the app interface and guides students through a live example. The instructor deliberately enters a slightly malformed expression to show how validation and preview reveal potential mistakes. Students observe that successful numerical solving requires disciplined setup, not merely button pressing.

The instructor then compares first kind and second kind examples within the same interface. By preserving all runs in history, the instructor can revisit previous settings and outcomes without re-entry, making comparison immediate and didactically efficient. Discussion shifts from "what is the final value" to "why did configuration changes alter behaviour", which aligns more closely with the goals of higher-order mathematical training.

The predictable screen progression also helps students follow along. Because each stage has a clear purpose, learners with weaker software confidence are less likely to become disoriented. This highlights a broader design lesson: navigation clarity is a pedagogical asset, not merely a usability convenience.

### Scenario C: Independent Exploration by Non-Specialists

Non-specialist users, such as engineering students in adjacent disciplines, may use the app for exploratory understanding without deep prior exposure to Volterra theory. For this cohort, the combination of guided workflow and immediate output can demystify integral-equation solving. The application does not replace full theoretical instruction, but it can function as an accessible entry point.

In this context, interface language and feedback design are critical. Messages that are too technical may discourage users, whereas oversimplified messages may conceal important nuance. The current design attempts a balanced middle path by presenting concise contextual cues while preserving mathematically meaningful labels.

## Detailed Screen-Level Interaction Notes

### Input Validation Behaviour

Input validation in the solver is layered. Basic checks ensure that equation text is present and parameter fields are non-empty. Structural checks attempt to identify malformed expressions, unmatched delimiters, and obviously invalid iteration values. Where possible, validation occurs early, reducing the chance of late-stage failure.

From a user perspective, immediate feedback is beneficial because it localises correction effort. Instead of discovering errors after a failed solve, users receive guidance at the point of entry. This reduces frustration and supports a smoother workflow, particularly for first-time users who are still learning the app's expected input style.

Validation messaging should remain specific enough to be actionable. Generic warnings such as "invalid input" are less helpful than targeted cues such as "check bracket balance" or "iteration count must be a positive integer". The current implementation moves in this direction, though message refinement remains a useful enhancement area.

### Preview as a Cognitive Checkpoint

The preview stage can be interpreted as a cognitive checkpoint rather than a purely technical step. At this point, users are invited to pause, inspect, and confirm intent. Such pauses are valuable in mathematical computing because many errors originate from haste, symbol confusion, or assumption drift.

In educational psychology terms, preview supports metacognition: users evaluate whether their entered problem matches their conceptual intention. This reflective pause can reduce false confidence and encourage better analytical habits. The software thus aligns not only with numerical workflow requirements but with learning science principles relevant to problem-solving disciplines.

### Countdown and Perceived System Reliability

Perceived reliability is influenced by feedback during waiting periods. Without visible progress cues, users often interpret temporary silence as failure. The countdown screen addresses this by presenting an active process state. Even where exact time prediction is imperfect, progressive indication communicates that the system is responsive.

This design decision has practical implications for mobile usage, where intermittent connectivity and variable processing delays are common. By reducing uncertainty during computation, the app helps maintain user trust and lowers abandonment rates during solve operations.

### Result Interpretation and Next Actions

Result presentation includes approximation output and associated context. This context should always include enough metadata to make the result interpretable later, especially when viewed from history. In practical terms, this means users should be able to answer: *Which equation was solved? Which kind was selected? How many iterations were used?*

Result screens are most useful when they support immediate next actions: rerun with modified settings, return to input for correction, or store the output for comparison. The current design provides this interaction continuity, helping users maintain analytical flow rather than restarting from scratch.

## Troubleshooting Guide for Users

### Issue 1: OCR Output Appears Incorrect

If OCR output includes incorrect symbols, missing superscripts, or malformed integrals, users should edit the text manually before proceeding. The preview stage should be used to verify every critical symbol. For high-stakes runs, manual re-entry is recommended.

### Issue 2: Solve Fails or Takes Too Long

Users should first verify network availability where external services are involved. Next, they should reduce expression complexity for a diagnostic run, then gradually restore full complexity. If delays persist, reducing iteration count for initial testing can help isolate whether runtime is caused by configuration scale.

### Issue 3: Results Look Implausible

Users should revisit equation kind selection and check whether first kind/second kind classification was correctly set. They should also compare results across multiple iteration counts to identify instability or transcription error effects. History provides a convenient basis for this comparison.

### Issue 4: Repeated Validation Errors

Persistent validation failures usually indicate notation mismatch between user expectations and parser expectations. Users are advised to simplify formatting, ensure explicit multiplication where needed, verify bracket closure, and avoid ambiguous shorthand. Incremental entry with repeated preview checks can quickly identify the problematic segment.

## Human Factors and Learning Outcomes

Designing a mathematical app for human learning requires attention to cognitive load, attention flow, and confidence calibration. The present UI attempts to reduce cognitive overload by showing only the controls relevant to the current stage. It avoids overwhelming users with full-configuration dashboards that are efficient for experts but confusing for novices.

Confidence calibration is also important. Systems that present outputs with excessive certainty may encourage uncritical acceptance. By making configuration explicit and preserving comparison history, the app nudges users toward evaluative behaviour. This is particularly important when dealing with approximate numerical methods and potentially imperfect input extraction.

The interface further supports incremental mastery. Users can begin with straightforward examples, gain familiarity with interaction patterns, and then progress to more complex expressions. Because navigation and control semantics remain stable, increased mathematical complexity does not require relearning software behaviour.

## Data Handling and Session Continuity

Although the app is primarily instructional, data handling practices influence usability quality. History storage provides continuity between sessions and supports reflective study habits. Users can revisit prior work, identify trends, and avoid redundant re-entry.

Session continuity is also relevant for classroom assignments. Learners may perform several runs over time and later review them for report writing. A reliable history system therefore functions as a lightweight learning log. In future versions, export functionality could enhance this role by enabling structured reporting and peer discussion.

## Design Implications for Future Educational Tools

Several generalisable design implications emerge from this chapter:

1. Mathematical applications should make setup assumptions visible, not hidden.
2. Input convenience features must be paired with strong verification mechanisms.
3. Progress feedback during computation is essential for trust in mobile contexts.
4. Result screens should support immediate comparison-oriented next actions.
5. History is not merely archival; it is a core pedagogical feature.

These implications are transferable to other numerical-method software domains. Whether the method is VIM, finite difference, interpolation, or optimisation, users benefit from transparent workflow staging and contextual interpretation support.

## Supplementary Sample Output Narratives

### Narrative Example: Second Kind Equation Adjustment

A user solves a second kind equation with iteration count 3 and obtains an approximate value at $x=1$ that appears coarse. The user reruns at iteration count 5 and then 7. The history list shows diminishing changes between runs, suggesting practical stabilisation. The user concludes that iteration 5 may already provide acceptable educational accuracy for the current example.

This scenario demonstrates a key learning objective: selecting an iteration count is not arbitrary. The app structure enables users to make evidence-informed parameter choices by observing output progression.

### Narrative Example: First Kind Equation Sensitivity

Another user enters a first kind equation extracted via OCR. The preview reveals a misplaced exponent. After correction, the result differs substantially from the initial uncorrected run. This experience reinforces two lessons: first kind problems can be sensitive, and OCR convenience cannot replace deliberate validation.

The ability to compare corrected and uncorrected runs in history creates a concrete illustration of error propagation. Such comparative evidence is pedagogically stronger than abstract warnings and can improve user discipline over time.

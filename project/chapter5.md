# SUMMARY, CONCLUSION AND RECOMMENDATIONS

## Introduction

This chapter presents the closing synthesis of the Volterra VIM Flutter thesis. It consolidates the theoretical foundations established in earlier chapters and the practical software outcomes demonstrated through implementation and usage. The project was motivated by a persistent gap between abstract numerical analysis instruction and interactive computational practice, particularly for learners who benefit from mobile-first, guided tools. By combining a clear exposition of the Variational Iteration Method (VIM) for Volterra integral equations with a Flutter application that operationalises the method, the study aimed to produce both academic and practical value.

The chapter is organised into six major components: summary of the entire project, key findings, principal contributions, limitations, recommendations, and future work directions. The objective is not merely to restate previous chapters but to critically interpret what was achieved, what remains unresolved, and how the work can be extended into a stronger research and software trajectory. Emphasis is placed on educational relevance, computational reliability, and strategic improvement pathways.

## Summary of the Entire Project

### Theoretical Component

The theoretical component of the thesis focused on Volterra integral equations and the Variational Iteration Method as an iterative approximation framework. The project reviewed the mathematical structure of Volterra equations, including distinctions between first kind and second kind formulations, and discussed why these classes are relevant in applied modelling contexts. Attention was given to the practical implications of each equation type for numerical handling. In particular, second kind equations often exhibit comparatively stable iterative behaviour in introductory settings, while first kind equations may present greater sensitivity and ill-posed tendencies.

The Variational Iteration Method was presented as a conceptually transparent and pedagogically useful numerical technique. Its appeal lies in the iterative correction functional, where approximations are progressively refined through controlled updates. The method can be explained in a way that preserves analytical intuition while still enabling computational implementation. This duality made VIM a suitable choice for a thesis whose goals included both mathematical explanation and software deployment.

The project examined iterative approximation behaviour, parameter influence, and practical stopping considerations. Rather than treating method execution as a black-box process, the analysis emphasised interpretive awareness: how convergence tendencies might be observed, how iteration count decisions affect runtime and quality, and why user validation of equation form is central to meaningful results. This theoretical framing informed the design of the application workflow, especially the inclusion of preview and history features.

### Software Engineering Component

The software component translated theoretical objectives into a cross-platform Flutter application tailored to student-friendly interaction. The architecture organised solving activity into a guided pipeline:

$$
\text{Welcome} \rightarrow \text{Input} \rightarrow \text{Preview} \rightarrow \text{Countdown} \rightarrow \text{Result}.
$$

This flow ensured that users did not bypass critical setup checks before computation. It also mirrored pedagogical sequencing by separating orientation, problem definition, verification, execution, and interpretation.

The application incorporated two equation entry modes: manual text input and image-based OCR-assisted entry. Manual input provides precision and control, while OCR improves accessibility for users working from printed or handwritten materials. Recognising OCR's imperfections, the workflow deliberately included a preview confirmation stage where parsed equations and parameters can be verified and corrected.

Parameter configuration included equation kind selection and iteration count selection, both of which influence computational behaviour and output interpretation. The result interface provided formatted approximations and contextual labels, and history tracking enabled retrieval and comparison of previous solves. Together, these features positioned the application as more than a one-off calculator; it became an iterative learning environment.

### Integration of Theory and Practice

A central thesis achievement was the integration of mathematical exposition with software behaviour. Theoretical concepts were not isolated in documentation; they directly shaped interface decisions. For example, because VIM results are sensitive to input correctness and method settings, the application enforces a confirmation checkpoint before solving. Because numerical understanding improves through comparison, the history feature preserves prior runs. Because user confidence declines when systems behave opaquely, the countdown stage communicates active processing state.

This integration demonstrates that educational numerical software should be designed from method characteristics outward. In other words, interface design should reflect mathematical epistemology, not merely generic app patterns. The present project offers a practical example of this principle.

## Key Findings

### Finding 1: Guided Workflow Improves Usability and Reduces Input Error

One of the strongest findings is that a staged, guided workflow significantly improves user experience for mathematically dense tasks. Users are less likely to submit malformed equations when they are required to pass through explicit input and preview stages. The preview checkpoint, in particular, reduced error propagation by giving users an opportunity to detect OCR mistakes, missing delimiters, or incorrect method selections before computation.

This finding has direct instructional relevance. Students often struggle not only with method mechanics but with problem transcription. By structuring the interaction around validation, the app supports careful mathematical practice.

### Finding 2: Dual Input Channels Increase Accessibility

Providing both manual and OCR-based entry modes expanded practical usability. Manual entry serves users with digital equation sources and those requiring full precision control. OCR entry supports rapid acquisition from physical materials and lowers the barrier for classroom use where typing complex notation may be inconvenient.

However, the project also found that OCR convenience is inseparable from verification requirements. Mathematical OCR remains imperfect; therefore, dual-channel design is valuable only when coupled with strong correction workflows. The thesis implementation reflects this by allowing direct post-OCR editing and compulsory preview confirmation.

### Finding 3: Iteration Transparency Supports Numerical Understanding

Users benefited from explicit visibility of iteration-related settings and outcomes. Instead of silently using hidden defaults, the app exposed iteration count and linked it to output interpretation. Through repeated solves and history comparison, users could observe how output changes across configurations.

This transparency transforms the software into a pedagogical instrument. Students move from passive acceptance of a single result to active exploration of approximation behaviour. In numerical analysis education, this shift is highly desirable.

### Finding 4: Mobile-First Delivery is Viable for Mathematical Tools

The project demonstrated that a mobile-oriented interface can support meaningful mathematical interaction when readability and structure are prioritised. The combination of Material Design conventions, cautious typography, and staged interaction produced a usable environment for entering, reviewing, and interpreting Volterra equation solves.

This finding challenges the assumption that advanced mathematical tools must be desktop-bound. While desktop environments still offer advantages for extended symbolic work, mobile platforms can effectively host guided numerical tools with educational emphasis.

### Finding 5: Reliability Boundaries Must Be Explicitly Communicated

The project confirmed that software trust in educational settings depends on explicit communication of limitations. Potential LLM arithmetic inconsistency, OCR errors, network dependency, and absence of full symbolic CAS support are not minor footnotes; they materially affect result interpretation. By foregrounding these constraints, the thesis supports responsible use and reduces overconfidence in generated outputs.

## Contributions of the Study

### Contribution 1: Structured Exposition of VIM for Volterra Equations

The thesis contributes a structured and accessible exposition of the Variational Iteration Method in the context of Volterra integral equations. The treatment balances formal mathematical discussion with practical interpretive guidance, making it useful for readers who need conceptual depth without sacrificing applicability.

This contribution is pedagogically meaningful because many learners encounter numerical methods as fragmented formulas without workflow context. By linking method theory to implementation decisions, the study offers a coherent narrative from equation formulation to computational result.

### Contribution 2: Flutter-Based Pedagogical Solver

The project delivered a functioning Flutter application designed as a pedagogical solver rather than a purely technical prototype. This distinction is important. The interface and flow were intentionally crafted to support learning behaviour: validation before solve, transparent progression, and result-context linkage.

The use of Flutter further contributes by demonstrating practical cross-platform feasibility. A single codebase can support broad accessibility while retaining sufficient UI quality for mathematics-focused tasks.

### Contribution 3: User-Centred Mathematical Interaction Model

The research contributes an interaction model for numerical mathematics applications in educational contexts. Key model characteristics include:

- progressive staging of task complexity,
- mandatory confirmation for parsed mathematical input,
- explicit configuration visibility,
- history-enabled comparative reasoning.

This model can be adapted beyond Volterra equations to other domains such as differential equations, interpolation methods, or optimisation routines where method setup significantly affects interpretation.

### Contribution 4: Practical Integration of OCR in a Math Workflow

The inclusion of OCR as an optional equation acquisition pathway, coupled with corrective preview controls, contributes a pragmatic strategy for integrating imperfect AI-assisted extraction into academic software. Rather than assuming extraction correctness, the design formalises human-in-the-loop verification.

This contribution is especially relevant in environments where learners work from handwritten notes and printed resources. It demonstrates how convenience features can be responsibly integrated without undermining accuracy expectations.

### Contribution 5: Transparent Framing of Computational Boundaries

The thesis contributes by explicitly documenting system limitations and reliability boundaries as part of the core narrative. This transparency supports ethical and academically sound deployment. Users are encouraged to validate critical results and to treat the application as a guided numerical tool, not an infallible symbolic authority.

## Limitations

### Methodological and Computational Limitations

Although the project achieved its principal objectives, several limitations constrain scope and interpretive strength.

First, the computational engine is oriented toward practical approximation and educational demonstration rather than exhaustive numerical benchmarking against large curated datasets. As a result, while representative examples support plausibility, broader performance generalisation requires expanded empirical testing.

Second, first kind Volterra formulations can be numerically delicate, and behaviour may vary significantly across problem structures. The current implementation does not claim universal robustness across all classes of ill-conditioned first kind problems.

Third, iteration-based approximation quality depends on user-selected parameters and equation characteristics. The app offers flexibility but does not yet include advanced automatic heuristics for selecting near-optimal iteration bounds or confidence metrics per case.

### AI and Parsing Limitations

Where language-model-assisted interpretation is present, arithmetic and symbolic reliability cannot be treated as guaranteed. LLM systems are useful for flexible parsing and contextual transformation but may occasionally produce subtle inconsistencies. For classroom exploration this may be manageable, but for rigorous research-grade validation, independent verification remains mandatory.

OCR limitations are equally important. Mathematical notation is visually dense and sensitive to small recognition errors. Superscripts, brackets, integral bounds, and symbol identity can be misread. Consequently, OCR outputs require careful human review before solve actions.

### System and Deployment Limitations

Network dependency for selected operations reduces reliability in low-connectivity settings and limits usability in fully offline classrooms. This issue is not merely technical convenience; it affects accessibility equity where dependable internet is unavailable.

The present version is also not a full symbolic computer algebra system. Users requiring formal symbolic derivation, exact simplification chains, or proof-assistant-grade transformations must rely on external specialised tools.

Finally, while the interface is designed for clarity, comprehensive usability evaluation across diverse demographics (including accessibility-focused cohorts) is still limited. Expanded user testing would strengthen confidence in general usability claims.

## Recommendations

### Recommendation 1: Integrate CAS Capabilities

Future iterations should incorporate deeper computer algebra support, either through embedded symbolic modules or robust service integration with established CAS backends. Even partial symbolic augmentation could substantially improve equation normalisation, exact intermediate checks, and confidence in algebraic transformations.

CAS integration should be designed with transparent fallback behaviour. When symbolic verification fails or is unavailable, the application should clearly notify users and maintain a numerically guided path rather than silently degrading accuracy expectations.

### Recommendation 2: Implement Robust Offline Mode

Offline capability should be prioritised to improve resilience and educational accessibility. A robust offline mode would include:

- local storage of recent equations and results,
- local-only solve paths for supported equation classes,
- deferred synchronisation for optional cloud features.

This recommendation directly addresses deployment realities in institutions with intermittent connectivity.

### Recommendation 3: Strengthen Verification Framework

A stronger verification framework is required for scientific confidence. Recommended measures include:

1. benchmark suites with known analytic or high-precision references,
2. automated regression tests for parser and solver components,
3. tolerance-based validation reports for each solve session,
4. optional uncertainty indicators tied to equation class and input quality.

Such a framework would shift the tool from primarily pedagogical utility towards a more research-supportive platform.

### Recommendation 4: Improve OCR Mathematics Pipeline

OCR integration should evolve from general text extraction to mathematics-aware parsing pipelines. This may involve specialised model selection, symbol-level correction rules, and confidence-weighted highlighting of uncertain tokens. Presenting low-confidence regions to users would enable targeted proofreading and reduce correction effort.

Recommendation implementation should include annotated error logs to track frequent recognition failures by symbol class, thereby guiding iterative improvement.

### Recommendation 5: Expand User Support and In-App Guidance

In-app educational aids can further improve learning outcomes. Suggested additions include:

- contextual help panels explaining first vs second kind distinctions,
- iteration selection tips based on observed stability,
- examples library with graded difficulty,
- quick diagnostics for common input mistakes.

These features would reduce dependency on external documentation and support self-paced learning.

## Future Work

### Advanced Numerical Extensions

Future research may extend solver support to broader equation families and more advanced numerical strategies. Potential directions include:

- nonlinear Volterra integral equations,
- integro-differential hybrids,
- adaptive iteration control methods,
- error estimation modules with dynamic stopping criteria.

Introducing adaptive controls could reduce manual parameter tuning and provide more consistent approximation quality across diverse problem structures.

### Hybrid Symbolic-Numeric Architecture

A promising long-term direction is hybrid symbolic-numeric architecture. In this model, symbolic subsystems simplify and validate equation structure before numerical iteration proceeds. Such coupling can reduce propagation of parsing ambiguities and improve explainability of results.

Hybrid architecture also enables richer pedagogical output. Students could inspect both symbolic preprocessing steps and numerical iteration trajectories, gaining deeper understanding of method mechanics.

### Formal Evaluation Studies

The application would benefit from formal multi-site evaluation studies involving students, lecturers, and independent learners. Such studies should assess:

- usability and error rates,
- learning gains compared with conventional instruction,
- trust calibration under transparent limitation messaging,
- retention of numerical method concepts after repeated app use.

Empirical educational evidence would substantially strengthen the thesis contribution and guide prioritisation of future development.

### Accessibility and Inclusive Design Enhancements

Future work should include expanded accessibility support, such as improved screen reader semantics, scalable equation views, and alternative interaction modalities. Mathematics software often excludes users with visual or motor constraints by default; deliberate inclusive design is therefore an ethical and practical imperative.

Accessibility improvements should be integrated into quality assurance pipelines, not treated as post-release additions.

### Cloud-Optional Collaboration Features

Collaboration features could support teaching workflows where instructors distribute equation sets and students submit result traces. A cloud-optional design would permit synchronisation when available while retaining offline-first operation. This hybrid model aligns with real educational environments where connectivity varies.

Data privacy and academic integrity considerations should be embedded in any collaborative extension from the outset.

## Overall Conclusion

The Volterra VIM Flutter thesis has demonstrated that meaningful integration of numerical method theory and mobile software practice is achievable within an academically grounded framework. The project successfully delivered a pedagogically oriented application that guides users through equation entry, verification, solving, and result interpretation. It also documented the underlying method context in a way that supports both instructional use and independent exploration.

The key value of the work lies in its deliberate bridging of conceptual mathematics and user-centred design. Rather than reducing VIM to hidden backend computation, the system exposes critical setup decisions and encourages reflective use through preview and history mechanisms. This approach supports better learning behaviour and more responsible interpretation of approximate outputs.

At the same time, the thesis has been explicit about limitations: imperfect OCR, potential AI-assisted arithmetic inconsistency, network dependence for selected operations, and lack of full CAS-level symbolic depth. Recognising these boundaries is a strength, not a weakness, because it enables realistic deployment and guides targeted improvement.

The recommendations and future work pathways identified in this chapter provide a clear evolution roadmap: stronger symbolic integration, robust offline capabilities, enhanced verification, better OCR intelligence, formal evaluation, and broader accessibility. If these directions are pursued, the current pedagogical solver can mature into a more rigorous and versatile computational mathematics platform.

In conclusion, the project contributes both a substantive educational software artefact and a practical design framework for future numerical-method applications. It affirms that high-quality mathematical learning tools require equal commitment to theoretical fidelity, interface clarity, and transparent communication of computational uncertainty.

## Closing Reflection

The development journey also offers a broader methodological lesson for computer science and applied mathematics education. Tool building is most effective when design decisions are anchored in domain realities rather than generic software templates. In this thesis, choices around navigation, validation, and feedback emerged directly from the nature of Volterra equation solving and VIM iteration logic.

This domain-anchored design philosophy can inform future student projects and institutional digital learning initiatives. By treating mathematical structure, user cognition, and software architecture as interdependent, educational applications can become more trustworthy, more instructive, and more widely adoptable.

Ultimately, this thesis should be viewed as a foundation. It does not claim finality, but it establishes a coherent baseline from which deeper numerical capability, stronger reliability guarantees, and richer educational integration can be pursued.

## Expanded Project Synthesis

### Synthesis of Academic and Engineering Objectives

An important outcome of this study is the demonstrated compatibility of academic rigour and practical software delivery when goals are explicitly aligned from project inception. The thesis did not treat theoretical exposition and application development as independent tracks. Instead, each influenced the other continuously: theoretical insights shaped interface and workflow structure, while implementation constraints prompted careful refinement of method communication and user guidance.

This bidirectional relationship is significant for students conducting interdisciplinary theses. Too often, projects either remain mathematically elegant but impractical, or they become software artefacts with weak theoretical grounding. The present work offers an alternative pattern in which conceptual integrity and operational usability are pursued together.

### Educational Positioning of the Solver

The resulting application is best understood as a pedagogical-computational bridge. It supports learning by making method configuration explicit, by encouraging deliberate equation verification, and by enabling repeated comparative runs through history tracking. At the same time, it provides enough computational functionality to move beyond static textbook examples and into active experimentation.

This educational positioning is deliberate. The software does not claim to replace specialist numerical packages or symbolic systems. Rather, it fills a different niche: approachable, guided, and conceptually transparent interaction with VIM-based Volterra equation solving.

### Evidence of Practical Feasibility

The project demonstrates practical feasibility of building a mobile-first mathematical tool in Flutter without sacrificing clarity. Key feasibility evidence includes:

- coherent multi-screen navigation that users can follow with minimal orientation cost,
- stable parameter entry and validation structure,
- result interpretation surfaces that preserve method context,
- compatibility with both manual and OCR-supported workflows.

While feasibility does not imply completeness, it confirms that the chosen architecture and technology stack are appropriate for continued development.

## Deeper Interpretation of Key Findings

### Interpretation of Workflow Findings

The guided workflow finding should be interpreted as evidence that mathematical user interfaces benefit from procedural framing. By segmenting the process into meaningful stages, the system externalises cognitive steps that users would otherwise have to manage internally. This reduces accidental omission of critical checks and creates stronger habits of methodological discipline.

For research and instruction, this implies that interface structure can materially influence analytical behaviour. In future educational tool design, navigation should be considered part of pedagogy rather than a purely technical concern.

### Interpretation of Dual Input Findings

The dual input channel finding reveals an important trade-off between accessibility and reliability. OCR broadens participation by reducing notation-entry friction, but introduces uncertainty in symbol recognition. Manual entry offers control but can be time-intensive for long expressions. The thesis resolves this trade-off by combining both methods under a verification-centred workflow.

This design principle is transferable: where AI-assisted extraction is used, systems should avoid silent trust and instead institutionalise user confirmation checkpoints.

### Interpretation of Transparency Findings

Iteration transparency findings indicate that users can be supported to reason about numerical behaviour rather than merely consuming outputs. When users can adjust iterations, compare outcomes, and revisit history, they begin to develop practical judgement about stability and approximation quality. This is a meaningful educational gain in numerical methods training.

Thus, transparency is not simply an "advanced setting" for experts. It is a learning enabler that should be retained even in novice-oriented tools.

## Broader Contributions to Educational Computing

### Contribution to Design Methodology

Beyond the immediate software artefact, the project contributes a design methodology for educational mathematical applications:

1. derive interface stages from method logic,
2. place verification before expensive or opaque computation,
3. expose key numerical parameters with guided context,
4. preserve session history for comparative reasoning.

This methodology can be adapted for numerous topics in applied mathematics and computational science.

### Contribution to Responsible AI-Adjacent Integration

The thesis contributes a practical model for responsible integration of AI-adjacent features such as OCR and language-model-assisted interpretation. The model does not treat these tools as authoritative truth engines. Instead, it frames them as assistance layers within a human-verified workflow.

This stance is increasingly important as educational software incorporates probabilistic components. Clear responsibility boundaries and human-in-the-loop checkpoints are essential for maintaining academic integrity.

### Contribution to Student Project Practice

At an institutional level, this work demonstrates how student projects can move beyond demonstration code into structured, reflective artefacts that include theory, implementation, user guidance, and limitation analysis. Such completeness strengthens academic quality and improves the utility of student-built tools for subsequent cohorts.

## Extended Limitation Analysis

### Evaluation Scope Limitation

Although the thesis presents representative examples and interface walkthroughs, a formal large-scale evaluation with statistical analysis was outside the current scope. Therefore, claims about learning impact and usability effectiveness should be interpreted as well-motivated but provisional. Future controlled studies are needed to quantify effect sizes and compare against baseline instructional methods.

### Benchmark Breadth Limitation

The range of benchmark equations used in demonstration does not exhaust the diversity of Volterra equation behaviours encountered in advanced practice. Some edge cases may reveal convergence or stability dynamics not fully captured in current examples. Expanding benchmark coverage is necessary for stronger generalisation claims.

### Model Dependency Limitation

Any dependency on probabilistic interpretation components introduces non-deterministic risk. Even with careful prompting and validation, occasional inconsistencies may occur. This constrains the degree to which outputs can be treated as publication-grade without independent cross-checking.

### Operational Environment Limitation

Device performance variability and network quality differences can influence perceived responsiveness, especially in classroom settings with heterogeneous hardware. While the app is designed to handle normal variability, extreme conditions may still produce uneven user experience.

### Human Factors Limitation

User outcomes depend partly on user behaviour. If users skip careful preview checking or accept OCR output uncritically, error rates rise. This human factor cannot be eliminated solely through software, though better guidance and warning cues can reduce its impact.

## Expanded Recommendations

### Recommendation A: Build an Internal Verification Layer

Beyond external CAS integration, the solver should include an internal verification layer that performs consistency checks on parsed expressions before solve. For example, dimensional structure checks, bracket integrity checks, and recognised kernel-form diagnostics could be automated. These checks can catch common failures early and provide targeted correction prompts.

### Recommendation B: Add Confidence Metadata to Results

Result screens should include confidence-oriented metadata such as parser certainty indicators, OCR confidence flags, and stability hints based on iteration progression. Such metadata would help users calibrate trust and decide when independent verification is warranted.

### Recommendation C: Introduce Benchmark Mode

A dedicated benchmark mode could allow users to run known reference equations and compare solver output against expected values with explicit error metrics. This would be useful in teaching laboratories and would provide continuous self-testing for the software as it evolves.

### Recommendation D: Develop Structured Export Features

The app should support exporting solve sessions, including equation input, parameters, timestamp, and output summary. Export formats could include plain text and structured JSON for reproducibility and integration with coursework workflows.

### Recommendation E: Establish Continuous Quality Pipeline

A continuous quality pipeline should combine unit tests, integration tests, parser regression tests, and UI-level smoke tests. Where AI-adjacent services are involved, snapshot-based acceptance criteria and fallback-path testing should be incorporated to reduce brittle behaviour across updates.

## Detailed Future Work Roadmap

### Short-Term Future Work (Next Development Cycle)

In the short term, development should focus on reliability and usability consolidation:

- refine validation messages and input correction guidance,
- improve OCR post-processing for common notation patterns,
- enhance history filtering and comparison views,
- add optional tutorial overlays for first-time users.

These improvements can be implemented without major architectural changes and would yield immediate user benefits.

### Medium-Term Future Work (Research-Backed Enhancements)

Medium-term work should integrate stronger evaluation and verification:

- conduct usability studies across student groups,
- run controlled educational experiments to measure learning outcomes,
- establish a benchmark repository with analytic references,
- integrate preliminary symbolic validation modules.

This stage transitions the project from proof-of-concept maturity toward evidence-backed educational software.

### Long-Term Future Work (Platform Evolution)

Long-term evolution may reposition the solver as a broader computational learning platform:

- support additional numerical methods alongside VIM,
- provide collaborative classroom dashboards,
- implement offline-first synchronisation architecture,
- enable plugin-based equation domain extensions.

Such expansion should preserve the project's core strengths: transparency, guided interaction, and explicit limitation communication.

## Implications for Curriculum and Research

The project has implications for curriculum design in mathematics, engineering, and computer science programmes. Integrating guided computational tools into coursework can help students move from formula memorisation to method reasoning. When software captures both setup and outcome, assessment can include process quality rather than final numeric answers alone.

For research training, the thesis highlights the value of reproducibility culture even in educational app development. Storing configuration context, documenting limitations, and encouraging independent verification are habits that align with strong scientific practice.

The project also suggests an institutional opportunity: building modular repositories of pedagogical computational tools that share interface conventions and quality standards. Such ecosystems can reduce duplication and support progressive skill development across academic levels.

## Final Concluding Statement

This thesis set out to bridge theoretical understanding of Volterra integral equations under the Variational Iteration Method with a practical Flutter implementation that users can interact with meaningfully. That objective has been achieved in a form that is functionally useful, educationally relevant, and methodologically transparent.

The work does not represent an endpoint. Instead, it establishes a robust baseline for deeper numerical capability, stronger verification assurance, and broader educational integration. Its enduring contribution lies in demonstrating that mathematical software for learning can be both accessible and intellectually disciplined when design decisions are grounded in domain logic and user cognition.

Accordingly, the thesis concludes with confidence in the project's foundational merit and with clear recognition of the development trajectory needed to transform the current solver into a mature, research-supportive, and pedagogically transformative platform.

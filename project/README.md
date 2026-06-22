# Final-Year Project Thesis — Volterra VIM Solver

This folder contains the **standalone academic thesis** for the project. It is **not part of the Flutter application** and does not affect app builds.

## Contents

| File | Description |
|------|-------------|
| `main.tex` | Master LaTeX document (title page, front matter, `\input` chapters) |
| `chapter1.tex` … `chapter5.tex` | Full chapter content (LaTeX) |
| `chapter1.md` … `chapter5.md` | Markdown mirrors for editing/review |
| `references.bib` | Bibliography database |

## Compile to PDF

### Option A — Local LaTeX (recommended)

Requires [MiKTeX](https://miktex.org/) or [TeX Live](https://www.tug.org/texlive/).

```bash
cd project
pdflatex main.tex
bibtex main
pdflatex main.tex
pdflatex main.tex
```

Output: `main.pdf`

### Option B — Overleaf

1. Create a new Overleaf project.
2. Upload all files in this folder.
3. Set `main.tex` as the main document.
4. Click **Recompile**.

## Chapter 4 screenshots (real app UI)

Figures 4.1–4.5 are **actual Flutter widget screenshots** stored in `project/figures/`. To regenerate them from the running app widgets:

```bash
flutter test test/thesis_fig_4_1_welcome_test.dart test/thesis_fig_4_2_input_test.dart test/thesis_fig_4_3_preview_test.dart test/thesis_fig_4_4_countdown_test.dart test/thesis_fig_4_5_result_test.dart --update-goldens
```

Then recompile the PDF (see above). Fonts for headless capture are bundled under `google_fonts/` (see `test/flutter_test_config.dart`).

## Before submission

Edit placeholders in `main.tex`:

- `\authorname`
- `\matricno`
- `\institution`
- `\supervisor`

## Page count, numbered equations, figures, tables, and appendices, the compiled document typically exceeds **100 pages** when screenshots and extended examples are included.

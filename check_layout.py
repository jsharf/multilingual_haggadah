#!/usr/bin/env python3
"""
Consolidated layout checker for haggadah.pdf.
Run after compiling to catch:
  - margin notes that clip past the page bottom
  - nearly-empty pages (orphaned content)
  - margin collisions (cup glyphs vs sidenotes, or sidenote overlap)
Exit code is the number of issues found.
"""
import sys
import fitz  # PyMuPDF  # pyright: ignore[reportMissingTypeStubs]
# PyMuPDF's stubs are incomplete — Document/Page methods exist at runtime
# pyright: reportAttributeAccessIssue=false

PDF = "haggadah.pdf"
CLIP_THRESHOLD_Y = 780   # text past this y-coord is off the printable area
SPARSE_CHARS = 150       # pages under this (excl. title) are suspicious
MARGIN_RECTO_X = 460     # recto margin column starts ~here
MARGIN_VERSO_X = 130     # verso margin column ends ~here
OVERLAP_TOL = 3          # pt of overlap before flagging

doc = fitz.open(PDF)
issues = []

# ---- 1. margin clips ----
for i in range(len(doc)):
    page = doc[i]
    recto = (i + 1) % 2 == 1  # page 1 is recto in twoside book
    for x0, y0, x1, y1, txt, *_ in page.get_text("blocks"):
        in_margin = (x0 > MARGIN_RECTO_X) if recto else (x1 < MARGIN_VERSO_X)
        if in_margin and y1 > CLIP_THRESHOLD_Y:
            issues.append(
                f"[clip] page {i+1}: margin text past y={y1:.0f} "
                f"({txt.strip()[:40]!r})"
            )
            break  # one per page is enough
        if in_margin and y0 < 18:  # top-edge overshoot from excessive lift
            issues.append(
                f"[top-clip] page {i+1}: margin text above y={y0:.0f} "
                f"({txt.strip()[:40]!r})"
            )
            break

# ---- 2. sparse pages ----
for i in range(len(doc)):
    page = doc[i]
    if i == 0:
        continue  # title page is allowed to be sparse
    t = page.get_text().strip()
    if len(t) < SPARSE_CHARS:
        issues.append(f"[sparse] page {i+1}: only {len(t)} chars")

# ---- 3. margin collisions ----
for i in range(len(doc)):
    page = doc[i]
    recto = (i + 1) % 2 == 1
    blocks = sorted(
        (b for b in page.get_text("blocks")
         if (b[0] > MARGIN_RECTO_X if recto else b[2] < MARGIN_VERSO_X)),
        key=lambda b: b[1],
    )
    prev_end = 0
    for x0, y0, x1, y1, txt, *_ in blocks:
        if y0 < prev_end - OVERLAP_TOL:
            issues.append(
                f"[overlap] page {i+1}: margin blocks overlap at y≈{y0:.0f} "
                f"({txt.strip()[:30]!r})"
            )
        prev_end = max(prev_end, y1)

# ---- report ----
if issues:
    print(f"Found {len(issues)} layout issue(s):\n")
    for it in issues:
        print(f"  {it}")
else:
    print(f"Layout clean ({len(doc)} pages)")

sys.exit(len(issues))

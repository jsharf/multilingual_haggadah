# LuaLaTeX Port — for Hebrew Letter Stretching

The main build uses XeTeX (via tectonic). This directory holds the
LuaLaTeX variant, which enables *otiyot rechavot* — the traditional
scribal practice of stretching certain Hebrew letters (ה ד ל ר ת ם ך)
to justify lines, instead of padding with word-space. Makes the
Hebrew look hand-scribed.

## Why a separate preamble

Tectonic is XeTeX-only. LuaLaTeX is a different engine with different
primitives for bidi, CJK line-breaking, and node manipulation. The
stretching requires LuaTeX's `pre_linebreak_filter` callback, which
XeTeX doesn't have.

## Setting up on Overleaf

1. **Create a project**, upload all `.tex` files preserving the
   directory structure (`content/`, `supplements/`, `lualatex/`).

2. **Upload fonts** to a `fonts/` directory:
   - `EBGaramond-Regular.ttf`, `-Italic.ttf`, `-Bold.ttf`,
     `-BoldItalic.ttf` — from [Google Fonts](https://fonts.google.com/specimen/EB+Garamond)
     (download the static TTFs, not the variable font)
   - `SBLHebrew.ttf` — from [SBL](https://www.sbl-site.org/educational/biblicalfonts.aspx)
   - `NotoSansPhoenician-Regular.ttf` — from [Google Fonts](https://fonts.google.com/noto/specimen/Noto+Sans+Phoenician)
   - A Chinese kai-style font. **Kaiti SC is not redistributable**
     (macOS-bundled). Substitutes:
     - [AR PL KaitiM GB](https://packages.debian.org/sid/fonts-arphic-gkai00mp) — GPL, kai-style
     - [Noto Serif SC](https://fonts.google.com/noto/specimen/Noto+Serif+SC) — not kai but free and good

3. **Edit `haggadah.tex`**: change `\input{preamble}` to
   `\input{lualatex/preamble-lua}`.

4. **Complete the preamble**: `preamble-lua.tex` has the
   engine-specific parts but stubs the shared macros. Copy everything
   from `preamble.tex` line ~70 onward (sidenotes, progress bar,
   `\liturgy`, `\sungliturgy`, etc.) into the marked spot.

5. **Menu → Compiler → LuaLaTeX.** Build.

## What changed vs XeTeX

| XeTeX (preamble.tex) | LuaLaTeX (preamble-lua.tex) |
|---|---|
| `\XeTeXlinebreaklocale "zh"` | spaceskip trick in `\zh{}` (or use `luatexja`) |
| `\beginR...\endR` | `\RTL{...}` from luabidi |
| `Renderer=HarfBuzz` | default in luahbtex |
| System font names | `Path=fonts/` + filename |
| — | `\directlua{dofile("lualatex/hebrew-stretch.lua")}` |

Everything else (TikZ, mdframed, fancyhdr, the custom macros) is
engine-agnostic.

## Tuning the stretch

Edit `MAX_STRETCH` in `hebrew-stretch.lua`. Default is 1.5 (a
stretchable letter can grow by up to 150% of its width). Torah
scribes sometimes go to 10× on a single ה; for body text that's
too much. Start at 1.5, look at the output, adjust.

To add or remove letters from the stretchable set, edit the
`stretchable` table at the top of the Lua file.

## Known limitations

- The "glue after glyph" approach adds stretchable whitespace
  *after* each letter, not true glyph scaling. Visually close at
  moderate stretch; at high stretch you'll see a gap rather than a
  stretched letter. True glyph scaling would need per-glyph
  `expansion_factor` manipulation — more complex, possibly a v2.
- Chinese line-breaking via the spaceskip trick is cruder than
  XeTeX's `\XeTeXlinebreaklocale`. If Chinese paragraphs break
  badly, switch to the `luatexja` package (heavier dependency).
- Not tested locally (tectonic can't run LuaLaTeX). First Overleaf
  build will probably surface a few fixups.

# Haggadah 2026

A Passover Haggadah in four languages — Hebrew, English,
transliteration, and Chinese — built for a table where not everyone
reads the same script. Secular framing, traditional liturgy. 56 pages,
designed for coil binding.

## Building

```sh
./build.sh
```

This computes the edition string (date + git commit hash), writes it
to `version.tex`, runs `tectonic`, and checks layout.

You can also run `tectonic haggadah.tex` directly; the colophon will
show `(run build.sh)` instead of a real edition string.

### Fonts required

All four must be installed as system fonts before building:

- **EB Garamond** — English body text. [Google Fonts](https://fonts.google.com/specimen/EB+Garamond)
- **SBL Hebrew** — Hebrew with nikud. [SBL](https://www.sbl-site.org/educational/biblicalfonts.aspx)
- **Kaiti SC** — Chinese brush script. Ships with macOS (may need to
  download via Font Book's "All Fonts").
- **Noto Sans Phoenician** — Paleo-Hebrew glyphs for the appendix.
  [Google Fonts](https://fonts.google.com/noto/specimen/Noto+Sans+Phoenician)

If Noto Sans Phoenician is missing, the build will fail with a font
error. The other three have fallback notes in `preamble.tex`.

### Dependencies

- [`tectonic`](https://tectonic-typesetting.github.io/) — XeLaTeX
  engine, handles package fetching automatically
- Python 3 with `PyMuPDF` (`pip install pymupdf`) — for the layout
  check script

## Printing

Designed for **coil/spiral binding** on US Letter, double-sided.
The document uses `twoside` layout — margins flip between odd/even
pages so the wide sidenote column is always on the outer edge. Tell
your print shop this; if they print single-sided the layout will
look wrong on half the pages.

Recommended: clear front cover, cardstock back, left-edge bind.

## Structure

```
haggadah.tex          — main driver, title page, input order
preamble.tex          — macros, fonts, page geometry
content/              — the 15 seder steps + front/back matter
  00-*.tex            — contents, newcomers guide, seder plate, prelude
  01-kadesh.tex ...   — steps 1-15
  05-maggid/          — the telling (longest section)
  15-nirtzah/         — closing songs
  99-appendix.tex     — twelve entries, treasure hunt, paleo-Hebrew
supplements/          — hero pages and trivia, interleaved at
                        specific points in the seder
```

The `\liturgy` and `\sungliturgy` macros in `preamble.tex` handle the
four-language stacking. Sidenotes use `\sidenotebi{en}{zh}`.

## Adapting

The structure is meant to be remixable: swap the hero pages for your
own year's heroes, replace Chinese with another language (the `\zh{}`
macro is the hook), rewrite the appendix entries. The liturgical
core (Hebrew, transliteration, English translation) is standard and
probably doesn't need changing.

## License

CC BY-SA 4.0. Adapt and redistribute freely, including commercially;
derivatives must credit the original and stay under the same license.

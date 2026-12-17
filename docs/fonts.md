# Fonts

[Ferrata Time](https://github.com/wkusnierczyk/garmin-ferrata-time#readme) · [Documentation](https://github.com/wkusnierczyk/garmin-ferrata-time#documentation)

The app draws every page in its own bitmap fonts made from [Barlow Semi Condensed](https://github.com/jpt/barlow), the typeface of the mocks, in SemiBold for text and numbers and in Bold for the difficulty boxes and the words beside them, instead of the watch's system fonts (#62). It was Barlow Condensed until the owner picked Semi Condensed as more readable (#109). Its figures are tabular, as the mocks set them (`font-variant-numeric: tabular-nums`): every digit has one width, so a number that counts does not shift.

A text the mock draws at `font-size: N` at 416 px draws on the watch at N px too, with the same cap height (0.7 of N) and the same advances to the nearest pixel: `ttf2bmp`'s size is the em, as CSS's `font-size` is, and `make fonts` rounds each glyph's advance to the nearest pixel where `ttf2bmp` rounds it up.

The sizes are one table, `resources/fonts/sizes.json`: each font's weight, its size as a share of the screen's width (the designs are in proportions), its pixels at the 416 px reference, and its glyphs. `tools/font-config.py` writes from it `resources/fonts/fonts.xml`, `resources/fonts/charsets.json` and `source/FontSizes.mc`, which nobody edits by hand. A page asks for a size in the table (`d.semi(share)`, `d.bold(share)`, `Fonts` in `source/Draw.mc`), and `make check-fonts` fails on one that is not; a widget drawn at a factor (the current difficulty group at 1.5 on pages 3, 4 and 14) gets the nearest size, the larger on a tie. The mocks use only these sizes, rounding a scaled one the same way, so what a mock shows is what the watch draws:

<!-- font sizes: start -->
| Font | Weight | Share of the width | At 416 px | Glyphs |
|:-|:-|-:|-:|:-|
| `SemiBold16` | SemiBold | 0.0385 (3.85 %) | 16 | text |
| `SemiBold18` | SemiBold | 0.0433 (4.33 %) | 18 | text |
| `SemiBold20` | SemiBold | 0.0481 (4.81 %) | 20 | text |
| `SemiBold22` | SemiBold | 0.0529 (5.29 %) | 22 | text |
| `SemiBold24` | SemiBold | 0.0577 (5.77 %) | 24 | text |
| `SemiBold28` | SemiBold | 0.0673 (6.73 %) | 28 | text |
| `SemiBold30` | SemiBold | 0.0721 (7.21 %) | 30 | text |
| `SemiBold32` | SemiBold | 0.0769 (7.69 %) | 32 | text |
| `SemiBold36` | SemiBold | 0.0865 (8.65 %) | 36 | text |
| `SemiBold40` | SemiBold | 0.0962 (9.62 %) | 40 | text |
| `SemiBold44` | SemiBold | 0.1058 (10.58 %) | 44 | text |
| `SemiBold46` | SemiBold | 0.1106 (11.06 %) | 46 | text |
| `SemiBold52` | SemiBold | 0.1250 (12.50 %) | 52 | values |
| `SemiBold58` | SemiBold | 0.1394 (13.94 %) | 58 | numbers |
| `SemiBold64` | SemiBold | 0.1538 (15.38 %) | 64 | numbers |
| `SemiBold84` | SemiBold | 0.2019 (20.19 %) | 84 | numbers |
| `SemiBold104` | SemiBold | 0.2500 (25.00 %) | 104 | numbers |
| `Bold18` | Bold | 0.0433 (4.33 %) | 18 | text |
| `Bold20` | Bold | 0.0481 (4.81 %) | 20 | text |
| `Bold24` | Bold | 0.0577 (5.77 %) | 24 | text |
| `Bold26` | Bold | 0.0625 (6.25 %) | 26 | text |
| `Bold28` | Bold | 0.0673 (6.73 %) | 28 | text |
| `Bold30` | Bold | 0.0721 (7.21 %) | 30 | text |
| `Bold34` | Bold | 0.0817 (8.17 %) | 34 | text |
| `Bold36` | Bold | 0.0865 (8.65 %) | 36 | text |
| `Bold52` | Bold | 0.1250 (12.50 %) | 52 | grades |
| `Bold70` | Bold | 0.1683 (16.83 %) | 70 | grades |
<!-- font sizes: end -->

Text fonts hold only what the app draws (owner, 2026-11-22): the letters A to Z and a to z, the digits, the space and `' ( ) + , - . / : > ? ~ ° · – …`, the punctuation the code and the mock pages use (parentheses, comma and period come from route names such as "Grosser Spalt (var. E)"; the question mark from a call sign where the route has no emergency number, the en dash from a time not known yet, `–:––`). Route names cannot be predicted, so the route tool folds accented letters to plain ones and rejects anything else the fonts lack (#84); `make check-fonts` fails on a string literal in `source/` outside this set, but for those never drawn, which it names with a reason: the FIT fields' names in the activity file and the sound moments' ids sent to the phone app, which hold `_` (#230). Number fonts hold the digits, `:`, `-`, `–` and the space; the 52 px one, which the flow's rows of figures share with the pages (owner, 2026-11-26), also `.` and the letters of "here" (`values`); grade fonts the box letters and digits (A to F with half steps such as `C/D`, `K1` to `K6` with `K3/4` and `K6+`, `R`, `W`, `E`).

The reference resolution is 416x416, the epix Pro (Gen 2) 47 mm's, in `resources/fonts/resolutions.json`: `resources/fonts/fonts.xml` gives each font's size there in pixels (the share times 416), and [`garmin-font-scaler`](https://github.com/wkusnierczyk/garmin-font-scaler) derives every other resolution's from it with [`ttf2bmp`](https://github.com/wkusnierczyk/ttf2bmp). Every supported resolution is a target (see [Devices](devices.md)): 280, 360, 390, 416, 454 and 466. The sizes by resolution, as the scaler writes them to `fonts.md` at the repository's root:

<!-- fonts.md: start -->
| Resolution | Shape |   Element    |                Font                 | Size |
| ---------: | :---- | :----------- | :---------------------------------- | ---: |
|  280 x 280 | round | Bold18       | BarlowSemiCondensedTabular bold     |   12 |
|  280 x 280 | round | Bold20       | BarlowSemiCondensedTabular bold     |   13 |
|  280 x 280 | round | Bold24       | BarlowSemiCondensedTabular bold     |   16 |
|  280 x 280 | round | Bold26       | BarlowSemiCondensedTabular bold     |   18 |
|  280 x 280 | round | Bold28       | BarlowSemiCondensedTabular bold     |   19 |
|  280 x 280 | round | Bold30       | BarlowSemiCondensedTabular bold     |   20 |
|  280 x 280 | round | Bold34       | BarlowSemiCondensedTabular bold     |   23 |
|  280 x 280 | round | Bold36       | BarlowSemiCondensedTabular bold     |   24 |
|  280 x 280 | round | Bold52       | BarlowSemiCondensedTabular bold     |   35 |
|  280 x 280 | round | Bold70       | BarlowSemiCondensedTabular bold     |   47 |
|  280 x 280 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |   70 |
|  280 x 280 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   11 |
|  280 x 280 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   12 |
|  280 x 280 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   13 |
|  280 x 280 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   15 |
|  280 x 280 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   16 |
|  280 x 280 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   19 |
|  280 x 280 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   20 |
|  280 x 280 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   22 |
|  280 x 280 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   24 |
|  280 x 280 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   27 |
|  280 x 280 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   30 |
|  280 x 280 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   31 |
|  280 x 280 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   35 |
|  280 x 280 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   39 |
|  280 x 280 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   43 |
|  280 x 280 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   57 |
|  360 x 360 | round | Bold18       | BarlowSemiCondensedTabular bold     |   16 |
|  360 x 360 | round | Bold20       | BarlowSemiCondensedTabular bold     |   17 |
|  360 x 360 | round | Bold24       | BarlowSemiCondensedTabular bold     |   21 |
|  360 x 360 | round | Bold26       | BarlowSemiCondensedTabular bold     |   22 |
|  360 x 360 | round | Bold28       | BarlowSemiCondensedTabular bold     |   24 |
|  360 x 360 | round | Bold30       | BarlowSemiCondensedTabular bold     |   26 |
|  360 x 360 | round | Bold34       | BarlowSemiCondensedTabular bold     |   29 |
|  360 x 360 | round | Bold36       | BarlowSemiCondensedTabular bold     |   31 |
|  360 x 360 | round | Bold52       | BarlowSemiCondensedTabular bold     |   45 |
|  360 x 360 | round | Bold70       | BarlowSemiCondensedTabular bold     |   61 |
|  360 x 360 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |   90 |
|  360 x 360 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   14 |
|  360 x 360 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   16 |
|  360 x 360 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   17 |
|  360 x 360 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   19 |
|  360 x 360 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   21 |
|  360 x 360 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   24 |
|  360 x 360 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   26 |
|  360 x 360 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   28 |
|  360 x 360 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   31 |
|  360 x 360 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   35 |
|  360 x 360 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   38 |
|  360 x 360 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   40 |
|  360 x 360 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   45 |
|  360 x 360 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   50 |
|  360 x 360 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   55 |
|  360 x 360 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   73 |
|  390 x 390 | round | Bold18       | BarlowSemiCondensedTabular bold     |   17 |
|  390 x 390 | round | Bold20       | BarlowSemiCondensedTabular bold     |   19 |
|  390 x 390 | round | Bold24       | BarlowSemiCondensedTabular bold     |   22 |
|  390 x 390 | round | Bold26       | BarlowSemiCondensedTabular bold     |   24 |
|  390 x 390 | round | Bold28       | BarlowSemiCondensedTabular bold     |   26 |
|  390 x 390 | round | Bold30       | BarlowSemiCondensedTabular bold     |   28 |
|  390 x 390 | round | Bold34       | BarlowSemiCondensedTabular bold     |   32 |
|  390 x 390 | round | Bold36       | BarlowSemiCondensedTabular bold     |   34 |
|  390 x 390 | round | Bold52       | BarlowSemiCondensedTabular bold     |   49 |
|  390 x 390 | round | Bold70       | BarlowSemiCondensedTabular bold     |   66 |
|  390 x 390 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |   98 |
|  390 x 390 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   15 |
|  390 x 390 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   17 |
|  390 x 390 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   19 |
|  390 x 390 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   21 |
|  390 x 390 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   22 |
|  390 x 390 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   26 |
|  390 x 390 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   28 |
|  390 x 390 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   30 |
|  390 x 390 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   34 |
|  390 x 390 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   38 |
|  390 x 390 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   41 |
|  390 x 390 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   43 |
|  390 x 390 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   49 |
|  390 x 390 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   54 |
|  390 x 390 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   60 |
|  390 x 390 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   79 |
|  416 x 416 | round | Bold18       | BarlowSemiCondensedTabular bold     |   18 |
|  416 x 416 | round | Bold20       | BarlowSemiCondensedTabular bold     |   20 |
|  416 x 416 | round | Bold24       | BarlowSemiCondensedTabular bold     |   24 |
|  416 x 416 | round | Bold26       | BarlowSemiCondensedTabular bold     |   26 |
|  416 x 416 | round | Bold28       | BarlowSemiCondensedTabular bold     |   28 |
|  416 x 416 | round | Bold30       | BarlowSemiCondensedTabular bold     |   30 |
|  416 x 416 | round | Bold34       | BarlowSemiCondensedTabular bold     |   34 |
|  416 x 416 | round | Bold36       | BarlowSemiCondensedTabular bold     |   36 |
|  416 x 416 | round | Bold52       | BarlowSemiCondensedTabular bold     |   52 |
|  416 x 416 | round | Bold70       | BarlowSemiCondensedTabular bold     |   70 |
|  416 x 416 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |  104 |
|  416 x 416 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   16 |
|  416 x 416 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   18 |
|  416 x 416 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   20 |
|  416 x 416 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   22 |
|  416 x 416 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   24 |
|  416 x 416 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   28 |
|  416 x 416 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   30 |
|  416 x 416 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   32 |
|  416 x 416 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   36 |
|  416 x 416 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   40 |
|  416 x 416 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   44 |
|  416 x 416 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   46 |
|  416 x 416 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   52 |
|  416 x 416 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   58 |
|  416 x 416 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   64 |
|  416 x 416 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   84 |
|  454 x 454 | round | Bold18       | BarlowSemiCondensedTabular bold     |   20 |
|  454 x 454 | round | Bold20       | BarlowSemiCondensedTabular bold     |   22 |
|  454 x 454 | round | Bold24       | BarlowSemiCondensedTabular bold     |   26 |
|  454 x 454 | round | Bold26       | BarlowSemiCondensedTabular bold     |   28 |
|  454 x 454 | round | Bold28       | BarlowSemiCondensedTabular bold     |   31 |
|  454 x 454 | round | Bold30       | BarlowSemiCondensedTabular bold     |   33 |
|  454 x 454 | round | Bold34       | BarlowSemiCondensedTabular bold     |   37 |
|  454 x 454 | round | Bold36       | BarlowSemiCondensedTabular bold     |   39 |
|  454 x 454 | round | Bold52       | BarlowSemiCondensedTabular bold     |   57 |
|  454 x 454 | round | Bold70       | BarlowSemiCondensedTabular bold     |   76 |
|  454 x 454 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |  113 |
|  454 x 454 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   17 |
|  454 x 454 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   20 |
|  454 x 454 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   22 |
|  454 x 454 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   24 |
|  454 x 454 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   26 |
|  454 x 454 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   31 |
|  454 x 454 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   33 |
|  454 x 454 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   35 |
|  454 x 454 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   39 |
|  454 x 454 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   44 |
|  454 x 454 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   48 |
|  454 x 454 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   50 |
|  454 x 454 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   57 |
|  454 x 454 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   63 |
|  454 x 454 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   70 |
|  454 x 454 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   92 |
|  466 x 466 | round | Bold18       | BarlowSemiCondensedTabular bold     |   20 |
|  466 x 466 | round | Bold20       | BarlowSemiCondensedTabular bold     |   22 |
|  466 x 466 | round | Bold24       | BarlowSemiCondensedTabular bold     |   27 |
|  466 x 466 | round | Bold26       | BarlowSemiCondensedTabular bold     |   29 |
|  466 x 466 | round | Bold28       | BarlowSemiCondensedTabular bold     |   31 |
|  466 x 466 | round | Bold30       | BarlowSemiCondensedTabular bold     |   34 |
|  466 x 466 | round | Bold34       | BarlowSemiCondensedTabular bold     |   38 |
|  466 x 466 | round | Bold36       | BarlowSemiCondensedTabular bold     |   40 |
|  466 x 466 | round | Bold52       | BarlowSemiCondensedTabular bold     |   58 |
|  466 x 466 | round | Bold70       | BarlowSemiCondensedTabular bold     |   78 |
|  466 x 466 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |  116 |
|  466 x 466 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   18 |
|  466 x 466 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   20 |
|  466 x 466 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   22 |
|  466 x 466 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   25 |
|  466 x 466 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   27 |
|  466 x 466 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   31 |
|  466 x 466 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   34 |
|  466 x 466 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   36 |
|  466 x 466 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   40 |
|  466 x 466 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   45 |
|  466 x 466 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   49 |
|  466 x 466 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   52 |
|  466 x 466 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   58 |
|  466 x 466 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   65 |
|  466 x 466 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   72 |
|  466 x 466 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   94 |
<!-- fonts.md: end -->

Regenerating them:

```sh
make font-sources   # fetch Barlow Semi Condensed from google/fonts and give it tabular figures (needs fontTools)
make fonts          # the bitmaps, fonts.md, fonts.sha256 and the two tables above (needs ttf2bmp and garmin-font-scaler)
make check-fonts    # check all of it against the configuration and source/Draw.mc (Python only)
```

`make font-sources` takes `BarlowSemiCondensed-SemiBold.ttf`, `BarlowSemiCondensed-Bold.ttf` and `OFL.txt` from [`google/fonts`](https://github.com/google/fonts/tree/60824dce48f7dd28fe7d65559f2da1f6e04e585b/ofl/barlowsemicondensed), `ofl/barlowsemicondensed/` at commit `60824dce48f7dd28fe7d65559f2da1f6e04e585b`, holds each to its SHA-256 in the `Makefile`, and runs `tools/tabular-figures.py` on the two weights: it points the digits at the font's own tabular figures and renames the family Barlow Semi Condensed Tabular. The results are `resources/fonts/BarlowSemiCondensedTabular-SemiBold.ttf` and `-Bold.ttf`; the same inputs give the same bytes. It then writes `source/DigitInk.mc` with `tools/digit-ink.py`: the left side of the number glyphs' ink, from the SemiBold's outlines, which keeps the ascent's numbers on pages 1 and 2 on the round screen (#109); `tools/tests/test_digit_ink.py` holds it to the TTF. `tools/tabular-figures.py` needs [fontTools](https://github.com/fonttools/fonttools) 4.60.2 or newer (the committed TTFs were made with 4.60.2), in a virtual environment on Apple's Python, as Homebrew's cannot bootstrap pip on macOS:

```sh
/usr/bin/python3 -m venv .dev/scratchpad/fonttools
.dev/scratchpad/fonttools/bin/pip install fonttools==4.60.2
make font-sources FONTTOOLS_PYTHON=.dev/scratchpad/fonttools/bin/python
```
 `make check-ttf2bmp` and `make check-garmin-font-scaler` check the two font tools, and `make install-ttf2bmp` and `make install-garmin-font-scaler` install them into `~/.local/bin`, as in Climber Time.

Barlow Semi Condensed is copyright 2017 The Barlow Project Authors and licensed under the [SIL Open Font License 1.1](https://openfontlicense.org), in `resources/fonts/OFL-BarlowSemiCondensed.txt`. Barlow Semi Condensed Tabular is a modified version under the same licence; Barlow declares no Reserved Font Name.

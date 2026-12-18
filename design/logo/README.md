# Ferrata's logo

One logo for the watch app, the phone app, the stores and the site (#264, the owner's picks of
2026-12-17): a mountain with two summits and the route up it, the mountain's ridge inset, from the
foot to the second summit, a dot at each end. Orange on the watch, rust (`#B04019`) everywhere else;
the site follows its own accent.

The SVGs here are generated: `python3 tools/logo.py` writes them all from one drawing in a 48-unit
box, and `tools/tests/test_logo.py` checks that the committed files, and the phone's drawables, are
what it writes. Change the drawing there, not here.

| File | Where | Colours |
|:-|:-|:-|
| `watch-ferrata.svg` | Ferrata's watch launcher icon (`tools/launcher_icon.py`, `make icons`) | bright `#FF6F3C` mountain, black route, no background; the drawing 1.2 times larger, the thicker route |
| `watch-demo.svg` | Ferrata Demo's watch launcher icon (the same) | bright `#FF6F3C` disc, black mountain, bright route (the thicker one); the drawing at 0.95 |
| `phone-play.svg` | The phone's launcher icon (`ic_launcher_foreground.xml` on `launcher_background`), Play's icon and feature graphic (`tools/play-graphics.py`), and Ferrata Demo's Connect IQ store icon (cover, `tools/store-graphics.py`) | rust ground, white mountain, rust route |
| `phone-mono.svg` | The phone's notification icon and themed icon (`ic_notification.xml`, `ic_launcher_monochrome.xml`) | one colour, the route and its dots cut out; Android tints it |
| `store-ferrata.svg` | Ferrata's Connect IQ store icon (cover, `tools/store-graphics.py`) | black ground, white mountain, rust route |
| `store-premium.svg` | Ferrata Premium's Connect IQ store icon (cover, `tools/store-graphics.py`) | `store-ferrata.svg` with the gold star in the top-right corner: the star's radius 0.19 of the edge, 0.02 of the edge from the top and right, no disc, so it stands on the black clear of the mountain (owner, 2026-12-18, as Rockits Premium's) |
| `watch-premium.svg` | Ferrata Premium's watch launcher icon (`tools/launcher_icon.py`, `make icons`) | `watch-ferrata.svg` with the Premium mark: a gold `#FFC42E` star on a black disc in the top-right corner, the star's radius 0.19 of the edge (#298). |
| `site-mark-light.svg`, `site-mark-dark.svg` | The product page's mark (inline in `docs/index.html`, which `tools/logo.py` writes too, in the site's `--accent`) | rust in light mode, `#ff7a4a` in dark mode, the route cut out, no background, cropped to the mountain |
| `favicon.svg` | The site's tab icon (`docs/favicon.svg`, which `tools/logo.py` writes too) | the mark, rust, `#ff7a4a` in a dark browser |

The route is drawn as designed (stroke 2, inset 3.2, dots of radius 2.2, in the 48-unit box) but on
the watch, whose icons are as small as 38 px: there it is thicker (stroke 2.8, inset 3.8, dots 2.7).
A vector drawable cannot mask, so the phone's one-colour icons take the cut-out as an outline,
`tools/logo.py`'s `outline()`, filled even-odd.

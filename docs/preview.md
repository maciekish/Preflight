# Previewing Preflight

These are simulations, not in-game captures. The renderer loads both
addons in TOC order under Lua 5.1, using SwicUI's test frames. It runs the
real checklist and panel code with synthetic bags and character data. No WoW
account, SavedVariables, local game files, desktop session or system fonts are used.
Rendering works offline after dependency installation. The [task icon key](task-icons.png)
is the single reviewed visual reference for the examples. Its checksum covers
both the PNG and the order of the entries. No icon files are distributed
with either addon. In game the addon uses the client's own item API.

## Rebuild the gallery

For a ready-made set, open the [Test and release workflow](https://github.com/maciekish/Preflight/actions/workflows/release.yml),
select a successful run and download **theme-previews** under Artifacts (kept for 30 days).
For CurseForge curate ten images, not the entire catalog. Lead with
`01-default-drawer.png`. Include the paired theme selector, a Settings view
showing customization, one bottom and one side dock, and a mix of full and
compact layouts. Identify simulations in the descriptions. Keep the original
game capture under docs/listing as the content reference.
The README's simulated preview comes from the same first PNG.

Use Python 3.12 and the matching SwicUI checkout beside Preflight. If they
aren't siblings, set `SWICUI_DIR` to the SwicUI repository root (not its addon
subfolder). From the Preflight repository:

```sh
python3.12 -m venv .venv
.venv/bin/python -m pip install -r tools/preview-requirements.txt
.venv/bin/python -B tools/preview.py --output /tmp/preflight-gallery --strict
```

Each of the 16 themes has clean and artistic versions (01–16 and 17–32).
Each version generates ten PNGs (320 total): the floating drawer,
collapsed bar, full window, settings, pack list, open theme selector and four
docked drawers. File names use the catalog order, theme and view, for example
`01-default-drawer.png` or `11-mage-left.png`. Use a fresh output folder when
comparing releases. Do not commit generated samples as game captures.

```sh
.venv/bin/python -B tools/preview.py --output /tmp/preflight-compact \
    --theme Default --theme Mage --view drawer --view window --zoom 1.5 --strict
```

- Repeat `--theme` (ID or English name) or `--view` to select several.
- Use `--view top`, `--view bottom`, `--view left` or `--view right` to isolate
  an edge. The bar sits flush with that edge of the image, with space on the
  opposite side. The simulator checks that the bar touches the corresponding
  edge of the screen and the panel meets the bar before framing the image.
- `--zoom` is the physical pixel count per design unit, from 1 to 4. The
  character's panel scale stays at 75%. The default, 2, is useful for review.
- Use `--locale enUS` for an all-English run. By default the Paladin example
  uses Polish and the Priest uses French. Item names come from the simulated
  English game client, independently of the selected addon language.
- `--strict` fails on horizontal text overflow. Inspect the samples for contrast,
  clipping, distracting artwork and misaligned controls. Run the Lua tests
  separately for motion, live swaps, interaction, persistence and scaling.

Default reproduces the listing's five outstanding checks and 8/13 count with
the current build's artwork and action controls. The nine class examples use
their own levels and supplies. Like any mock, the renderer approximates client
font hinting, alpha compositing and pixel snapping. Verify inside Forever
before attributing a one-pixel difference to the live renderer.

## Required visual checks

For every UI or theme change, render the full gallery with `--strict` and
inspect **every theme** in the full window, floating drawer and four docked
views. Compare to the previous build at normal size and enlarged. Check that
the drawer opens inward from each edge, the side rails keep their counts
upright, and no artwork competes with the title, count, gear or chevron.
Look for gaps, doubled borders, clipped text and poor contrast in both the
light and dark themes. A passing render alone is not a visual review.


## Updating the task icon key

Only needed when the example inventory changes. Use Forever's Item and
ItemSparse records (baseline 1.60.1.71427) and resolve the FileDataID using
the WoW community listfile. Add the item data, lowercase icon basename and
SHA-256 of its reviewed Blizzard 56 px JPEG to `tools/preview-items.json`.
Append the icon to `reference` if new. From the same virtual environment:

```sh
.venv/bin/python -B tools/preview.py --write-icon-key
.venv/bin/python -B tools/test_preview.py
```

Between those commands, visually check the key and store the printed digest
in `referenceSHA256`. Rerender the full gallery and review the diff. The
maintenance command uses `~/.cache/preflight-icons` (or `PREFLIGHT_ICON_CACHE`)
and downloads missing originals from render.worldofwarcraft.com. Only exact
SHA-256 matches are accepted. Regional servers can return different JPEGs for
the same request. Never replace a digest based solely on a download error.

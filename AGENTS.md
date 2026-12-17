# Preflight

A departure checklist for World of Warcraft: Forever. Read applicable
local coding rules and this guide. Use main unless explicitly directed otherwise.
After testing, update Maciej’s local PC automatically. Keep changes local
until he explicitly requests a release. Do not push, tag or upload before that.

## Boundaries

- SwicUI is a separate required addon. Keep host-specific rules, localization,
  inventory reads, saved data, artwork and takeoff behavior here. Change shared
  controls in SwicUI and run both suites. Never ship its folder in this ZIP.
- Never automate transactions. Require explicit row clicks, recheck the live
  interaction and quote, protect reserves, and honor the confirmation preference.
  Use the character bank and personal gold only. Never disenchant items.
  Test merchant and bank actions with simulated APIs, not real purchases.
- Keep per-character choices and legacy fields. A saved false is not a default.
  Do not count bank contents as carried. Verify thresholds against Forever, not
  Retail. Distinguish cold caches from real shortages and ready states.
- Update all seven languages together. Keep keys and format arguments aligned.
  Only use explicitly approved game captures in docs/listing.

## Mandatory verification

1. Reproduce bugs with a failing test first. Add meaningful positive and
   negative assertions for every new function, event handler and UI callback.
   Check state transitions and persistence, not only return values.
2. Put the SwicUI source checkout next to this one or set SWICUI_DIR to its
   repository root. From this root run `lua5.1 tests/check.lua` with luac5.1
   on PATH. It runs logic and UI tests and fails on uncalled TOC functions.
   Full call coverage is necessary, not a substitute for branch assertions.
3. Run `git diff --check` and the shared release tests
   `python3 -B "${SWICUI_DIR:-../SwicUI}/scripts/test_release.py"`.
   Keep CI pinned to a tested SwicUI release. Do not bypass failing gates.
4. Exercise all nine classes, profession boundaries and explicit opt-outs,
   pet food, active quests, pack overrides, unknown items, combat recovery,
   rest transitions and one-shot completion. For any UI or theme change,
   follow [the preview guide](docs/preview.md): render with `--strict` and
   visually compare every theme in the full window, floating drawer and
   docked top, bottom, left and right views. Test both layouts at several
   scales, long lists, edits, language switches and reopening mid-animation.
   Get an independent review.
   Report simulated tests separately from real Forever checks.

## Releases and installation

- Starting at 1.0.0 use major.minor.patch: breaking changes, compatible
  features and fixes respectively. Keep the public TOC version on local builds
  so peer checks never advertise unreleased versions. Use 2–4 distinct
  player-facing `Release-note:` lines across a release. Under 60 characters
  each, plain English, group related outcomes. No hashes, jargon, internal
  work or promises. Review the automatically generated What's changed.
- Preview the committed build with
  `python3 -B "${SWICUI_DIR:-../SwicUI}/scripts/release.py" vX.Y.Z --output /tmp/new-release-dir`.
  Validate one SwicPreflight/ folder and its required SwicUI dependency.
- Once publication is approved, a matching vX.Y.Z tag runs
  the test and release workflow. Main and pull requests test only. Verify the
  published ZIP. Set the required dependency separately on CurseForge.
- Back up prior builds outside AddOns before updating. Verify both addons
  through the client path. Never replace WTF data or close the running game.

## Project learnings

The TBC addon named Preflight owns Preflight/, PreflightDB, /pf and
/preflight. Keep our SwicPreflight package, frame names, character data
and /pflight command independent. Register /preflight and /pf only when free.

Keep lessons concrete. Test a skill unlock followed by disable, unlearn and
relearn. A completed list reopened with Hide completed must still show results.

Before release, follow [.agents/skills/preflight-vendors/SKILL.md](.agents/skills/preflight-vendors/SKILL.md) to verify vendor lookups and waypoint compatibility.

Use live merchant offers for transactions. A remembered price only supplies
an estimate. Test quick visits with a closed checklist and changed quantities.

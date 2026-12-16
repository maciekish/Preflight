---
name: preflight-vendors
description: Check or refresh Preflight vendor hints, Forever item IDs, QuestieDB integration and TomTom waypoint behavior for a new release.
---

# Verify vendor data before a release

1. Check [QuestieDB releases](https://github.com/Questie/QuestieDB/releases) for the current Forever build. Record the version tested. The original baseline is 1.1.15, contract 6. Review the [API](https://github.com/Questie/QuestieDB/blob/master/docs/api.md) before changing the contract. Use the installed database at runtime. Do not scrape or redistribute its contents.
2. Compare item IDs in Supplies.lua, Checklist.lua and Shopping.lua with the Forever items, including corrections. Spot-check Sweet Nectar (1708), arrows (2512), shot (2516), Rune of Teleportation (17031) and Rune of Portals (17032). Check new hints against actual vendors, not just item families. Do not label crafted items as sold without evidence.
3. In Vendors.lua check Item.vendors, Npc.friendlyToFaction, Npc.name and Npc.spawns. Inspect the ZoneDB numeric map pairs and overrides. Never execute the map strings. Use Forever coordinates once, convert percentages to fractions, compare world positions on the same continent and exclude hostile or unmappable vendors. Do not save NPC locations across sessions.
4. Test with and without each optional addon. Check both factions, continent changes, unavailable player coordinates, an unknown item and repeat clicks after moving. TomTom must only receive a temporary waypoint on an explicit arrow click. Missing addons mean a dim arrow with an installation hint. Incompatible data must produce a quiet update tip and stop further calls for the session. Verify the info icon still gives appropriate hints.
5. Run lua5.1 tests/check.lua with luac5.1 on PATH and the matching SwicUI checkout beside this repository. Verify both panel layouts in Forever when possible. For a field check on Alliance, compare the Goldshire inn with the Sweet Nectar tooltip and map pin. Distinguish simulated checks from in-game observations.

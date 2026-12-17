# Preflight guide

Install **SwicUI 1.5.0 or later** and **SwicPreflight** as separate folders inside the client's Interface/AddOns directory. For manual installs, download the [SwicUI Forever ZIP](https://github.com/maciekish/SwicUI/releases/latest) once and enable both addons. Restart the client for a new install. Left-click the gold compass on the minimap to toggle Preflight, or right-click for Settings. Drag to move it. Minimap button collectors may place it in their own menu and control its position. Hide or restore it in **Settings → Display → Minimap button**. The addon compartment and **/preflight** work even if the compass is hidden. Use **/pf** for short, or **/pflight** if another addon has claimed a shortcut.

- **Drawer layout** is on by default. Drag the compass bar to move it. The number shows completed / active checks, the gear opens Settings and the chevron expands or folds the list. Only outstanding tasks appear until you finish. As you pack, the drawer retracts toward the bar. Expand a cleared drawer to see the full checklist.
- **Settings → Display → Drawer layout** switches back to the floating window. Each layout remembers its own position. Release within 5 physical pixels of an edge or 12 of either screen centerline to snap. Snap to the top to open downward, or to the bottom to open upward. At either side, the bar becomes a vertical rail with completed checks above the total. Click its arrow to slide the list inward. Drag the rail away from the edge to restore the horizontal bar. Corners favor the top or bottom. A low floating bar opens upward if there is more room above it. Drag **Scale** in the Settings footer and release to apply 65–125% in 5% increments; right-click the slider to reset to 75%. Text and rules snap to the physical pixel grid.
- **Checklist** groups tasks by purpose with outstanding groups first. Hover for details, click to open the corresponding setting. Drag the sky to move the floating window. Click a heading to fold it. Scroll with the wheel, drag the gold thumb or click the rail. Folding hides rows without disabling them. Automatic reminders start expanded.
- **Settings** (**/pflight checks**) follows your class, level and professions. Use the search field at the top to find a name, purpose, profession or item ID, even inside folded groups. Escape or × clears the search and restores the folds. Click a section heading to collapse it. Under **Tradeskill**, expand a profession to see its tools, supplies and camp equipment. Each character remembers the parent and child folds independently. Shared tools have one switch shown in both places and a single alert. Click a row to switch it on or off. Click a gold number or pencil to change the target in place. Enter or the check saves and enables it; Escape cancels. Bag updates preserve your draft while the same target exists.
- **Pack list** (**/pflight pack**) accepts a pasted item link, an item dropped from a bag, an item ID or a cached item name. Enter an amount separately or prefix the link with e.g. **2x**. Try **2x [Reagent Bot]** or **2x 279950**. Adding the same item updates its target. Edit quantities in place without interrupting a new entry. Click the cross twice to remove. A personal entry takes precedence over the same individual suggestion; deleting it restores the suggestion.
- **/pflight reset** resets only the window position. Everything is saved separately for each character.

**Theme** changes the look of this character's panel immediately. Choose **Default** for the original sky, **Match my class** for automatic class colors or any of the 14 alternatives, including **Parchment** for a light background. Your theme never changes which supplies are checked.

**Settings → Display → Task icons** uses the game's own artwork. [See the icon key](task-icons.png). A green check marks completed tasks. Switch it off for the original exclamation points and checks.

**Talent build** appears once you unlock dual talents. **Automatic** follows the active slot. Select a named build to pack for that slot while playing another one. Preflight never changes your talents. Each slot can have its own switches and quantities for Class supplies, Drinking water and Pet food. Both inherit your existing choices until you customize them. Professions, town tasks and the Pack list are shared by the character. If you change builds during an edit, the unfinished amount is cancelled.

**Language** is the first group in Settings. Automatic follows the game language. Choose English, Deutsch, Español, Français, Polski, Português (BR) or Русский to override it per character. Item names, linked items and pet diets come from WoW in the client language. SwicUI supplies the [Inter](https://github.com/rsms/inter) font (static instance, 450) under the [SIL Open Font License](https://github.com/maciekish/SwicUI/blob/main/SwicUI/Media/Inter-OFL.txt).

## Town actions

Directions prefer an accessible seller of that item on your continent. If no seller is known, ordinary tradeable supplies such as potions and bandages can point to a friendly auctioneer instead. Availability and price depend on current listings. No auction is searched or purchased.

The buttons to the right of an item are directions, action and information, followed by the count. You only see relevant buttons. Dimmed actions still show a preview. Choose **Settings → Town → Confirm actions** to require a second click. Switching tabs or refreshing the list cancels a pending confirmation.

- **Sell junk** shows the total vendor value. **Stash reagents** uses your character bank. Neither action moves protected supplies, quest items or locked stacks. A stack that contains reserved items may need to be split by hand.
- **Repair all** spends personal funds, never guild funds. The price covers the merchant’s full repair service.
- **Buy** shows the item, amount and price. A click buys at most one permitted transaction, rounded up to a vendor bundle. A large shortage may take several clicks. Preflight checks the live offer again before spending. An upgrade notice appears only in the ammo purchase tooltip.
- **Disenchant soulbound items** lists candidates for enchanters. It cannot disenchant or destroy an item.

## Finding a vendor

Hover over the circled i on a missing item for a shopping hint. QuestieDB (contract 6) adds a name and coordinates when it knows a friendly seller. Install TomTom as well to get a separate arrow to the left of the i. Click it to set a temporary waypoint. Preflight never changes your destination automatically.

The nearest seller is measured in a straight line on the same continent. Stock, reputation and the route there can vary. Ammo directions find sellers of standard arrows or shot, not a particular grade. Use a personal item link to look for an exact item. A dim arrow explains missing addons. If the database is incompatible, the info tooltip suggests updates and Preflight stops querying it until reload.

## What counts

Leaving a resting area opens just the missing tasks. All clear means **no interruption**. Preflight stays quiet on flight paths, never interrupts solely because a pet's diet is unknown, skips duplicate reminders for a minute, defers during combat and waits for carried item data. When the last outstanding check clears on an open checklist, the takeoff animation plays once. An Alliance gryphon or Horde wyvern flies across the sky. The drawer folds back into its bar, or the floating window lifts away. Reopen at any time, even during takeoff. A new shortage re-arms the animation; opening an already completed list never triggers it. Settings and Pack list never auto-close. Disable **Auto-close when clear** to keep the finished list open. Showing reminders on arrival is opt-in.

- **Bank** looks for carried items the game marks as crafting reagents, not a historical deposit. **Junk** means sellable poor-quality items. Active supplies are protected; materials needed to feed a pet are reserved. Nothing moves automatically.
- **Ammo** counts usable rounds in all your bags. The target is the number of slots in your matching quiver or pouch times the stack size. A stack of 185 and another of 15 count as one full stack of 200, even in different bags. Bows and crossbows take arrows; guns take shot. Wands, thrown weapons and empty ranged slots are skipped. Without a specialty bag, turn on **Use a fixed ammo target** to choose your own count. Bank and ammo-slot duplicates never count.
- **Settings → Supplies → Wrong ammo type in bags** is on by default. It counts leftover arrows with a gun, or shot with a bow or crossbow, even if your refill check is off or already complete. Hover to see the stacks combined by item. Switching it off affects only this character.
- **Water** is never suggested to Warriors or Rogues. Druids skip the reminder by default when Feral has the most committed talent points. Balance, Restoration and tied or unspent builds keep it on. Current form doesn't matter. A manual choice takes priority. The check follows ordinary drink tiers, including equivalent conjured drinks and selected Forever foods. The endgame minimum is Morning Glory Dew. Hunters from level 10 need two pieces of food approved by the active pet's diet by default. Call a dismissed pet to verify it.
- **Gear** uses the lowest equipped durability. Free general slots, healing potions and a Hearthstone are available under Settings.
- **Class supplies** follow level unlocks, not proof of a particular learned spell. Switch off any you don't use. **Tools** follow learned trades, including Fishing. Equipped tools and equivalents like the Gnomish Army Knife count. Herbalism needs no portable tool. A required tool switches on once when you qualify. Turning it off sticks across skill gains, reloads and relearning a profession. The Gyromatic Micro-Adjustor normally unlocks at Engineering 175 (level 20). The only earlier exceptions are a learned [9-60 Battery Pack](https://www.wowhead.com/forever/item=274049) or [Hoof-Shaped Foot Pedal](https://www.wowhead.com/forever/item=269903) schematic at the requisite skill. The single Enchanting rod setting advances through Copper, Silver, Golden, Truesilver and Arcanite; better rods count. The thresholds follow the [Forever Enchanting guide](https://www.wow-professions.com/forever/enchanting-leveling-guide) and standard rod recipe progression, not the item's displayed level.
- **Camping** is opt-in. Search Settings for **campfire**. One **Camping** switch checks Simple Wood (default 2, adjustable) and one Flint and Tinder. Turning it on protects both full stacks from bank and junk advice. A previous opt-in and wood target carry over. Personal component targets take precedence without duplicate rows.
- **Profession camp gear** is optional under **Tradeskill**. Hover to see which items count. For example, a Fish Bowl check accepts a Fishing Rack or Fishing Hut when usable. Cooking kits, feasts and ovens serve different purposes. Use **Pack list** for exact items or personal extras. Carrying a bot doesn't mean a fire is available.
- **Food & drink slots** is an optional combined maximum under **Supplies** (default 4 when enabled). One stack uses one slot. Turn on **Include all consumables** to count flasks, potions and the rest of the consumable category against the same limit. Hover for a breakdown; Preflight points out merge opportunities without moving items.
- **Personal targets** count inventory stacks, not equipped gear or bank contents. Use an actual link or item ID for an uncached item.

## Verification

Run `lua5.1 tests/check.lua` with luac5.1 on PATH and the SwicUI source checkout at `../SwicUI` or `SWICUI_DIR`. This checks the rules, inventory reader, events and both layouts against simulated APIs, and checks that every compiled production function ran. See [the preview guide](preview.md) to regenerate the gallery and [AGENTS.md](../AGENTS.md) for release checks.

For an in-game check: enter an inn, leave with a shortage, fix it, and leave again. Verify the second exit is quiet. Check dragging at different UI scales, release outside the track, and open a folded profession by clicking a missing tool. Try a weapon swap, call a pet, adjust a target, and reload to check persistence.

References: [Forever UI source](https://github.com/Gethe/wow-ui-source/tree/forever/Interface/AddOns), [Forever item and spell data](https://www.wowhead.com/forever), [tool categories](https://wago.tools/db2/TotemCategory?build=1.60.1.71427).

## Upgrading from beta 1

Only follow these steps if you installed **maciekish’s Forever beta 1**. Skip them for a fresh install. The unrelated Burning Crusade addon also uses the name Preflight.

1. Quit WoW. Back up the Forever client’s AddOns and WTF folders.
2. Check `Preflight/Preflight.toc` for author `maciekish` and version `0.9.0-beta.1`. Only if both match, move that old folder outside AddOns. Install `SwicPreflight` alongside `SwicUI`.
3. For each character, open `_forever_/WTF/Account/<account>/<realm>/<character>/SavedVariables`. If `SwicPreflight.lua` does not exist, copy the old `Preflight.lua` to `SwicPreflight.lua`. In the copy only, change the leading assignment from `PreflightDB =` to `SwicPreflightDB =`. Leave the rest unchanged.
4. Leave account-wide files and other game clients alone. Restart WoW and check your pack list.

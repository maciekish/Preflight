# Preflight - Always ready

**Just hopped on a wyvern and realized you forgot your ammo?**

Preflight gives you a chance to stock up before you leave town in World of Warcraft: Forever. You choose what to check, how much to carry and when to be reminded, separately for each character.

By default, the checklist opens as you approach a flight master, head out of a capital or leave a resting area. You can switch each reminder off separately. If you’re ready, it stays closed. Automatic reminders wait until combat ends and won’t repeat within a minute. You can open the checklist yourself during combat. Prefer to check for yourself? Turn off automatic reminders and type `/preflight` whenever you like.

Sleeping bags and campfires are quiet by default. Preflight remembers the sleeping bag or Welcoming Campfire aura during a rest, not the long-lasting buffs you take away. In dungeons and raids it skips rest reminders even when the game hides your auras. To use your usual arrival and departure settings there too, turn on **Settings → Display → Camp reminders**.

Taking the junk with you? **Right-click the task icon on the left** to snooze it for 10 minutes, this trip or until logout. A gold tick counts toward readiness without changing your bags or targets. Click the drawer count or the status under the window title to undo.

![Default drawer preview with five remaining checks](docs/default-drawer.png)

*Simulated preview. Compare 16 pairs under **Settings → Theme**, from your class and faction to Winter Veil. Pick the clean look on the left or the illustrated frame on the right. Changes appear immediately.*

## What it checks

- **In town:** repairs, free bag space, junk to sell, plus spare materials and other classes’ spell reagents to bank.
- **Supplies:** drinks, potions, class reagents and food your last called pet can eat, even while you fly.
- **Ammo:** how many full stacks you have across all your bags, plus any mismatched ammo, quivers or ammo pouches.
- **Professions:** tools, fishing gear, camp supplies and soulbound items you can disenchant.
- **Camp:** your Cozy Sleeping Bag appears on the checklist when the game confirms you own it; a bag in your personal bank still needs to be packed. You can turn this check off.
- **Your own pack list:** drop in an item from your bags or paste a link and set the quantity you want.
- **Preflight updates:** a brief login notice shows a newer version reported by other players. Click for a copyable CurseForge link. It never affects readiness.

## While you’re in town

The drawer opens silently when a vendor stocks a supply you’re missing. It closes when you’ve cleared those checks or leave the vendor. If you opened it yourself, it stays open. Nothing is bought automatically.

Hover over a dim action button to see what to buy, bank or sell. At a vendor you can sell junk, repair gear and restock supplies. The line below each action shows the total you’ll pay or receive. Preflight picks the best ammo you can use from that vendor. An amber **!** in the purchase tooltip means it’s an upgrade. At the bank you can stash spare reagents.

**Sell unusable gear** is separate from gray junk. It lists white weapons and armor your class can never equip. A low-level Hunter keeps mail, and a Paladin keeps plate. Not having trained a weapon yet never makes it a sale candidate. Review the items and total before clicking at a merchant.

At your personal bank, click **Wrong ammo type in bags** to stash mismatched ammo and spare quivers or pouches. Once the equipped bag is empty, hover to check the next step. The button offers to swap it for the largest known matching bag you can use in the bank, or to stash it if none is available. Click the ammo row to load matching ammo into the equipped bag up to your target. Review and click each step separately. Preflight never binds a new bag for you or uses the account bank.

Waylaid Crates count as reagents, not consumables. Hover over the reagent row to see which crates to fill, what to craft first using your learned recipes, and which crates to bank for later. Preflight keeps the recommended bundles and their ingredients out of the stash action. It never crafts or fills a crate for you.

**Drinking water:** when the recommended drink changes, any remaining stock of the previous tier still counts. If you have 3 of 4, you only need one more. Restock suggests the new drink in the vendor’s bundle size. Adding weaker water won’t increase the carryover. Non-Mages can also use any conjured water they’re high enough to drink.

Mages can click the spell beside **Conjure Water** or **Conjure Food** to cast their highest learned rank once. Both targets are adjustable.

A price with **≈** is an estimate. Preflight remembers the last price for your supplies and recalculates the total as you pack. Repair estimates include damaged gear in your bags. A live merchant quote always wins.

Nothing is bought, sold, repaired or deposited without a click. Prefer a second click? Turn on **Settings → Town → Confirm actions**. Disenchanting is a reminder only.

Hover over **ⓘ** for a vendor tip. With [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) and [TomTom](https://www.curseforge.com/wow/addons/tomtom), click the **arrow** to mark the nearest known seller on your continent. For **Arrows** and **Shot**, hover over the arrow itself when a seller is known. **Repair gear**, **Sell junk** and **Bank reagents** have their own arrows to a repairer, merchant or banker. If no seller is known for a tradeable supply, the arrow can point to a nearby auctioneer instead. Both addons are optional. Hover over a dim arrow to see what’s missing.

With dual talents, **Settings → Talent build** follows your active build or lets you prepare for another one without switching. Class supplies, pet food and water can have different targets for each build.

The gear opens a separate window for settings and your pack list. Pick a category on the left or search across all settings. Theme names sit on a sample of their own header art. Turn on **Settings → Theme → Use global theme** to follow the last theme picked in any compatible SwicUI addon. Turn it off to restore Preflight’s own theme.

Hover over the bar to peek at the checklist. Move away to close it or click the chevron to keep it open. Prefer click-only? Turn off **Settings → Display → Expand on hover**.

To keep just one item, right-click the task icon on a sale or banking row and choose **Keep an item**. Choose a snooze duration or **Always ignore**. Undo permanent exceptions in **Settings → Town → Ignored items**.

**Settings → Supplies → Min / max targets** is off by default. Turn it on to warn below one amount and restock to another. For example, warn below 600 arrows but buy up to 2,800. Turning it off restores your original targets.

Set bag limits under **Town** and **Supplies**. The defaults leave half your general bag space free and allow eight slots for consumables. Choose a reminder chime or silence it under **Sound**.

Completed tasks get a green check over their game icon. Prefer the original symbols? Turn off **Settings → Display → Task icons**. Click a reminder to change its setting. Drag the drawer to any edge. It opens down from the top, up from the bottom or inward from a slim side rail. You can also use a floating window, adjust the scale and hide the minimap button.

## Installation

Download the **Forever ZIP** for [Preflight](https://github.com/maciekish/Preflight/releases/latest) and [SwicUI](https://github.com/maciekish/SwicUI/releases/latest). Extract the `SwicPreflight` and `SwicUI` folders side by side in `_forever_/Interface/AddOns`, then restart the game. Use SwicUI 1.11.0 or newer for shared themes and animated settings pages.

Upgrading from the first Forever beta? [Move your settings first](docs/guide.md#upgrading-from-beta-1).

Type `/pf` or `/preflight` to open your list. If another addon already uses either command, `/pflight` still works. Left-click the compass for the checklist or right-click for settings. Use `/pflight checks` to search settings and `/pflight pack` to edit your pack list.

Available in English, Deutsch, Español, Français, Polski, Português (BR) and Русский. With SwicUI 1.12.0 or newer, **Settings → Language** changes the language for all compatible addons on this character.

[Detailed guide](docs/guide.md) · [Report a problem](https://github.com/maciekish/Preflight/issues)

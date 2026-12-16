# Preflight - Always ready

**Just hopped on a wyvern and realized you forgot your ammo?**

Preflight gives you a chance to stock up before you leave town in World of Warcraft: Forever. You choose what to check, how much to carry and when to be reminded, separately for each character.

By default, the checklist opens when you leave a resting area and only shows what still needs doing. If you’re ready, it stays closed. It waits until combat ends and won’t repeat the same reminder within a minute. Prefer to check for yourself? Turn off automatic reminders and type `/preflight` whenever you like.

![Preflight in WoW Forever showing repairs, reagents and supplies still to pick up](docs/listing/preflight.jpg)

## What it checks

- **In town:** repairs, free bag space, junk to sell and crafting materials to bank.
- **Supplies:** drinks, potions, class reagents and food your current pet can eat.
- **Ammo:** how many full stacks you have across all your bags, plus any leftovers of the wrong type.
- **Professions:** tools, fishing gear, camp supplies and soulbound items you can disenchant.
- **Your own pack list:** drop in an item from your bags or paste a link and set the quantity you want.

## While you’re in town

Hover over a dim action button to see what to buy, bank or sell. At a vendor you can sell junk, repair gear and restock supplies. Preflight shows the price and picks the best ammo you can use from that vendor. An amber **!** in the purchase tooltip means it’s an upgrade. At the bank you can stash spare reagents.

Nothing is bought, sold, repaired or deposited without a click. Prefer a second click? Turn on **Settings → Town → Confirm actions**. Disenchanting is a reminder only.

Hover over the **ⓘ** for a vendor tip. With [QuestieDB](https://www.curseforge.com/wow/addons/questiedb) and [TomTom](https://www.curseforge.com/wow/addons/tomtom), click the **arrow** beside it to mark the nearest known seller on your continent. Both addons are optional. Hover over a dim arrow to see what’s missing.

Click a reminder to change its setting. Use the compact drawer or a floating window, adjust the scale and hide the minimap button if you prefer.

## Installation

Download the **Forever ZIP** for [Preflight](https://github.com/maciekish/Preflight/releases/tag/v0.9.0-beta.2) and [SwicUI](https://github.com/maciekish/SwicUI/releases/latest). Extract the `SwicPreflight` and `SwicUI` folders side by side in `_forever_/Interface/AddOns`, then restart the game. SwicUI 1.3.0 or newer is required.

Upgrading from the first Forever beta? [Move your settings first](docs/guide.md#upgrading-from-beta-1).

Type `/pf` or `/preflight` to open your list. If another addon already uses either command, `/pflight` still works. Left-click the compass for the checklist or right-click for settings. Use `/preflight checks` to search settings and `/preflight pack` to edit your pack list.

Available in English, Deutsch, Español, Français, Polski, Português (BR) and Русский.

[Detailed guide](docs/guide.md) · [Report a problem](https://github.com/maciekish/Preflight/issues)

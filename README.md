<p align="center">
  <img src="Media/enchanter_icon.png" width="140" alt="Enchanter icon">
</p>

<h1 align="center">Enchanter</h1>

<p align="center">
  Never miss another enchant request in trade chat.
</p>

<p align="center">
  <img src="Media/enchanter_banner.png" width="100%" alt="Enchanter banner">
</p>

## About

**Enchanter** is a lightweight addon for WoW Classic Era and WoW Forever for players offering enchanting services. It watches chat for players looking for an enchanter, matches their requests against recipes you actually know, and helps automate responding, material requirements, invitations, and trade history.

- **Version** 1.7.2 by Milestorme
- **Classic Era** 1.15.9 (11509)
- **WoW Forever** 1.60.1 (16001)
- **Original Author:** Vyscî-Whitemane

## Features

- **Smart request detection** — recognizes generic requests such as "LF Enchanter", specific enchants, multiple enchants in one message, abbreviations, and configurable aliases.
- **Recipe scanning** — `/ec scan` stores your known Enchanting recipes and their material requirements. You only need to scan again after learning new recipes.
- **Automatic whispers** — can ask generic requesters what they need and respond when their follow-up matches an enchant you know.
- **Material links** — replies can include required materials using clickable WoW item links.
- **Multiple enchant matching** — can recognize and respond to multiple requested enchants in the same conversation.
- **Custom enchant aliases** — customize matching terms for every enchant. New default aliases are merged without deleting aliases you added yourself.
- **Auto-invite option** — optionally invite a customer after a valid enchant request is recognized.
- **Blacklist support** — ignore specific players entirely.
- **Delay options** — configurable whisper and invite delays.
- **Anti-spam cooldowns** — prevents repeatedly contacting the same player.
- **Manual rejection cooldowns** — configurable phrases such as "sorry i dont have that" can place a customer on a longer cooldown after you manually decline their request.
- **Persistent listening state** — if Enchanter was listening when you logged out, it automatically resumes the next time you log in and confirms that it is enabled.
- **Lifetime statistics** — keeps lifetime trade and gold totals separately from the rolling journal history.
- **In-game options panel** — `/ec config` opens the full settings UI.

## Enchanter Journal

Version 1.6.8 adds a full in-game **Enchanter Journal** for completed enchanting work.

The Journal keeps the **latest 1,000 completed enchant trades** and records:

- Date and time
- Player
- Enchant performed
- Gold made

Player names use their normal **WoW class colour** when the player's class was captured with the trade.

The journal requires a trade completion message and evidence of an enchant. Both tipped and free enchants are supported. A completed enchant with no tip is stored as **0c**, while tipped trades record the gold received. Old entries are automatically pruned after 1,000 trades so SavedVariables remain manageable.

Lifetime totals are stored separately, so pruning old Journal entries does not reduce your lifetime statistics.

Use `/ec history` or **Middle Click** the minimap button to open the Journal.

## Minimap Button

Enchanter includes a draggable minimap button with quick access to its main functions:

- **Left Click** — Start/Stop listening
- **Middle Click** — Open Enchanter Journal
- **Right Click** — Open Options
- **Shift + Left Click** — Scan enchanting recipes

The tooltip also shows Enchanter's current listening and recipe status.

## Installation

1. Exit WoW and download the Enchanter 1.7.2 ZIP. The same package works for both clients.
2. Extract/rename the folder to `Enchanter` if necessary and place it in `Interface/AddOns/`, so the path is `Interface/AddOns/Enchanter/Enchanter.toc`.
3. Keep all three TOC files together. If upgrading from an earlier 1.7.2 build, replace the old Enchanter folder to remove the previous Forever manifest. Start WoW and check the client shown in the Enchanter login message.

## Commands

| Command | Description |
|---|---|
| `/ec test superior int offhand` | Preview recipe matches and materials locally, without sending a whisper or invite |
| `/ec recipes` | List scanned enchants |
| `/ec scan` | Scan and store your known enchant recipes; scan again after learning new recipes |
| `/ec start` | Start monitoring chat for enchant requests |
| `/ec stop` | Stop monitoring chat |
| `/ec history` | Open the Enchanter Journal |
| `/ec summary` | Show earnings/trade summary |
| `/ec config` | Open the settings panel |
| `/ec debug` | Toggle debug messages |
| `/ec reset` | Reset settings to defaults |
| `/ec about` | Show usage information |

`/e` and `/enchanter` also work as command aliases for `/ec`.

## Getting Started

1. Log in on your enchanter and open the Enchanting profession.
2. Clear filters, expand every category and run `/ec scan` on each enchanter after updating.
3. Run `/ec start` to begin watching chat.
4. Optionally run `/ec config` to customize request patterns, aliases, blacklist, auto-invite, delays, and cooldowns.

Your scanned recipes and listening state persist between sessions. You normally only need to scan again after learning another enchant.

## Compatibility

English clients only. Options preloads 178 equipment patterns on Forever and 131 on Classic Era. You can edit patterns before learning recipes. The character scan determines which enchants can trigger replies. Classic Era keeps realm-qualified names. Forever keeps full character names. Open your own Enchanting window, clear filters, expand all categories and run `/ec scan`. Check `/ec recipes` for the list, including newly discovered equipment enchants. Matching is immediate. Both clients have separate predefined lists of editable auto-invite phrases. Saved recipes and scans cannot add entries to either Options list. Unlisted recipes can appear in /ec recipes without triggering automatic replies. A successful scan replaces your list with the visible enchants.

## Recipe references

[Forever equipment recipes](https://wowforeverclasses.com/articles/enchants-by-slot-wow-forever) and [slot and effect guide](https://eternadex.com/en/verzauberungen/). Edit aliases in Options and use `/ec test` to check your known recipes.

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for the full version history.

## Credits

- **Original Author:** Vyscî-Whitemane — creator of the original Enchanter addon and its core chat parsing/options foundation.
- The Classic Era release added updated Classic compatibility, smarter matching and aliases, material responses, persistent statistics, trade tracking, the Enchanter Journal, minimap integration, and additional automation/QoL features.


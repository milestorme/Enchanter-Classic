# Enchanter changelog

## 1.7.2

### Classic Era and WoW Forever

- One package now detects Classic Era 1.15.9 and WoW Forever 1.60.1 automatically.
- Classic Era keeps realm-qualified player names and supports short names in the blacklist. Forever keeps each player's full first and last name.
- Renamed the Forever manifest to `Enchanter-Forever.toc`. The Classic Era manifest and standard fallback are unchanged.

### Auto-invite patterns

- Options shows 131 predefined enchant patterns on Classic Era and 178 on Forever. The lists share 119 enchants. Classic Era has 12 exclusive entries and Forever has 59, including necklace and off-hand enchants.
- You can edit aliases before learning a recipe. Neither saved recipes nor scans add entries to the Options list.
- Automatic replies and invitations require a matching enchant your character knows. On Forever, only the configured phrases trigger matches.
- Improved rank and numeric matching for multi-enchant requests. On Forever, generic boot speed requests match Speed. Requests for Minor Speed must specify the lower rank.
- Preserved custom aliases, settings and trade history.

### Recipe scanning and performance

- Run `/ec recipes` to list scanned enchants. Use `/ec test <request>` to preview matches and materials without whispering or inviting anyone.
- Scanning reads English equipment recipes and reagents from the profession window. An empty or unstable scan keeps the previous recipe list.
- Indexed aliases and spell IDs, cached reagent data during retries and deferred creation of recipe fields until Options opens.

### Fixes

- Debug mode suppresses automatic whispers and invitations. Pausing or declining a request cancels pending responses.
- The journal requires trade completion and an enchant signal. Cancelled trades and previously enchanted items no longer generate false sales. The journal uses the final offer, including zero tips.
- Fixed saving and resetting Options fields. Isolated the bundled minimap libraries to prevent conflicts with other addons.

**After updating**, open Enchanting, clear filters, expand all categories and run `/ec scan` on each enchanter.

## 1.7.1

- Fixed multi-enchant requests only responding to one enchant when another valid alias came from updated/custom Options data.
- Known recipes now compile their current configured aliases every load instead of relying on alias data saved by the last `/ec scan`.
- Prevented duplicate recipe mappings when multiple aliases normalize to the same phrase.
- Requests such as "LF +7 agi gloves and minor speed to boots" can now match and send materials for both known enchants.
- Fixed numeric enchant requests falsely matching a lower/generic enchant you actually know.
- A request such as "+9 strength to bracer" will no longer match the plain "Strength bracer" alias and trigger an invite when Superior Strength is unknown.
- Numeric requests now require the matching numeric recipe alias before Enchanter can whisper or auto-invite.

## 1.7.0

- Fixed material whispers being missing for some enchants when reagent item links were not cached.
- Material scanning now always uses the reagent API name/count as a fallback.
- Clickable reagent links are still used when available, and later scans can upgrade uncached links automatically.

## 1.6.9

- Fixed specific requests for enchants you do not know incorrectly falling through to the generic LF Enchanter whisper.
- Enchanter now checks the full configured Classic enchant alias list before sending the generic "What enchant you looking for?" response.
- Specific known enchant + recipe known: normal enchant/material response. Specific known enchant + recipe unknown: no automatic reply. Generic LF Enchanter only: generic prompt.
- Audited all 131 Classic Era enchant alias entries.
- Fixed incorrect aliases for Mighty Spirit (+20 Spirit), Mighty Intellect (+22 Intellect), and 2H Weapon – Agility (+25 Agility).
- Removed previously shipped incorrect numeric aliases from SavedVariables.
- Preserved existing user-created custom aliases.
- Checked alias generation for incorrect values, conflicts, and unsafe matches.

## 1.6.8

- Fixed tipped enchant trades sometimes being journaled as 0c when the zero-tip fallback ran before WoW updated the player's wallet.
- Added a login status message when Enchanter is enabled and listening.
- The status message is only shown on an actual character login, not on `/reload`.
- Journal now records each customer's class and displays their name using the standard WoW class colour.
- Fixed zero-tip completed enchant trades not always appearing in the Journal; completed trades are now logged even when no gold is given.
- Added the Enchanter Journal: a dedicated trade-history window showing date/time, player, enchant and gold made.
- `/ec history` now opens the Journal instead of printing session history to chat.
- Middle-clicking the minimap button now opens the Journal; recipe scan remains on Shift + Left-click and `/ec scan`.
- Expanded rolling enchant trade history from 200 to the latest 1,000 completed trades.
- Completed enchant trades with no tip are now retained in the Journal as 0c instead of being omitted.
- Lifetime trade and gold totals remain independent of Journal pruning.

### Alias audit correction

- Audited all 131 Classic Era recipe entries and their shipped/generated aliases.
- Corrected Mighty Spirit numeric aliases to +20 Spirit.
- Corrected Mighty Intellect numeric aliases to +22 Intellect.
- Corrected 2H Weapon - Agility numeric aliases to +25 Agility.
- Added a narrow SavedVariables migration that removes only the bad +9 aliases shipped for those three recipes while preserving user-created aliases.
- Verified generated aliases are derived only from each recipe's own name/slot and do not invent numeric values.

## 1.6.7

- Remade the Enchanter icon as a proper WoW TGA texture in Media/.
- Added the icon to the TOC with IconTexture so WoW uses it as the addon icon.
- The LibDataBroker/LibDBIcon minimap button now uses the same shared addon icon texture.
- Added a proper LibDataBroker/LibDBIcon minimap launcher with saved position.
- Left-click toggles request listening Start/Stop.
- Shift + Left-click or Middle-click starts a recipe scan.
- Right-click opens Enchanter options.
- Added minimap tooltip showing listening state, known enchant count, scan state and controls.
- Added shared Start/Stop helpers so slash commands and minimap controls use the same state logic.

## 1.6.6


### LF Enchanter Improvements

- Removed the automatic no-enchant reply for unmatched customer requests so misspellings and shorthand can be handled manually.
- Added configurable manual no-enchant phrases and a configurable manual rejection cooldown.
- Added outgoing-whisper detection so using a configured rejection phrase places that customer on the longer LF Enchanter cooldown.
- Kept the normal LF Enchanter anti-spam cooldown separate from the manual rejection cooldown.

### Enchant Matching

- Expanded default aliases across the Classic Era enchant list to recognize more natural player shorthand and common stat/slot wording.
- Added upgrade-safe alias merging: new built-in aliases are merged into SavedVariables without deleting aliases users have added themselves.
- Duplicate aliases are filtered case-insensitively during the merge.

### Options

- Widened the Search Patterns label column so longer option names and notes are no longer cut off.
- Kept the overall row width within the existing options panel by resizing the corresponding input fields.

## 1.6.5


### Fixed

- Fixed LF Enchanter generic phrase detection so configured phrases are actually used.
- Fixed phrases such as “any enchanters online” not triggering auto-whispers.
- Fixed a trade tracking race condition that could allow delayed callbacks from an earlier trade to interfere with a newer trade.
- Improved trade isolation so gold/enchant history is associated with the correct completed trade.

### Cleanup

- Removed obsolete TBC/Surefooted/NetherRecipes code from the Classic Era build.
- Removed unused tradeBothAccepted tracking code.
- Removed abandoned/commented-out Options code.
- Cleaned up unused and redundant code discovered during the audit.
- Verified the Classic enchant database for duplicate recipe entries.
- Checked addon structure, scanning, chat matching, whisper/invite handling, trade tracking, history and options logic.
- Fixed minimap launcher visibility by clearing stale hidden state and explicitly showing the LibDBIcon button.
- Added native WoW AddOn Compartment support using the same Enchanter icon.
- Added a `PLAYER_LOGIN` recovery check for minimap initialisation.

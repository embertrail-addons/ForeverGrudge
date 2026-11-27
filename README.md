# Forever Grudge

Forever Grudge remembers who killed you in world PvP in World of Warcraft Forever, and warns you about players you put on your list: gankers, ninja looters, players who insult or grief, scammers. Enemies can be targeted and marked with one click.

**Current version: 0.1.0** (first release, not yet checked in the real client).

## What it does

- **Killers:** after a world PvP death, the probable killer is saved with class, race, level, guild, zone, subzone, map position, date and time, and counted. The window shows your nemesis, your most dangerous zone and hour, and ganks (killer 5+ levels above you or "??").
- **Watchlist:** put any player on the list, from either faction, with a reason (Ganker, Ninja looter, Insults, Griefing, Scam, Other) and a note. Right-click a player (portrait, nameplate target, chat name, group or raid member) and choose **Forever Grudge**, or use `/fg add`.
- **Warnings** with sound, at most once per player every 5 minutes:
  - a listed player or a repeat killer comes into view (nameplate, target, mouseover),
  - joins your group or raid, or invites you,
  - whispers you, writes in a chat channel, or opens a trade with you.
- **Chat tag:** chat lines from listed players start with a red `[!]`.
- **Tooltip:** player tooltips show kills, reason and note.
- **Target + skull:** a warning about an enemy shows a button that targets the player and marks them with a skull. A key binding does the same for the last warned player (Key Bindings -> AddOns -> Forever Grudge).

## Limits on WoW Forever

- **The killer is a probable guess.** WoW Forever does not let addons read the combat log. Forever Grudge watches visible hostile players who have you targeted while you lose health. A player who only watched you die to a mob is not counted. When several players were involved, the death is marked "(?)" and the others are listed. `/fg undo` or right-click -> **Wrong guess** removes a death.
- **Enemy nameplates should be on** (default key V), otherwise approaching players are only noticed when you target them or hover over them. Stealthed players cannot be seen.
- **Marking needs your click or key.** WoW Forever does not let addons set raid marks themselves. In combat the button cannot change to a new player until the fight ends; the key binding then still targets the last player it was set to. Marks are only visible to your group if you are the leader or an assistant.
- **Class, race and level** are only known for players you saw (nameplate, target, mouseover, group). Players 10+ levels above you show level "??".
- Deaths are only recorded in the open world, not in dungeons, raids or battlegrounds.

## Commands

| Command | |
| --- | --- |
| `/fg` | open or close the window (also `/fgrudge`) |
| `/fg add [Name] [ganker\|ninja\|insult\|grief\|scam\|other] [note]` | put a player, or your target, on the list |
| `/fg remove [Name]` | take a player, or your target, off the list |
| `/fg note Name text` | change the note (no text clears it) |
| `/fg undo` | remove the last recorded death |
| `/fg sound\|nearby\|group\|chat\|tag\|killers\|deaths on\|off` | settings (German `an`/`aus` work too) |
| `/fg killers 3` | killers warn from this many kills (default 2) |
| `/fg lang de\|en\|auto` | language |
| `/fg test` | show an example warning |
| `/fg selftest`, `/fg problem` | diagnostics for bug reports |

## Data

Saved in `ForeverGrudgeDB` (account-wide, per realm), so all your characters share the list. Only listed players and killers are saved; other players are remembered only for the session. Nothing is sent to other players.

## Install

Extract the ZIP so that `Interface/AddOns/ForeverGrudge/ForeverGrudge.toc` exists, then restart WoW. The addon targets Forever 1.60.1 (interface 16001). English and German are available.

## Development

```
lua5.1 tests/run.lua
python -m unittest discover -s tests -p "test_*.py"
python scripts/package.py
```

The tests include a guard that keeps combat log access and addon-set raid marks out of the code, both forbidden on WoW Forever.

[Source and issues](https://github.com/embertrail-addons/ForeverGrudge)

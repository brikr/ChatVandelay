# Chat Vandelay

Export and import your chat settings between characters, for WoW Forever and retail. It replaces copying `chat-cache.txt` from one character's WTF folder to another.

It copies what the client keeps in `chat-cache.txt`:

- **Tabs**: all 10 chat windows' names, whether each is open, docked (and in which order) or floating, locked, interactable, and their background color and opacity
- **Filters**: the message types (Say, Guild, Loot, ...) and channels each tab shows
- **Font size** of each tab
- **Chat colors** (optional): the color of each chat type and channel, and which ones color names by class
- **Window positions** (optional): where floating windows sit and their size
- **Custom channels** (optional): joins custom channels the source character was in

Loading a profile writes the settings through the game's own chat APIs and then reloads the UI, so the game rebuilds the tabs exactly as it does at login.

## Usage

On the character to copy from, open `/cv` and click **Save current**. On the other character, select the profile and click **Load** (or double-click it).

Profiles are saved account-wide, so this works for any character in the same install. Forever and retail are separate installs: there, click **Export** to get a text string, copy it, and use **Import** on the other side.

## Commands

- `/cv`: open the window
- `/cv save [name]`: save this character's chat settings (default name: `Character-Realm`)
- `/cv load <name>`: apply a saved profile (asks first, then reloads the UI)
- `/cv delete <name>`, `/cv list`
- `/cv export [name]`: show an export string for a profile, or for the current settings
- `/cv import`: paste an export string, then apply it or save it as a profile

## Limitations

- The main chat window's position and size are set by Edit Mode on retail, not by the chat settings, so they aren't copied.
- Channel numbers (`/1`, `/2`, ...) follow join order. Missing custom channels are joined in the source character's order, but channels you're already in keep their numbers. Password-protected channels can't be joined.
- The combat log's own filters (the Combat Log tab's settings) are stored by the Blizzard_CombatLog addon, not in the chat settings, so they aren't copied.
- Whisper tabs that pop out per conversation are temporary and aren't copied.

## Development

Mirror the addon into the game's AddOns folder and keep it synced while you edit:

```bash
powershell -ExecutionPolicy Bypass -File scripts/watch.ps1 -Flavor forever
powershell -ExecutionPolicy Bypass -File scripts/watch.ps1 -Flavor retail
```

`-Flavor` picks `_forever_` (the default) or `_retail_` under `-WowPath` (default `C:\Program Files (x86)\World of Warcraft`). Pass `-AddOnsPath "<path>\Interface\AddOns"` to target a folder directly. It deploys to `AddOns\ChatVandelay`, skipping `scripts/` and dot-files.

One TOC covers both games: `## Interface: 120107, 16001`.

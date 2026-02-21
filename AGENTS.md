# AGENTS Memory

## Project
- Name: `even-recorder`
- Type: World of Warcraft addon (Retail 12+)
- Target interfaces: `120001` (primary), `120000` (compatible)

## Purpose
- Record as many in-game events as possible while the player is in an arena instance.
- Persist each arena match as a session in SavedVariables.
- Provide in-game tools to view sessions and copy all session lines.
- Mark suspected secret/sensitive values using `<SECRET:...>` placeholders.

## File Map
- `even-recorder.toc`: addon metadata and load list.
- `core/bootstrap.lua`: shared runtime table, utility helpers, event bootstrap.
- `core/sanitize.lua`: secret/sensitive value masking rules.
- `core/db.lua`: SavedVariables init, session querying, session text builders.
- `core/recorder.lua`: arena detection and event capture/session lifecycle.
- `core/commands.lua`: slash command routing and command outputs.
- `ui/copy.lua`: copy-all text window.
- `ui/viewer.lua`: sessions table UI, paging, details panel, clear-all button.
- `ui/minimap.lua`: minimap button for opening viewer/menu and drag positioning.
- `sync_to_wow.sh`: Git Bash sync script for `_retail_` and `_beta_` AddOns folders.

## Data Model
- Saved variable: `EvenRecorderDB`
- Structure:
  - `version`: schema version.
  - `nextSessionId`: incremental session id.
  - `maxSessions`: retention cap (default `100`).
  - `sessions`: newest-first list of sessions.
- Session fields:
  - `id`, `reason`, `startedAt`, `startedAtText`, `endedAt`, `endedAtText`
  - `zone`, `subZone`, `eventCount`, `uniqueEventCount`, `eventStats{}`, `lines[]`

## Runtime Behavior
- Starts recording automatically when arena is detected.
- Uses `RegisterAllEvents()` while in arena to capture broad event coverage.
- Stops recording when leaving arena, on match completion transition, or on logout/reload.
- Adds clear system markers for session start/stop.
- Stores per-session event-type counters as recording grows.

## Secret Marking Rules
- GUID-like strings -> `<SECRET:GUID>`
- Email-like strings -> `<SECRET:EMAIL>`
- Token/password/api-key/session-like or long opaque strings -> `<SECRET:TEXT>`

## Commands
- `/evenrec` or `/er`: open viewer
- `/evenrec list`: list recent sessions in chat
- `/evenrec show [index]`: open viewer for a session
- `/evenrec copy [index]`: open copy window with full session text
- `/evenrec stats [index]`: print top event-type counts for a session
- `/evenrec clear`: delete stored sessions (blocked while active recording)
- `/evenrec minimap show|hide|reset`: minimap icon controls
- `/evenrec status`: show recorder status

## Minimap Button
- Left click: open sessions viewer.
- Right click: open sessions quick menu.
- Drag with left mouse: move icon around minimap.

## Sync Workflow
- After any Lua source code change (for example `*.lua`), run `bash sync_to_wow.sh` to sync the addon to WoW folders.
- Run `bash sync_to_wow.sh` from repo root in Git Bash.
- Script copies addon files to:
  - `/c/World of Warcraft/_retail_/Interface/AddOns/even-recorder`
  - `/c/World of Warcraft/_beta_/Interface/AddOns/even-recorder`

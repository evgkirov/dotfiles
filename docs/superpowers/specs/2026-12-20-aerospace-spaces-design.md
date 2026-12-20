# SketchyBar spaces driven by AeroSpace

Date: 2026-12-20
Status: proposed (awaiting approval)

## Intent and why

The bar's space indicators are still wired to **yabai + Mission Control**. yabai is no
longer running (its socket is dead), so `plugins/space.sh` — which builds each space's
app-icon strip with `yabai -m query` — is frozen/broken, and the click script is a
yabai+skhd hack. AeroSpace is now the window manager. Switch the space indicators to
AeroSpace workspaces so the bar reflects the live WM.

## Goals

- Space items mirror AeroSpace workspaces: `aerospace list-workspaces --all`.
- Focused workspace is highlighted (existing `SPACE_ACTIVE_*` colors).
- Per-workspace app-icon strip, same filtering as before, from `aerospace list-windows`.
- Workspaces appear/disappear **live** (they are on-demand; `persistent-workspaces = []`).
- Click a space → `aerospace workspace <name>`.

## Non-goals

- The yabai-based `stack` item (`items/stack.sh`, `plugins/stack.sh`) — broken the same
  way, but out of scope for this change.
- AeroSpace bindings, `skhdrc`, `yabairc`, `borders` — untouched.

## Constraints (verified against the live setup)

- AeroSpace workspaces are **named** (`1`, `B`, …), created on demand.
- AeroSpace notifies bars via `exec-on-workspace-change`; the callback gets
  `AEROSPACE_FOCUSED_WORKSPACE` / `AEROSPACE_PREV_WORKSPACE` in env.
- `sketchybar --add item <name>` on an existing name **errors** → reconcile must be
  idempotent (query-then-add, tolerate the concurrent-add race).
- Sketchybar item scripts receive `$NAME`, `$SENDER`, `$CONFIG_DIR` — **not** `$PLUGIN_DIR`
  (that's only set in the rc). Scripts must use `$CONFIG_DIR/plugins`.
- `aerospace list-windows --json` does **not** include the workspace name; the
  `--format` string does (`%{workspace}`).
- Keep the yabai-era `--add event window_focus` / `windows_on_spaces` definitions so the
  out-of-scope `stack` item's subscriptions stay valid (they're inert while yabai is down).

## Approaches considered

1. **Event-driven, rebuild-on-change (chosen).** AeroSpace's `exec-on-workspace-change`
   triggers a custom `aerospace_workspace_change` event; the space plugin reconciles the
   item set (add missing / remove dead), sets the highlight, and refreshes each icon
   strip. Handles on-demand workspaces with no restart. Idiomatic for this sketchybar
   (event + per-item script), no state file.
2. **Callback-driven standalone sync + state file.** One script reconciles everything and
   is called directly by the callback; dead-item removal needs a state file to enumerate.
   Rejected: keeps a state artifact and drops the event/subscribe pattern this sketchybar
   already uses.
3. **Official static recipe** (build items once from `list-workspaces --all` at load).
   Rejected: workspaces created after startup never appear until a sketchybar reload —
   which is most of the time, given on-demand workspaces.

## Design

- **`.config/aerospace/aerospace.toml`** — add:
  `exec-on-workspace-change = ['/bin/bash', '-c', '/opt/homebrew/bin/sketchybar --trigger aerospace_workspace_change FOCUSED_WORKSPACE=$AEROSPACE_FOCUSED_WORKSPACE']`
- **`.config/sketchybar/items/spaces.sh`** — `--add event aerospace_workspace_change`, then
  an initial build: one `space.<name>` item per current workspace.
- **`.config/sketchybar/plugins/space.sh`** — on `aerospace_workspace_change`:
  reconcile the item set (idempotent), remove self if my workspace is gone, set my
  highlight, rebuild my icon strip from `aerospace list-windows --workspace <me>`.
- **Item look** — `icon` = the workspace name (the old curated `web/mnge/comm/dev/3d`
  glyphs were tied to yabai space IDs that no longer exist), `label` = app-icon strip.
  Fonts/colors unchanged (`icon.font=$TEXT_FONT`, `label.font=$ICON_FONT`, `SPACE_*`).
- **Item creation** is shared between the initial build and the reconcile so the property
  set can't drift (a small helper sourced by both).
- **Click** — `/opt/homebrew/bin/aerospace workspace <name>`.
- **Initial `--update`** — the rc's final `sketchybar --update` runs the scripts with
  `$FOCUSED_WORKSPACE` unset; the plugin falls back to
  `aerospace list-workspaces --focused` for the highlight.

## Left to the builder

- Exact icon-strip code, mirroring the old filters: skip empty titles, skip
  `Orion Preview -…`, skip `Emoji & Symbols` / `Menu Bar Controller for Sonos` /
  `Granola` / `rcmd`; sort; map through `app_icons.sh`.
- Making the reconcile tolerant of the concurrent-add race (query-then-add, ignore
  `already exists`).
- Verifying the event fires and the bar updates on a real workspace switch.

## Side change

- `.stow-local-ignore` gains `^/docs` so this spec isn't symlinked into `$HOME` by stow.
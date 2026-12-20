# AeroSpace Spaces in SketchyBar — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the dead yabai/Mission-Control space indicators in SketchyBar with live AeroSpace workspace indicators.

**Architecture:** AeroSpace's `exec-on-workspace-change` callback triggers a custom `aerospace_workspace_change` event. A shared helper creates/renders one `space.<name>` item per workspace; `plugins/space.sh` (run per item on the event) reconciles the item set, highlights the focused workspace, and rebuilds each app-icon strip from `aerospace list-windows`.

**Tech Stack:** bash, `sketchybar` CLI, `aerospace` CLI, `jq`.

**Spec:** `docs/superpowers/specs/2026-12-20-aerospace-spaces-design.md`

## Global Constraints

- `~/.config` is a symlink to this repo's `.config`, so editing the repo files **is** editing the live config. No re-stow/restart of stow is needed.
- Stage **only** the files this plan touches. The working tree already has unrelated changes (`.config/homebrew/trust.json`, `.config/skhd/skhdrc`, untracked `.config/aerospacebar/`) — do not commit them.
- `plugins/space.sh` must remain executable (`chmod +x`). The new helper is sourced, not executed, so it needs no bit.
- A sketchybar event must be `--add`ed **before** any item `--subscribe`s to it, or the subscribe fails.
- `sketchybar --add item` on an existing name **errors**; `sketchybar --query <name>` exits `1` when missing, `0` when present. Use query-then-add for idempotency.
- `sketchybar --reload` **resets** the bar, so the initial build always runs against an empty bar.
- Binaries: `/opt/homebrew/bin/{sketchybar,aerospace,jq}`. Item scripts get `$CONFIG_DIR` but **not** `$PLUGIN_DIR`.
- Commit messages: use the **make-commits-great-again** skill (per `AGENTS.md`).
- If a verification step switches the focused workspace, restore the user's original workspace (`B`) at the end.

## Review Focus

Failure modes the spec implies that no single task's happy path exercises — each is pinned to a task below:

1. **Workspace created after startup** must appear in the bar *and* be highlighted immediately, not after a reload. → Task 2, step "create a fresh workspace".
2. **Workspace that loses its last window** must disappear (no dead item). The reconcile self-removes on every event; this is the mirror of the add path, exercised by the workspace lifecycle in Task 2 Step 4.
3. **First load / `--update`** runs item scripts with `$FOCUSED_WORKSPACE` unset; the focused workspace must still be highlighted. → Task 1, step "reload and inspect".
4. **Reload** must not log `already exists` or `event not found`. → Task 1, step "reload and inspect".
5. **App filters**: empty-title windows, `Orion Preview -…`, and utility apps (`Emoji & Symbols`, `Menu Bar Controller for Sonos`, `Granola`, `rcmd`) must not produce icons. → Task 1, step "reload and inspect".

---

### Task 1: SketchyBar renders AeroSpace spaces

**Files:**
- Create: `.config/sketchybar/plugins/space_item.sh`
- Modify: `.config/sketchybar/items/spaces.sh` (full rewrite)
- Modify: `.config/sketchybar/plugins/space.sh` (full rewrite, keep `+x`)

**Interfaces:**
- Consumes: nothing (first task).
- Produces:
  - `$AEROSPACE` — `/opt/homebrew/bin/aerospace` (set by the helper).
  - `create_space_item <workspace>` — idempotently adds the `space.<workspace>` item (query-then-add), subscribes it to `aerospace_workspace_change`.
  - `render_space <workspace> <focused>` — sets background/icon-highlight and the app-icon-strip label for one workspace.

- [ ] **Step 1: Commit the brainstorming artifacts**

The spec and the `.stow-local-ignore` change (`^/docs`) were prepared during brainstorming. Commit just those two paths so the implementation commits stay clean.

```bash
git add docs/superpowers/specs/2026-12-20-aerospace-spaces-design.md .stow-local-ignore
git commit -m "docs: sketchybar AeroSpace design + stow ignore for docs/"
```
(Regenerate the message with the make-commits-great-again skill.)

- [ ] **Step 2: Create the shared helper `.config/sketchybar/plugins/space_item.sh`**

Sourced by both the initial build and the per-item script. Callers must have `$CONFIG_DIR` set and `colors.sh` + `config.sh` sourced.

```bash
# Shared helpers for the AeroSpace-backed space items.
# Sourced by items/spaces.sh (initial build) and plugins/space.sh (per item).
# Callers must have $CONFIG_DIR set and colors.sh + config.sh sourced.

AEROSPACE="/opt/homebrew/bin/aerospace"

# Add the item for workspace $1 unless it already exists. sketchybar errors on
# --add of an existing item, so this is query-then-add (idempotent).
create_space_item() {
    local ws="$1"
    sketchybar --query "space.$ws" >/dev/null 2>&1 && return 0
    sketchybar \
        --add item "space.$ws" left \
        --subscribe "space.$ws" aerospace_workspace_change \
        --set "space.$ws" \
            background.color=$SPACE_BG \
            icon="$ws" \
            icon.color=$SPACE_FG \
            icon.highlight_color=$SPACE_ACTIVE_FG \
            icon.padding_right=10 \
            icon.y_offset=1 \
            icon.font="$TEXT_FONT" \
            label.color=$SPACE_FG \
            label.drawing=off \
            label.highlight_color=$SPACE_ACTIVE_FG \
            label.padding_left=0 \
            label.y_offset=0 \
            label.font="$ICON_FONT" \
            script="$CONFIG_DIR/plugins/space.sh $ws" \
            click_script="$AEROSPACE workspace $ws"
}

# Set highlight + app-icon strip for workspace $1 when the focused workspace
# is $2. Mirrors the old yabai filters: skip empty titles and "Orion Preview -",
# and skip utility apps.
render_space() {
    local ws="$1"
    local focused="$2"
    local bg=$SPACE_BG
    local hi=off
    if [ "$ws" = "$focused" ]; then
        bg=$SPACE_ACTIVE_BG
        hi=on
    fi

    local icon_strip=""
    local label_drawing=off
    local raw_apps
    raw_apps=$("$AEROSPACE" list-windows --workspace "$ws" --json \
        | jq -r '.[] | select((."window-title" // "") != "" and ((."window-title" // "") | startswith("Orion Preview -") | not)) | ."app-name"' \
        | sort)
    if [ -n "$raw_apps" ]; then
        while read -r app; do
            case "$app" in
                "Emoji & Symbols"|"Menu Bar Controller for Sonos"|"Granola"|"rcmd")
                    continue ;;
            esac
            icon_strip+="$("$CONFIG_DIR/app_icons.sh" "$app") "
        done <<<"$raw_apps"
    fi
    if [ -n "$icon_strip" ]; then
        label_drawing=on
    fi

    sketchybar --set "space.$ws" \
        background.color=$bg \
        icon.highlight=$hi \
        label.highlight=$hi \
        label="$icon_strip" \
        label.drawing=$label_drawing
}
```

- [ ] **Step 3: Rewrite `.config/sketchybar/items/spaces.sh`**

Events are registered first (subscribe would fail otherwise). `window_focus` / `windows_on_spaces` are kept only so `items/stack.sh`'s subscriptions stay valid while yabai is retired.

```bash
# AeroSpace workspace indicators (left side of the bar). One item per current
# workspace; plugins/space.sh adds/removes them live as workspaces come and go.

source "$PLUGIN_DIR/space_item.sh"

sketchybar \
    --add event aerospace_workspace_change \
    --add event window_focus \
    --add event windows_on_spaces

for ws in $("$AEROSPACE" list-workspaces --all); do
    create_space_item "$ws"
done
```

- [ ] **Step 4: Rewrite `.config/sketchybar/plugins/space.sh` and keep it executable**

```bash
#!/bin/bash

# Per-workspace script for the AeroSpace space items. Runs on every
# aerospace_workspace_change event, and once at startup via --update (where
# $FOCUSED_WORKSPACE is unset). $1 is the workspace this item represents.

source "$CONFIG_DIR/colors.sh"
source "$CONFIG_DIR/config.sh"
source "$CONFIG_DIR/plugins/space_item.sh"

WS="$1"

# The workspace-change trigger exports FOCUSED_WORKSPACE; --update does not.
FOCUSED="$FOCUSED_WORKSPACE"
[ -n "$FOCUSED" ] || FOCUSED=$("$AEROSPACE" list-workspaces --focused)

# If my workspace no longer exists, drop my item.
if ! "$AEROSPACE" list-workspaces --all | grep -qx "$WS"; then
    sketchybar --remove "$NAME"
    exit 0
fi

# Make sure every current workspace has an item. Render any just added so a
# brand-new workspace is highlighted without waiting for the next event.
for ws in $("$AEROSPACE" list-workspaces --all); do
    if ! sketchybar --query "space.$ws" >/dev/null 2>&1; then
        create_space_item "$ws"
        render_space "$ws" "$FOCUSED"
    fi
done

# Render my own workspace (highlight + app-icon strip).
render_space "$WS" "$FOCUSED"
```

Then: `chmod +x .config/sketchybar/plugins/space.sh`

- [ ] **Step 5: Reload and inspect (covers Review Focus 3, 4, 5)**

Run: `sketchybar --reload`
Expected: no `already exists` / `event not found` on stderr. Then inspect:

```bash
sketchybar --query space.B | grep -E '"name"|icon.highlight|background.color'   # B is focused -> highlight on, active bg
sketchybar --query space.1 | grep -E '"name"|label'                              # icon strip present (Ghostty/System Settings)
sketchybar --query space.__gone__ >/dev/null 2>&1; echo "exit=$?"   # exit=1: the reconcile's existence check relies on this
```
Expected: `space.B` has `icon.highlight` on and the active background; `space.1` has a non-empty `label` strip; a missing item still exits `1`. Focused workspace is highlighted even though this ran via reload/`--update` with `$FOCUSED_WORKSPACE` unset (Review Focus 3).

- [ ] **Step 6: Trigger the event manually (covers Review Focus 2's render path)**

Run: `sketchybar --trigger aerospace_workspace_change FOCUSED_WORKSPACE=B`
Expected: exits 0, all item scripts run without error, highlight stays on `space.B`.

- [ ] **Step 7: Commit**

```bash
git add .config/sketchybar/plugins/space_item.sh .config/sketchybar/items/spaces.sh .config/sketchybar/plugins/space.sh
git commit -m "feat: sketchybar spaces driven by AeroSpace"
```
(Regenerate the message with the make-commits-great-again skill.)

---

### Task 2: AeroSpace drives the bar live

**Files:**
- Modify: `.config/aerospace/aerospace.toml` (add `exec-on-workspace-change`)

**Interfaces:**
- Consumes: the `aerospace_workspace_change` event and `space.<name>` items from Task 1.
- Produces: nothing downstream.

- [ ] **Step 1: Add the callback to `.config/aerospace/aerospace.toml`**

Insert after the `on-focused-monitor-changed = [...]` line:

```toml
# Notify sketchybar when the focused workspace changes so the bar's space
# indicators update live.
exec-on-workspace-change = ['/bin/bash', '-c',
    '/opt/homebrew/bin/sketchybar --trigger aerospace_workspace_change FOCUSED_WORKSPACE=$AEROSPACE_FOCUSED_WORKSPACE'
]
```

- [ ] **Step 2: Reload the AeroSpace config**

Run: `/opt/homebrew/bin/aerospace reload-config`
Expected: exit 0, no config errors. (`auto-reload-config = true` may also pick it up on save.)

- [ ] **Step 3: Switch workspaces and confirm the bar follows (covers Review Focus 1's highlight)**

Note the current workspace first (`aerospace list-workspaces --focused`). Then switch to another existing workspace and back:

```bash
/opt/homebrew/bin/aerospace workspace 1
sketchybar --query space.1 | grep -E 'icon.highlight'   # now on
/opt/homebrew/bin/aerospace workspace B
sketchybar --query space.B | grep -E 'icon.highlight'   # on again
```
Expected: the highlight moves with the focused workspace via the callback (not a manual trigger).

- [ ] **Step 4: Create a fresh workspace and confirm it appears highlighted (Review Focus 1)**

```bash
/opt/homebrew/bin/aerospace workspace ZZZ-test
sketchybar --query space.ZZZ-test | grep -E '"name"|icon.highlight'   # item exists, highlight on
```
Expected: the item appears immediately and is highlighted, with no reload. Then remove it by moving its window back / closing it, or leave it if empty. **Restore the user's workspace (`B`) when done.**

- [ ] **Step 5: Commit**

```bash
git add .config/aerospace/aerospace.toml
git commit -m "feat: aerospace triggers sketchybar workspace changes"
```
(Regenerate the message with the make-commits-great-again skill.)
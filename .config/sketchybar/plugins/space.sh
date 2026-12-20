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
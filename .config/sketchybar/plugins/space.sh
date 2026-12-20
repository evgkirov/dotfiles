#!/bin/bash

# Per-workspace script for the AeroSpace space items. Runs on every
# aerospace_workspace_change event, and once at startup via --update (where
# $FOCUSED_WORKSPACE is unset). $1 is the workspace this item represents.

source "$CONFIG_DIR/colors.sh"
source "$CONFIG_DIR/config.sh"
source "$CONFIG_DIR/plugins/space_item.sh"

WS="$1"

# One snapshot of the workspace list drives everything below. If AeroSpace
# doesn't answer (not up yet, restarting), leave the bar alone: an empty list
# must not be read as "no workspaces", or every item would remove itself and
# nothing would bring them back short of a bar reload.
workspaces=$("$AEROSPACE" list-workspaces --all 2>/dev/null) || exit 0
[ -n "$workspaces" ] || exit 0

# The workspace-change trigger exports FOCUSED_WORKSPACE; --update does not.
FOCUSED="$FOCUSED_WORKSPACE"
[ -n "$FOCUSED" ] || FOCUSED=$("$AEROSPACE" list-workspaces --focused)

# If my workspace no longer exists, drop my item.
case $'\n'"$workspaces"$'\n' in
    *$'\n'"$WS"$'\n'*) ;;
    *) sketchybar --remove "$NAME"; exit 0 ;;
esac

# Make sure every current workspace has an item. Exactly one script should do
# this, or all of them race to add the same missing item: the trigger names the
# workspace just left, and its item always exists when the trigger fires, so
# its script reconciles and the rest only render themselves. When no such
# item can be identified (bar startup, manual trigger) every script
# reconciles and create_space_item tolerates the race.
reconcile=yes
if [ -n "$PREV_WORKSPACE" ] && sketchybar --query "space.$PREV_WORKSPACE" >/dev/null 2>&1; then
    [ "$PREV_WORKSPACE" = "$WS" ] || reconcile=no
fi
if [ "$reconcile" = yes ]; then
    for ws in $workspaces; do
        if ! sketchybar --query "space.$ws" >/dev/null 2>&1 && create_space_item "$ws"; then
            render_space "$ws" "$FOCUSED"
        fi
    done
fi

# Render my own workspace (highlight + app-icon strip).
render_space "$WS" "$FOCUSED"

#!/bin/bash

# Per-workspace script for the AeroSpace space items. `space.<W>` on display 1
# is subscribed and runs this for workspace $1; it styles its silent siblings
# `space.<W>.<D>` on the other displays too. Runs on every
# aerospace_workspace_change event and once at startup via --update (where no
# event variables are set).

source "$CONFIG_DIR/colors.sh"
source "$CONFIG_DIR/config.sh"
source "$CONFIG_DIR/plugins/space_item.sh"

WS="$1"

# One snapshot of everything drives all decisions below. If AeroSpace doesn't
# answer (not up yet, restarting), leave the bar alone: an empty table must not
# be read as "no workspaces", or every item would remove itself and nothing
# would bring them back short of a bar reload.
load_state || exit 0

# A window event only affects my icon strip: render, no reconcile. Window
# events come in bursts, and nothing about the set of workspaces or items
# changed. A workspace that is gone just drops its items.
if [ "$SENDER" = space_windows_change ]; then
    if is_workspace "$WS"; then
        render_space "$WS"
    else
        remove_space_items "$WS"
    fi
    exit 0
fi

# Exactly one script should give workspaces their items, or all of them race to
# add the same missing one: the trigger names the workspace just left, and its
# item always exists when the trigger fires, so its script reconciles and the
# rest only look after their own items. When no such item can be identified
# (bar startup, manual trigger) every script reconciles and create_space_item
# tolerates the race. That script may belong to a workspace that just lost its
# last window and is already gone from the table: it still reconciles, or
# nobody gives the newly focused workspace an item.
reconcile=yes
if [ -n "$PREV_WORKSPACE" ] && sketchybar --query "space.$PREV_WORKSPACE" >/dev/null 2>&1; then
    [ "$PREV_WORKSPACE" = "$WS" ] || reconcile=no
fi
if [ "$reconcile" = yes ]; then
    reconcile_space_items
fi

# If my workspace no longer exists, drop all of my items.
if ! is_workspace "$WS"; then
    remove_space_items "$WS"
    exit 0
fi

# My own items: a display may have appeared, so create what is missing, then
# render them all.
ensure_space_items "$WS"
render_space "$WS"

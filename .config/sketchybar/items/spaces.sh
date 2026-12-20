# AeroSpace workspace indicators (left side of the bar). One item per workspace
# and display; plugins/space.sh adds/removes and styles them live as workspaces
# and monitors come and go.

source "$PLUGIN_DIR/space_item.sh"

sketchybar \
    --add event aerospace_workspace_change \
    --add event window_focus \
    --add event windows_on_spaces

# Must exist before front_app and stack are added: it marks where the space
# items end, so items created later can be moved in front of it.
ensure_spaces_anchor

# AeroSpace may not be up yet when the bar loads (both are login items), and
# an empty list must never be read as "no workspaces". Build from what it
# lists now; otherwise keep asking for a couple of minutes and build as soon
# as it answers.
if load_state; then
    reconcile_space_items
else
    (
        tries=0
        until load_state; do
            tries=$((tries + 1))
            [ "$tries" -lt 60 ] || exit 0
            sleep 2
        done
        # reconcile_space_items also renders, which matters here: these items
        # miss the rc's final `sketchybar --update`.
        reconcile_space_items
    ) &
fi

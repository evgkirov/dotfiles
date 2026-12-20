# AeroSpace workspace indicators (left side of the bar). One item per current
# workspace; plugins/space.sh adds/removes them live as workspaces come and go.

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
workspaces=$("$AEROSPACE" list-workspaces --all 2>/dev/null || true)
if [ -n "$workspaces" ]; then
    for ws in $workspaces; do
        create_space_item "$ws"
    done
else
    (
        tries=0
        until workspaces=$("$AEROSPACE" list-workspaces --all 2>/dev/null) && [ -n "$workspaces" ]; do
            tries=$((tries + 1))
            [ "$tries" -lt 60 ] || exit 0
            sleep 2
        done
        # These items miss the rc's final `sketchybar --update`, so render them.
        for ws in $workspaces; do
            create_space_item "$ws" && render_space "$ws" "$("$AEROSPACE" list-workspaces --focused)"
        done
    ) &
fi

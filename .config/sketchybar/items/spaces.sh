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
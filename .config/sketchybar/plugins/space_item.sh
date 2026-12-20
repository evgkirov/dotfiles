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
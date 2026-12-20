# Shared helpers for the AeroSpace-backed space items.
# Sourced by items/spaces.sh (initial build) and plugins/space.sh (per item).
# Callers must have $CONFIG_DIR set and colors.sh + config.sh sourced.
#
# One item per workspace and display: `space.<W>` on display 1 is the only one
# with a script (plugins/space.sh <W>); `space.<W>.<D>` on display D is a silent
# sibling with the same look, styled by that script. An item is highlighted when
# its workspace is visible on the monitor that is the same screen as its
# display, so each bar describes its own monitor.

# Overridable so the scripts can be exercised against a stand-in binary.
AEROSPACE="${AEROSPACE:-/opt/homebrew/bin/aerospace}"

# Invisible end marker for the space items. front_app is added to the left
# group right after this file runs, so an item added later would land behind
# it; create_space_item moves it in front of the marker instead.
SPACES_END="spaces_end"

ensure_spaces_anchor() {
    sketchybar --query "$SPACES_END" >/dev/null 2>&1 && return 0
    sketchybar --add item "$SPACES_END" left \
        --set "$SPACES_END" \
            drawing=off \
            background.drawing=off \
            padding_left=0 \
            padding_right=0 \
            icon.padding_left=0 \
            icon.padding_right=0 \
            label.padding_left=0 \
            label.padding_right=0 2>&1
}

space_item_name() { # <workspace> <display>
    if [ "$2" = 1 ]; then echo "space.$1"; else echo "space.$1.$2"; fi
}

# Pair each SketchyBar display with the AeroSpace monitor that is the same
# screen, one "<display> <monitor-id>" line per pair. The two tools number
# screens independently (in opposite order on this machine), so nothing is
# hardcoded: the macOS main screen is the display whose frame starts at 0,0 and
# the monitor flagged monitor-is-main; whatever is left is paired in list order.
display_monitor_pairs() {
    {
        sketchybar --query displays 2>/dev/null \
            | jq -r 'sort_by(.["arrangement-id"]) | .[] | "D \(.["arrangement-id"]) \(if .frame.x == 0 and .frame.y == 0 then "main" else "-" end)"'
        "$AEROSPACE" list-monitors --format 'M %{monitor-id} %{monitor-is-main}' 2>/dev/null
    } | awk '
        $1 == "D" { if ($3 == "main") dm = $2; else d[dn++] = $2; next }
        $1 == "M" { if ($3 == "true") mm = $2; else m[mn++] = $2; next }
        END {
            if (dm != "" && mm != "") print dm, mm
            for (i = 0; i < dn && i < mn; i++) print d[i], m[i]
        }'
}

# Fill WS_TABLE with one "<workspace>|<monitor-id>|<visible>" line per workspace
# and PAIRS with the display/monitor pairs. Returns 1 when AeroSpace doesn't
# answer (not up yet, restarting): callers must then leave the bar alone, since
# an empty table must never be read as "no workspaces".
load_state() {
    local raw ws m vis nonempty
    WS_TABLE=""
    raw=$("$AEROSPACE" list-workspaces --all \
        --format '%{workspace}|%{monitor-id}|%{workspace-is-visible}' 2>/dev/null) || return 1
    [ -n "$raw" ] || return 1
    # Same rule for the windows: a failed call must not read as "all empty".
    nonempty=$("$AEROSPACE" list-windows --all --format '%{workspace}' 2>/dev/null) || return 1
    nonempty=$(sort -u <<<"$nonempty")
    # Drop empty, invisible workspaces. AeroSpace normally destroys them, but a
    # 0.22.x regression leaves them in list-workspaces; they should not show.
    while IFS='|' read -r ws m vis; do
        [ -n "$ws" ] || continue
        if [ "$vis" = true ] || grep -qxF -- "$ws" <<<"$nonempty"; then
            [ -z "$WS_TABLE" ] || WS_TABLE+=$'\n'
            WS_TABLE+="$ws|$m|$vis"
        fi
    done <<<"$raw"
    [ -n "$WS_TABLE" ] || return 1
    PAIRS=$(display_monitor_pairs)
    return 0
}

is_workspace() { # <name>: true iff the table has a line for this workspace
    case $'\n'"$WS_TABLE"$'\n' in
        *$'\n'"$1|"*) return 0 ;;
    esac
    return 1
}

is_visible_on() { # <workspace> <monitor-id>
    grep -qxF -- "$1|$2|true" <<<"$WS_TABLE"
}

# Add the item for workspace $1 on display $2 unless it already exists. Several
# scripts can get here at once for a new workspace and all but the winner are
# told the item already exists; that is fine and swallowed. sketchybar reports
# errors on stdout with exit status 0, hence the text match. Returns non-zero
# only for unexpected errors.
create_space_item() { # <workspace> <display>
    local ws="$1" d="$2" name out
    name=$(space_item_name "$ws" "$d")
    sketchybar --query "$name" >/dev/null 2>&1 && return 0
    local -a cmd
    cmd=(sketchybar --add item "$name" left)
    if [ "$d" = 1 ]; then
        # --subscribe takes a list of events, so it must be followed by another
        # command, never by a bare property (it would be read as an event).
        # space_windows_change is render-only in the script: it makes the icon
        # strips follow windows opening and closing, and comes in bursts.
        cmd+=(--subscribe "$name" aerospace_workspace_change space_windows_change)
    fi
    cmd+=(--set "$name" \
        "display=$d" \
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
        label.font="$ICON_FONT")
    if [ "$d" = 1 ]; then
        cmd+=(script="$CONFIG_DIR/plugins/space.sh $ws")
    fi
    cmd+=(click_script="$AEROSPACE workspace $ws")
    cmd+=(--move "$name" before "$SPACES_END")
    out=$("${cmd[@]}" 2>&1)
    case "$out" in
        ""|*"already exists"*) return 0 ;;
        *) printf '%s\n' "$out" >&2; return 1 ;;
    esac
}

ensure_space_items() { # <workspace>: its item on display 1 and on every paired display
    local ws="$1" d m
    create_space_item "$ws" 1
    while read -r d m; do
        [ -n "$d" ] && [ "$d" != 1 ] && create_space_item "$ws" "$d"
    done <<<"$PAIRS"
}

remove_space_items() { # <workspace>: its item on every display
    local ws="$1" name
    for name in $(sketchybar --query bar | jq -r '.items[]' \
        | grep -E "^space\.$ws(\.[0-9]+)?$"); do
        sketchybar --remove "$name"
    done
}

# Keep all space items ahead of the anchor (and therefore ahead of front_app),
# even if one ended up behind it.
ensure_space_order() {
    local items anchor_idx idx name
    items=$(sketchybar --query bar | jq -r '.items[]')
    anchor_idx=$(grep -nxF -- "$SPACES_END" <<<"$items" | cut -d: -f1)
    [ -n "$anchor_idx" ] || return 0
    while IFS=: read -r idx name; do
        [ -n "$name" ] || continue
        [ "$idx" -gt "$anchor_idx" ] || continue
        sketchybar --move "$name" before "$SPACES_END"
    done < <(grep -n '^space\.' <<<"$items")
}

# Remove items whose workspace no longer exists (deleted or empty + invisible).
prune_space_items() {
    local name ws
    while read -r name; do
        [ -n "$name" ] || continue
        ws=${name#space.}
        [[ $ws =~ ^(.*)\.[0-9]+$ ]] && ws=${BASH_REMATCH[1]}
        is_workspace "$ws" || remove_space_items "$ws"
    done < <(sketchybar --query bar | jq -r '.items[]' | grep '^space\.')
}

# Give every workspace its items. A workspace whose display-1 item is missing
# has no script of its own yet, so whoever calls this creates all of its items
# and renders them; plugins/space.sh makes sure that is one script per event.
reconcile_space_items() {
    local ws
    prune_space_items
    while IFS='|' read -r ws _; do
        [ -n "$ws" ] || continue
        if ! sketchybar --query "space.$ws" >/dev/null 2>&1; then
            ensure_space_items "$ws"
            render_space "$ws"
        fi
    done <<<"$WS_TABLE"
    ensure_space_order
}

# Highlight + app-icon strip for every item of workspace $1, in one message. An
# item is highlighted iff its workspace is visible on the monitor paired with
# its display; with no pairing information nothing is highlighted. The strip
# skips empty titles and "Orion Preview -", and skips utility apps.
render_space() { # <workspace>
    local ws="$1"
    local icon_strip=""
    local label_drawing=off
    local raw_apps
    raw_apps=$("$AEROSPACE" list-windows --workspace "$ws" --json \
        | jq -r '.[] | select((."window-title" // "") != "" and ((."window-title" // "") | startswith("Orion Preview -") | not)) | ."app-name"' \
        | sort)
    if [ -n "$raw_apps" ]; then
        local app
        while read -r app; do
            icon_strip+="$("$CONFIG_DIR/app_icons.sh" "$app") "
        done <<<"$raw_apps"
    fi
    if [ -n "$icon_strip" ]; then
        label_drawing=on
    fi

    local -a args
    local d m name hi bg
    args=()
    while read -r d m; do
        [ -n "$d" ] || continue
        name=$(space_item_name "$ws" "$d")
        hi=off
        bg=$SPACE_BG
        if is_visible_on "$ws" "$m"; then
            hi=on
            bg=$SPACE_ACTIVE_BG
        fi
        args+=(--set "$name" \
            background.color=$bg \
            icon.highlight=$hi \
            label.highlight=$hi \
            label="$icon_strip" \
            label.drawing=$label_drawing)
    done <<<"$PAIRS"
    if [ ${#args[@]} -eq 0 ]; then
        args=(--set "space.$ws" \
            background.color=$SPACE_BG \
            icon.highlight=off \
            label.highlight=off \
            label="$icon_strip" \
            label.drawing=$label_drawing)
    fi
    sketchybar "${args[@]}"
}

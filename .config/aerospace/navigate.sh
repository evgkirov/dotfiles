#!/bin/sh

# Seamless pane/window navigation for tmux + AeroSpace + nvim
# Expects TMUX_PANE to identify the invoking pane

direction=$1

tmux_bin=$(command -v tmux || echo /opt/homebrew/bin/tmux)
aerospace_bin=$(command -v aerospace || echo /opt/homebrew/bin/aerospace)

case $direction in
    left)  flag=L; edge=left;   monitor=left  ;;
    down)  flag=D; edge=bottom; monitor=""    ;;
    up)    flag=U; edge=top;    monitor=""    ;;
    right) flag=R; edge=right;  monitor=right ;;
    *) exit 1 ;;
esac

if [ -n "$TMUX_PANE" ]; then
    set -- $($tmux_bin display -p -t "$TMUX_PANE" "#{pane_at_${edge}} #{window_zoomed_flag} #{window_panes}")
    at_edge=$1 zoomed=$2 panes=$3
    if [ "$zoomed" = "1" ] && [ "$panes" -gt 1 ]; then
        exec $tmux_bin select-pane -t "$TMUX_PANE" "-$flag"
    fi
    if [ "$at_edge" != "1" ]; then
        exec $tmux_bin select-pane -t "$TMUX_PANE" "-$flag"
    fi
fi

# --boundaries-action fail exits non-zero at the workspace edge, so focus can fall through to the monitor
# nothing left to focus is not an error: tmux shows the exit status of run-shell commands
if ! $aerospace_bin focus "$direction" --boundaries-action fail && [ -n "$monitor" ]; then
    $aerospace_bin focus-monitor "$monitor" || true
fi

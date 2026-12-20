# Per-monitor space highlight

Date: 2026-12-20
Status: approved 2026-12-20 (user: "go go go, i agree with all")
Builds on: `2026-12-20-aerospace-spaces-design.md` (implemented) and its review fix pass (`c34245c`).

## Intent and why

Two monitors, one SketchyBar on each. The highlight follows the *globally focused*
workspace, so the built-in's bar highlights `1` while it is showing `B`. Each bar
should describe its own screen: the workspace visible on that bar's monitor is the
one highlighted there.

## Goals

- Every bar lists every workspace (option A, picked by the user).
- On each bar, the workspace(s) visible on **that bar's monitor** are highlighted. Every
  other workspace looks unselected — including the one shown on the other monitor.
- Correct without a reload after: a workspace switch, a new workspace, a destroyed
  workspace, and a workspace **moved between monitors** (`move-workspace-to-monitor`,
  with or without windows on it).
- Clicking an indicator still runs `aerospace workspace <name>` from any bar.
- One script per workspace per event: cost per switch does not grow with the number of
  displays; only the item count does.
- Icon strips also refresh when windows open or close (review item 4).

## Non-goals

- Hiding the other monitor's workspaces (option B).
- A distinct "visible elsewhere" look for the other monitor's workspace. It would be one
  extra state in the same code path if wanted later.
- Exact pairing for three or more monitors (see Constraints).
- A monitor replugged mid-session getting its items before the next event.

## Constraints (verified on this machine)

- SketchyBar cannot give one item two looks. `display=<n>` pins an item to display n:
  a pinned item renders only there (its copy on other displays is parked off-screen).
  `sketchybar --query displays` lists each `arrangement-id` with its frame.
- The two tools number screens in opposite order here. SketchyBar display 1 = DELL
  (frame at 0,0), 2 = built-in. AeroSpace monitor 1 = built-in, 2 = DELL
  (`monitor-is-main` is true for the DELL). A fixed "display N = monitor N" would
  highlight exactly the wrong bars.
- One AeroSpace call gives everything needed per workspace:
  `list-workspaces --all --format '%{workspace}|%{monitor-id}|%{workspace-is-visible}'`.
  `list-monitors --format '%{monitor-id}|%{monitor-is-main}'` names the main monitor.
- Item scripts run once per item per event, never per display.
- **Which events fire (measured with a logging probe item):**

  | action | `exec-on-workspace-change` | SketchyBar `space_change` | `display_change` | `space_windows_change` |
  |---|---|---|---|---|
  | workspace switch | yes (with PREV) | never | yes | only if windows move |
  | move workspace to other monitor, windows on it | **no** | never | yes | yes |
  | same, empty workspace | **no** | never | **no** | **no** |

  `display_change` follows the *focused window's* display. The only hook that covers
  every move is AeroSpace's `on-focused-monitor-changed` (focus follows the moved
  workspace), already used in this config for `move-mouse monitor-lazy-center`.
- `move-workspace-to-monitor` does not swap: the vacated monitor shows some other
  workspace, so **both** screens change.
- An empty workspace that stays visible is not destroyed; only one that loses focus
  while hidden is.
- Touching any file under the sketchybar config dir hot-reloads the bar.
- sketchybar reports command errors on stdout with exit status 0.

## Approaches considered

1. **One item per (workspace, display), pinned; one script per workspace updates all of
   its items.** Chosen. Does exactly what was asked; the other screen's workspace stays
   visible and clickable on both bars. Costs one extra item per workspace per extra
   display (4 instead of 2 now).
2. **One item per workspace, shown only on the monitor where it is visible** (`display=`
   set on every event); hidden workspaces on all bars. Rejected by the user: the other
   screen's workspace disappears from a bar, so it can't be clicked from there.
3. **A single item with per-display properties.** Not available: SketchyBar 2.24.1 has
   no per-display `--set` (manual checked).

## Design

- **Items.** `space.<W>` pinned to display 1 is the *controller*: subscribed, runs
  `plugins/space.sh <W>`. `space.<W>.<D>` for each further display D: same styling,
  pinned to D, no script. The controller creates, styles and removes its siblings.
  With a single display nothing changes from today.
- **Pairing display ↔ monitor**, computed on every run from live data, never hardcoded:
  the main monitor ↔ the display whose frame starts at 0,0; any remaining ones paired
  in list order. Exact for one or two monitors; best effort beyond.
- **Highlight.** An item is highlighted iff its workspace is `workspace-is-visible` on
  the monitor paired with its display. Global focus decides nothing any more, so the
  trigger's `FOCUSED_WORKSPACE` is no longer used (this also closes review item M4, the
  stale-payload race).
- **Icon strip.** Computed once per workspace, applied to every sibling.
- **Who creates what.** Each controller creates its own missing siblings before rendering,
  so nothing ever renders an item that doesn't exist. Brand-new workspaces have no
  controller yet, so the single-reconciler rule from the fix pass stays: the item of the
  workspace just left creates all items for a new workspace and renders them. Siblings
  for a display that isn't connected are kept: they render nowhere and come back with
  the display. A dead workspace's controller removes all of its items.
- **Triggers.**
  - `exec-on-workspace-change` → `aerospace_workspace_change`, as now (switch, new,
    destroyed).
  - `on-focused-monitor-changed` → the same trigger, in addition to the existing
    `move-mouse monitor-lazy-center`, which is invoked through the CLI so the user's
    mouse behavior is unchanged. Covers every move between monitors.
  - SketchyBar's built-in `space_windows_change` → render-only path on the controllers:
    strips follow windows opening, closing and moving. No reconcile on this path.
- **AeroSpace silent** (not up, restarting): scripts leave the bar alone; `items/spaces.sh`
  retries for up to two minutes at load (both from the fix pass, unchanged).

## Calls made by the executor (not explicitly agreed item by item)

- The strips refresh (review item 4) is **in**: the user gave a blanket "I agree with
  all" after it was proposed with a recommendation. One subscription to remove if
  unwanted.
- Item naming `space.<W>` / `space.<W>.<D>`; display 1 is always the unpinned-looking
  name so single-display setups are byte-for-byte today's behavior.
- `PREV_WORKSPACE` is set to the focused workspace on the monitor-change trigger, so
  the single-reconciler rule keeps working there.

## Left to the builder

- Batching the sibling `--set` calls into one IPC message.
- The test scripts (hermetic ones with stand-in `sketchybar`/`aerospace`, plus live
  checks), and updating the two earlier live tests for the new item names.

## Out of scope

The `stack` item, AeroSpace bindings, `skhdrc`, `borders`, yabai.

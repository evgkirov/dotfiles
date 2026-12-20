# Per-monitor space highlight Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Each monitor's SketchyBar highlights the AeroSpace workspace visible on *that* monitor — one pinned item per (workspace, display), one script per workspace.

**Architecture:** `space_item.sh` holds every helper: naming, the display↔monitor pairing, item creation, reconcile and render. `plugins/space.sh <W>` is the per-workspace controller (guard → dead check → reconcile rule → ensure own items → render). `items/spaces.sh` builds everything at load (with the fix-pass retry). AeroSpace's two callbacks both fire the same SketchyBar event; SketchyBar's built-in `space_windows_change` is a render-only wake-up for the strips.

**Tech Stack:** bash; SketchyBar 2.24.1 CLI + `jq`/`awk`; AeroSpace 0.22.2-Beta CLI and TOML callbacks.

**Spec:** `docs/superpowers/specs/2026-12-20-per-monitor-space-highlight-design.md`

## Global Constraints

- Item names: `space.<W>` is the display-1 item and the only one with a script; `space.<W>.<D>` (D ≥ 2) has no script.
- Pairing is computed on every run, never hardcoded: the monitor with `monitor-is-main` true ↔ the display whose frame starts at 0,0; all remaining displays (by `arrangement-id`) ↔ remaining monitors (in `list-monitors` order), truncated to the shorter list.
- An item is highlighted iff `<W>|<monitor of its display>|true` is a line of
  `aerospace list-workspaces --all --format '%{workspace}|%{monitor-id}|%{workspace-is-visible}'`.
- No script reads `FOCUSED_WORKSPACE`.
- AeroSpace silent (empty output or non-zero exit) → the script exits 0 without touching the bar.
- Any save under `.config/sketchybar/` hot-reloads the bar: wait ≥ 4 s between an edit and a live test.
- sketchybar reports command errors on stdout with exit status 0: match captured text, never exit codes.
- Commits: MCGA message shown to the user and confirmed before `git commit` (repo rule). The three tasks change the same files, so the work lands as one feature commit plus one docs commit at the end.

## Review Focus

1. **A display appears mid-session** (monitor replugged): its bar must get items at the next event. Pinned by H8.
2. **AeroSpace and SketchyBar disagree on how many screens exist:** an unpaired display gets no highlight, never a wrong one. Pinned by H4.
3. **`--query displays` fails or is empty:** no crash, nothing highlighted, items still styled. Pinned by H11.
4. **The focused workspace is not the visible one a bar cares about** (payload says something else): render must ignore it. Pinned by H5 (run with a wrong `FOCUSED_WORKSPACE`).
5. **A moved workspace is empty** (no SketchyBar event at all): the bars must still follow. Pinned by L4.

---

### Task 1: Per-display items, pairing, per-monitor highlight

**Files:**
- Modify: `.config/sketchybar/plugins/space_item.sh`
- Modify: `.config/sketchybar/plugins/space.sh` (keep `+x`)
- Modify: `.config/sketchybar/items/spaces.sh`
- Test: `.superpowers/sdd/2026-12-20-per-monitor-space-highlight/test-hermetic.sh`, `test-live.sh` (git-ignored workspace)

**Interfaces (produced; later tasks and tests rely on these):**
- `space_item_name <ws> <display>` → prints `space.<ws>` for display 1, else `space.<ws>.<display>`.
- `display_monitor_pairs` → one `<display> <monitor-id>` line per pair.
- `load_state` → sets globals `WS_TABLE` (`<ws>|<monitor-id>|<visible>` lines) and `PAIRS`; returns 1 when AeroSpace is silent.
- `create_space_item <ws> <display>` → idempotent, race-tolerant; 0 once the item exists.
- `ensure_space_items <ws>` → creates `space.<ws>` and `space.<ws>.<D>` for every display in `PAIRS`.
- `remove_space_items <ws>` → removes every existing `space.<ws>` / `space.<ws>.<D>`.
- `reconcile_space_items` → for each workspace of `WS_TABLE` lacking its display-1 item: `ensure_space_items` + `render_space`.
- `render_space <ws>` → highlight per display + strip, one `sketchybar` message for all of the workspace's items.

- [ ] **Step 1: Write the hermetic test with stand-ins**

`test-hermetic.sh` puts two fakes first on `PATH` and runs the real scripts:

- fake `sketchybar`: appends `"$*"` to `$SLOG`; `--query NAME` → 0 iff NAME is a line of `$SEXIST`, else 1; `--query bar` → `{"items":[…lines of $SEXIST…]}`; `--query displays` → contents of `$SDISPLAYS`; `--add item NAME …` appends NAME to `$SEXIST`; `--remove NAME` removes it; everything else exit 0.
- fake `aerospace`: `list-workspaces --all …` → contents of `$AWS_TABLE`; `list-monitors …` → contents of `$AMONITORS`; `list-workspaces --focused` → `1`; anything else → nothing.

`run()` executes `plugins/space.sh` with `CONFIG_DIR=$CFG NAME=<name> AEROSPACE=<fake>`, given `WS`, `PREV_WORKSPACE`, `FOCUSED_WORKSPACE`, `SEXIST`, `$SDISPLAYS`, `$AMONITORS`, `$AWS_TABLE`; `count()` counts log lines matching a fixed string.

Assertions (each prints PASS/FAIL, any FAIL exits 1):

| # | given | expect |
|---|---|---|
| H1 | displays `[{arrangement-id:1,frame:{x:0,y:0}},{arrangement-id:2,frame:{x:-1512,y:262}}]`, monitors `1 false⏎2 true` | `display_monitor_pairs` = `1 2⏎2 1` |
| H2 | one display at 0,0; monitors `1 true` | `1 1` |
| H3 | displays 1 (0,0), 2, 3; monitors `7 true⏎3 false⏎5 false` | `1 7⏎2 3⏎3 5` |
| H4 | displays 1, 2, 3; monitors `7 true⏎3 false` | `1 7⏎2 3` only |
| H5 | table `1\|2\|true⏎B\|1\|true⏎C\|''\|false`, pairs `1 2⏎2 1`, all items exist, `FOCUSED_WORKSPACE=C` | run WS=1 → `--set space.1 …icon.highlight=on`, `--set space.1.2 …icon.highlight=off`; WS=B → `space.B` off, `space.B.2` on; WS=C → both off |
| H6 | — | `space_item_name B 1`=`space.B`, `B 2`=`space.B.2`, `B 3`=`space.B.3` |
| H7 | WS=B, existing `space.B` only, 2 displays | exactly one `--add item space.B.2 left`, its `--set` contains `display=2`, no `--subscribe space.B.2`, and a `--move space.B.2 after space.B` |
| H8 | as H7 with 3 displays | also creates `space.B.3`, moved after `space.B.2` |
| H9 | table without B, existing `space.B`, `space.B.2`, run WS=B NAME=space.B | `--remove space.B` and `--remove space.B.2` logged; no `--set` |
| H10 | table `1⏎B⏎C`, existing `space.1 space.B`, 2 displays | run WS=1 PREV=1 → `space.C` and `space.C.2` added and `--set` rendered; run WS=B PREV=1 → no `--add` |
| H11 | `$SDISPLAYS` empty, table `1\|9\|true`, existing `space.1` | exit 0; `--set space.1 …icon.highlight=off`; no `space.1.2` |
| H12 | `$AWS_TABLE` empty (and separately fake exiting 1), existing `space.1` | exit 0; log empty; `space.1` still in `$SEXIST` |

- [ ] **Step 2: Run it to see it fail**

Run: `test-hermetic.sh`; Expected: FAIL on H1 (no `display_monitor_pairs`) and H5–H12.

- [ ] **Step 3: Implement the helpers, the controller and the load path**

`space_item.sh`: keep `AEROSPACE` seam, `SPACES_END`, `ensure_spaces_anchor`, the strip code. Add the Interfaces above. `create_space_item` builds one message: `--add item NAME left`, `--set NAME display=<D>` + today's styling + `click_script`; for display 1 also `--subscribe NAME aerospace_workspace_change` and `script=`; then `--move` — display 1 `before "$SPACES_END"`, D ≥ 2 `after` the item of D−1; capture output, `""` or `*already exists*` → 0, else print to stderr and return 1. `render_space` computes the strip once, then one `sketchybar` message with a `--set` per pair (no pair → display 1 unhighlighted). `display_monitor_pairs` = `sketchybar --query displays | jq` (`sort_by(.["arrangement-id"])`, `D <id> main` for the display at 0,0, `D <id> -` otherwise) + `aerospace list-monitors --format 'M %{monitor-id} %{monitor-is-main}'` piped to one `awk`.

`plugins/space.sh`: `load_state || exit 0`; if `$WS` is not a workspace name in `WS_TABLE` → `remove_space_items "$WS"; exit 0`; the fix-pass single-reconciler rule (`PREV_WORKSPACE` names an existing item → only its controller runs `reconcile_space_items`; otherwise everyone does) calling `reconcile_space_items`; `ensure_space_items "$WS"`; `render_space "$WS"`.

`items/spaces.sh`: keep events + anchor + retry; replace the build loop with `load_state`-guarded `reconcile_space_items`; the retry branch renders each workspace after it.

- [ ] **Step 4: Run the hermetic test to see it pass**

Run: `test-hermetic.sh`; Expected: `PASS (hermetic)`.

- [ ] **Step 5: Write the live test for Task 1 and run it**

`test-live.sh t1` derives expectations from AeroSpace (main monitor ↔ display at 0,0; other ↔ other):

- L1: for every workspace W and display D: item `$(space_item_name W D)` exists; its `bounding_rects` has exactly the key `display-D`; `icon.highlight` is on iff W is visible on the monitor paired with D; its `click_script` is `/opt/homebrew/bin/aerospace workspace W`.
- L2: create `T1-probe` via `aerospace workspace` on the focused monitor → its two items appear, the one on the focused monitor's display highlighted, the previously visible workspace there no longer highlighted; return → both probe items gone, L1 holds again.
- L8: the runtime items sit right of the other space items and left of the first non-space item shown, on each display.

Run: `test-live.sh t1`; Expected: `PASS (t1)`.

### Task 2: Follow moves between monitors

**Files:**
- Modify: `.config/aerospace/aerospace.toml` (`on-focused-monitor-changed`)
- Test: `test-live.sh t2`

**Interfaces:** consumes `aerospace_workspace_change` + `PREV_WORKSPACE` (Task 1 / fix pass). Produces: nothing downstream.

- [ ] **Step 1: Write the failing live test**

`test-live.sh t2`: record visible workspace per monitor; `aerospace move-workspace-to-monitor --wrap-around next`; after 2 s assert L1 (re-derived from AeroSpace); move back; assert the recorded layout is restored and L1 holds. Mouse: the mouse position (read via `osascript -l JavaScript … $.NSEvent.mouseLocation`) lies on the now-focused monitor whenever it lay on the previously-focused one before the move.

- [ ] **Step 2: Run it to see it fail**

Run: `test-live.sh t2`; Expected: FAIL on the post-move L1 (display 1 still highlights the moved workspace).

- [ ] **Step 3: Add the trigger to the existing callback**

```toml
on-focused-monitor-changed = ['/bin/bash', '-c',
    '/opt/homebrew/bin/aerospace move-mouse monitor-lazy-center; /opt/homebrew/bin/sketchybar --trigger aerospace_workspace_change PREV_WORKSPACE=$(/opt/homebrew/bin/aerospace list-workspaces --focused)'
]
```
Validate with `aerospace reload-config --dry-run --no-gui` before saving (`auto-reload-config = true`), then `aerospace reload-config`.

- [ ] **Step 4: Run `test-live.sh t2` → `PASS (t2)`**

- [ ] **Step 5: Add the empty-workspace case to `test-live.sh t2` and run it**

Create empty `T2-empty` on the focused monitor, move it (`--wrap-around next`), assert L1 after 2 s, then restore: for each monitor, `aerospace focus-monitor <id>` + `aerospace workspace <workspace originally visible there>`, ending on the originally focused one; assert the recorded layout and L1. Expected: `PASS (t2)`.

### Task 3: Icon strips follow windows

**Files:**
- Modify: `.config/sketchybar/plugins/space_item.sh` (controller subscription), `.config/sketchybar/plugins/space.sh` (render-only path)
- Test: `test-live.sh t3`

- [ ] **Step 1: Write the failing live test**

`test-live.sh t3`: `before=$(label of the focused workspace's display-1 item)`; `open -na Ghostty`; after 3 s `during` must differ from `before` and contain one more `󰞷`; kill that new Ghostty process; after 3 s the label equals `before`. Restore: quit the spawned process if still alive.

- [ ] **Step 2: Run it to see it fail** — Expected: FAIL (`during` == `before`).

- [ ] **Step 3: Implement**

`create_space_item` (display 1) subscribes to `aerospace_workspace_change space_windows_change`. In `plugins/space.sh`, before the dead check: `if [ "$SENDER" = space_windows_change ]; then load_state || exit 0; render_space "$WS"; exit 0; fi`.

- [ ] **Step 4: Run `test-live.sh t3` → `PASS (t3)`**

- [ ] **Step 5: Port the fix-pass checks that still apply and run everything**

`test-live.sh misc`: 10 concurrent `create_space_item __i1 1` → nothing printed, item exists; `items/spaces.sh` with a stand-in `aerospace` failing twice after `sketchybar --remove '/^space\./'` → within 10 s every workspace has both items and L1 holds. Run `test-hermetic.sh` + `test-live.sh all`; Expected: all PASS.

- [ ] **Step 6: Commit (after the user confirms the messages)**

```bash
git add docs/superpowers/specs/2026-12-20-per-monitor-space-highlight-design.md docs/superpowers/plans/2026-12-20-per-monitor-space-highlight.md
git commit -m "<MCGA docs message>"
git add .config/aerospace/aerospace.toml .config/sketchybar/items/spaces.sh .config/sketchybar/plugins/space.sh .config/sketchybar/plugins/space_item.sh
git commit -m "<MCGA feature message>"
```

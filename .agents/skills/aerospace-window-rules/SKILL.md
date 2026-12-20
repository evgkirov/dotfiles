---
name: aerospace-window-rules
description: Add or update AeroSpace window rules in .config/aerospace/aerospace.toml so selected apps open on specific workspaces. Use whenever the user asks to assign an app to a workspace, move an app's windows to a workspace, change which workspace an app opens on, or add/update on-window-detected rules in the dotfiles repo. Handles looking up app bundle IDs, preserving the existing TOML rule format and comments, and sorting rules alphabetically by workspace.
---

# AeroSpace Window Rules

Edit `.config/aerospace/aerospace.toml` in the current repo root. Keep the file's existing style and use the `config-version = 2` `on-window-detected` string form.

## 1. Resolve each app

For every app the user names:

1. Find its `.app` bundle. Check `/Applications`, `~/Applications`, `/System/Applications`, and `/System/Applications/Utilities`; if not found there, use:
   ```sh
   mdfind "kMDItemFSName == '<Name>.app'"
   ```
   Match the app name case-insensitively and tolerate an optional `.app` suffix in the user's request.
2. Read the bundle ID from the app's `Contents/Info.plist`:
   ```sh
   BUNDLE_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP_PATH/Contents/Info.plist")
   ```
   (`mdls -name kMDItemCFBundleIdentifier -r "$APP_PATH"` also works if Spotlight has indexed it, but the PlistBuddy fallback is reliable for newly installed apps.)
3. Pick a friendly name for the `if` comment: use `CFBundleDisplayName`, then `CFBundleName` from the same plist, then the `.app` filename without `.app`. Examples: `Orion`, `Mail`, `Slack`, `Ghostty`.

If the app cannot be found, or multiple bundles match, ask the user which app they meant instead of guessing the bundle ID.

## 2. Choose the workspace comment

Every `run` line must end with a comment explaining the semantic meaning of that workspace's name:

```toml
run = 'move-node-to-workspace C', # Communications
```

- If the target workspace already has rules in `on-window-detected`, reuse its exact existing comment for consistency.
- If the workspace has no existing rule and the user did not state its meaning, ask the user what the comment should say; do not invent a label.
- When several rules target the same workspace, give all of them the same comment.

## 3. Edit the config

Keep the window rules block at the bottom of the file, preceded by `# Window rules`. If `on-window-detected` does not exist yet, append that block to the end of the file.

Each rule is a multiline object in exactly this shape:

```toml
    {
        if = 'test %{app-bundle-id} = <bundle-id>', # <Friendly Name>
        run = 'move-node-to-workspace <Workspace>', # <Semantic>
    },
```

Rules and ordering:

- Add one rule per app; when the user assigns several apps to the same workspace, add a separate object for each.
- If a rule already exists for that bundle ID, update its workspace/comment rather than adding a duplicate.
- Sort the rule objects alphabetically by workspace name (the workspace named in `move-node-to-workspace`). Break ties within the same workspace alphabetically by friendly app name.
- Preserve the existing indentation, trailing commas, blank lines, comments, and all configuration outside the window rules block.

After editing, re-read the `on-window-detected` section to verify the comments, ordering, and absence of duplicates.

## 4. Report

Briefly summarize the bundle IDs looked up, the workspace assignments, and the rules added or updated. AeroSpace's `auto-reload-config = true` usually picks up the change; no manual reload is needed.

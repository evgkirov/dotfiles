---
name: sync-external-docs
description: Use when the External documentation table in AGENTS.md may be missing tracked projects, tools, or documentation links in this dotfiles repo, such as after adding a new `.config/` directory or when asked to update, audit, or refresh documentation links in AGENTS.md.
---

# Sync External Documentation Links

Keep the `## External documentation` table in `AGENTS.md` complete and accurate so future agents know where to find upstream docs for configs in this repo.

## Workflow

1. Read `AGENTS.md` from the repo root. Find the `## External documentation` section and collect the config paths already listed in the first column. If the section is missing, add it before `## Git conventions` (or at the end if that heading is absent), including this intro and table header:

   ```markdown
   When editing config for one of these tools, consult its documentation first. Repo conventions in this file take precedence over upstream docs, and check the installed version if syntax looks different (`<tool> --version`, `--help`, or `man <tool>`).

   | Config | Tool | Docs |
   | --- | --- | --- |
   ```

2. Find tracked configured projects:

   ```sh
   git ls-files .config | awk -F/ 'NF >= 3 {print $2}' | sort -u
   ```

   Use `git ls-files` rather than `ls .config` so gitignored app state, auth, and runtime directories are not mistaken for projects. A project already represented by a row—including aliases such as `.config/op` for the 1Password CLI—is not missing. Skip directories that hold only runtime state or lockfiles rather than user-editable config, and skip non-project tooling unless it has a meaningful config to document.

3. For each missing project:

   - Find its canonical official documentation. Prefer a dedicated docs site over a repo README, and a config/guide page over a landing page. Use web search when the URL is not obvious, and stay on official sources.
   - Verify the URL resolves with a 2xx response before adding it, for example:

     ```sh
     curl -s -o /dev/null -w '%{http_code}\n' -L --max-time 10 <url>
     ```

   - Use the tool's official display name.
   - If no usable public docs exist or the link cannot be verified, skip it and mention it in the report instead of guessing.

4. Edit `AGENTS.md`:

   - Preserve all existing rows, headings, and surrounding prose.
   - Keep the table sorted alphabetically by Tool (case-insensitive), inserting new rows in the correct position and preserving the existing column padding/alignment style:

     ```markdown
     | `.config/<name>/` | <Tool> | <url> |
     ```

   - Keep one row per project; do not duplicate a tool because it has multiple config paths.
   - Leave existing rows unchanged unless the user asked to audit broken links and a replacement has been verified.

5. Verify and report:

   - Re-read the final table and confirm the added rows are well-formed, config paths exist and are tracked, and links return 2xx.
   - Briefly list the rows added and any notable candidates skipped, with the reason.

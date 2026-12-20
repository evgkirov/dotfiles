# Dotfiles

macOS dotfiles managed with GNU Stow. The repo root is the stow directory — any file/directory structure here (except ignored paths) gets symlinked into `$HOME`.

## Neovim plugin config conventions

- `vim.pack.add()` must be the first statement in every `plugin/*.lua` file
- `vim.keymap.set` spacing: adjacent single-line keymaps are grouped together (no blank line between); adjacent multiline keymaps or a mix of single-line and multiline keymaps must be separated by a blank line

## External documentation

When editing config for one of these tools, consult its documentation first. Repo conventions in this file take precedence over upstream docs, and check the installed version if syntax looks different (`<tool> --version`, `--help`, or `man <tool>`).

| Config                  | Tool               | Docs                                                                      |
| ----------------------- | ------------------ | ------------------------------------------------------------------------- |
| `.config/aerospace/`    | AeroSpace          | https://nikitabobko.github.io/AeroSpace/guide                             |
| `.config/btop/`         | btop               | https://github.com/aristocratos/btop#configurability                      |
| `.config/fish/`         | fish               | https://fishshell.com/docs/current/                                       |
| `.config/ghostty/`      | Ghostty            | https://ghostty.org/docs/config                                           |
| `.config/homebrew/`     | Homebrew           | https://docs.brew.sh/Tap-Trust                                            |
| `.config/karabiner/`    | Karabiner-Elements | https://karabiner-elements.pqrs.org/docs/                                 |
| `.config/lazydocker/`   | lazydocker         | https://github.com/jesseduffield/lazydocker/blob/master/docs/Config.md    |
| `.config/lazygit/`      | lazygit            | https://github.com/jesseduffield/lazygit/blob/master/docs/Config.md       |
| `.config/nvim/`         | Neovim             | https://neovim.io/doc/user/                                               |
| `.config/opencode/`     | OpenCode           | https://opencode.ai/docs/config/                                          |
| `.config/ps5cam/`       | ps5cam-macos       | https://github.com/gabrielrlima/ps5cam-macos                              |
| `.config/sketchybar/`   | SketchyBar         | https://felixkratz.github.io/SketchyBar/config/bar                        |
| `.config/skhd/`         | skhd               | https://raw.githubusercontent.com/asmvik/skhd/refs/heads/master/README.md |
| `.config/starship.toml` | Starship           | https://starship.rs/config/                                               |
| `.config/tmux/`         | tmux               | https://github.com/tmux/tmux/wiki                                         |
| `.config/yazi/`         | Yazi               | https://yazi-rs.github.io/docs/configuration/overview                     |

## Git conventions

For commits, use the "make-commits-great-again" skill.

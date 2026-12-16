# herdr

Config for [herdr](https://herdr.dev), the outer workspace/pane orchestrator. Fresh runs inside it as `fresh -a <project>`, coding agents run in sibling panes.

## Layout

| Path | Linked to | What it is |
|---|---|---|
| `config.toml` | `~/.config/herdr/config.toml` | Herdr config (the full commented template, with the active settings below) |
| `shell-hooks.zsh` | | Optional zsh hooks that flag long-running commands in the herdr sidebar (see below). Not linked; activated from `~/.extras` |

## Install (Arch)

Install herdr from https://herdr.dev (`herdr update` upgrades it). The link of `~/.config/herdr/config.toml` is listed in `../../links-workstation.txt`. Alacritty starts herdr directly
(`[terminal.shell] args = ["-l", "-c", "herdr"]` in `../alacritty/arch/.alacritty.toml`).

No systemd unit is needed: the herdr server keeps workspaces, tabs, panes and working folders itself (`~/.config/herdr/session.json`, snapshots in `session-snapshots/`). Detach with `prefix+q`.

The old tmux setup lives in `archive/tmux/`.

## Active settings

| Setting | Value | Why |
|---|---|---|
| `keys.prefix` | `ctrl+b` | herdr's default. Frees `Ctrl+Space` for Fresh completion; the cost is Fresh's `Ctrl+B` (toggle file explorer), which herdr now takes as its prefix |
| `keys.previous_tab` / `next_tab` | herdr defaults | Direct tab chords are not set: herdr rejects PageUp/PageDown as binding keys, and `super+pageup` is a built-in scroll |
| `keys.detach` | `prefix+q` | |
| `keys.workspace_picker` / `new_workspace` | `prefix+s` / `prefix+shift+c` |
| `keys.new_tab` / `rename_tab` / `rename_pane` | `prefix+c` / `prefix+comma` / `prefix+shift+p` | |
| `terminal.default_shell` | `/usr/bin/zsh` | |
| `theme.custom.active_row_bg` | `#3A2800` | Dark orange tint behind the active workspace row; herdr has no setting for the active row's text color |
| `ui.accent` | `#EFA504` | Orange highlight (nukycolors "yellow") for the active workspace, tab and pane border |
| `theme.name` | `terminal` | Uses the terminal's own colors |
| `ui.mouse_capture`, `ui.copy_on_select` | `true` | |
| `ui.prompt_new_tab_name` | `false` | New tabs are created immediately |
| `ui.window_title` | `{hostname}: {workspace}` | |
| `ui.sound.enabled` | `false` | |
| `worktrees.directory` | `~/.herdr/worktrees` | |
| `advanced.scrollback_limit_bytes` | `10000000` | |

Everything else is left at herdr's defaults (commented out in the file).

## Notes

- Apart from the prefix, every herdr action goes through `prefix+<key>`, so it does not collide with Fresh's keybindings (see `../fresh/docs/keybindings.md`).
- `super+…` chords depend on the terminal forwarding them. `super+left`/`super+a` are valid herdr bindings; PageUp/PageDown/Home are not accepted as binding keys at all.
- Restart the herdr server after editing the config.

## Ctrl+Tab to switch Fresh tabs (Windows Terminal + SSH + herdr)

Fresh binds `Ctrl+Tab` / `Ctrl+Shift+Tab` to the next / previous open tab (`../fresh/config.json`, rows #57 and #58 in `../fresh/docs/keybindings.md`). A terminal normally cannot tell `Ctrl+Tab` from `Tab`, so every hop between the keyboard and Fresh has to cooperate. This is confirmed working with Windows Terminal, SSH, herdr and Fresh:

1. **Windows Terminal must not use the keys itself.** It switches its own tabs with `Ctrl+Tab` / `Ctrl+Shift+Tab` by default. Unbind both in its `settings.json`, in the `"actions"` array:
   ```json
   { "command": "unbound", "keys": "ctrl+tab" },
   { "command": "unbound", "keys": "ctrl+shift+tab" }
   ```
2. **herdr needs no setting, but must not bind them either.** Its tab bindings are all `prefix+…` and the direct tab shortcuts (`keys.indexed.tabs`) are unset, so it does not consume the keys. Do not assign `ctrl+tab` or `ctrl+shift+tab` to a herdr action. herdr relays the enhanced keyboard protocol to the pane app that asks for it.
3. **Fresh asks for the enhanced keyboard protocol** (`editor.keyboard_disambiguate_escape_codes`, on by default), which is what makes the terminal send a distinct sequence for `Ctrl+Tab`.

If the keys do nothing, run **Calibrate Input** from Fresh's command palette and press `Ctrl+Tab`: if it only reports a plain `Tab`, one of the hops above is swallowing it. Fresh's default `Ctrl+PageDown` / `Ctrl+PageUp` switch tabs without the keyboard protocol and are the fallback.

## Sidebar colors

`[ui.sidebar.spaces].rows` styles the space rows: workspace name in bold white (`#FFFFFF`), branch in a dimmer green (`#00A020`, toned down from the `#00D22B` used in Fresh's theme). The agent rows (`[ui.sidebar.agents]`) are left at their defaults.

## Shell hooks: long-running commands in the sidebar

Herdr only shows a state dot for panes that report as an agent; a plain command (build, test run, script) leaves the pane `unknown`. `shell-hooks.zsh` makes a pane report itself: a command that runs longer than 2 seconds turns the pane `working`. When the command ends, the hook releases the pane, so a command does not show `done`. The hook does not report on a pane that has a coding agent. Commands shorter than the delay never call herdr, and all herdr calls run in the background, so the prompt is not slowed down.

**Activate:** the file is not linked into `$HOME` on purpose. Add this line at the bottom of `~/.extras` (the file for personal shell additions, sourced at shell start) and open a new shell or pane:

```zsh
# optional, set before the source line
# HERDR_HOOK_DELAY=5
# HERDR_HOOK_SKIP+=(my-interactive-tool)
source ~/workspace/dotfiles/linux/herdr/shell-hooks.zsh
```

Use the `source` line, not a pasted copy of the file: a copy keeps running the old code after the module changes.

**Deactivate:** remove the line (new shells), or `export HERDR_HOOK_DISABLE=1` in the current shell.

| Setting | Default | Meaning |
|---|---|---|
| `HERDR_HOOK_DELAY` | `2` | Seconds a command must run before the pane is flagged |
| `HERDR_HOOK_SKIP` | editors, pagers, `ssh`, `fzf`, shells (`zsh`, `bash`, `sh`, `fish`), `exec`, and the agents (`claude`, `codex`, `gemini`, `cursor`, `opencode`, `copilot`) | Commands never flagged: interactive programs would show `working` the whole time they are open, and agents report their own state. Only the first word is checked (`sudo vim` is matched as `sudo`) |

Notes:
- The hooks do nothing outside herdr (they check `HERDR_ENV` and `HERDR_PANE_ID`) or in non-interactive shells.
- Reports use the source `shell-hook` and the agent label `shell`, separate from the agent integrations, and carry a microsecond `--seq` so a late `working` report can never overwrite the `idle` of a command that already ended.
- After the first flagged command a pane stays in the sidebar as `idle`/`done`; it is not released.
- The sidebar name is the foreground process (program name plus arguments, `~` for `$HOME`, cut at 40 characters), for example `dotnet run` instead of just `shell`. It is looked up with `herdr pane process-info` shortly after the pane turns `working` and stays after the command ends. The agent label itself is always `shell`.
- The pane message shows the first 80 characters of the command and, when it ends, `exit <code>`. The code can be wrong if another `precmd` hook (for example the prompt theme) runs first.
- The sidebar uses the built-in agent colors; custom colors are not possible per source.

## Validating

`herdr config check` validates the linked config. Reload a running server with `herdr server reload-config`.

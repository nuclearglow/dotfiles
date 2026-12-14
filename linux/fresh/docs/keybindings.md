# Fresh Keybindings

This table lists **all 58 custom keybinding overrides** configured for Fresh.

- **Live config:** `~/.config/fresh/config.json`
- **Source in this repo:** `fresh/config.json` (symlinked to the live config, see `links-workstation.txt`)
- **Base keymap:** `vscode`, which inherits Fresh's `default` map
- **Scope:** These are the custom overrides. Non-conflicting bindings inherited from the base maps remain active.
- **Super:** The Windows/Super key, equivalent to VS Code's `meta` modifier on Linux.
- **Normal:** Editor context. **Terminal:** Fresh's embedded terminal. **Global:** All Fresh contexts.

| # | Keybinding | Fresh action | Context | Purpose / VS Code correspondence |
|---:|---|---|---|---|
| 1 | `Ctrl+W` | `close_tab` | `normal` | Close the current tab, matching the VS Code default. |
| 2 | `Ctrl+H` | `replace` | `normal` | Replace in the current buffer. Fresh also aliases Ctrl+Backspace to this action. |
| 3 | `Ctrl+Shift+P` | `command_palette` | `global` | Open the command palette. |
| 4 | `Ctrl+Shift+E` | `focus_file_explorer` | `normal` | Focus the file explorer. |
| 5 | `Ctrl+Shift+F` | `open_live_grep` | `normal` | Find in files using Live Grep. |
| 6 | `Ctrl+Shift+H` | `start_search_replace` | `normal` | Open project-wide search and replace. |
| 7 | `Ctrl+,` | `open_settings` | `normal` | Open Fresh settings. |
| 8 | `Alt+Shift+F` | `format_buffer` | `normal` | Format the current buffer with its configured formatter. |
| 9 | ``Ctrl+` `` | `open_terminal_below` | `global` | Open a terminal below the editor, approximating VS Code's terminal toggle. |
| 10 | `Super+S` | `save` | `normal` | Save the current file. |
| 11 | `F3` | `lsp_goto_definition` | `normal` | Go to definition; replaces Fresh's default Find Next binding. |
| 12 | `F12` | `unbind` | `normal` | Remove Fresh's default Go to Definition binding, matching the VS Code override. |
| 13 | `Super+N` | `goto_line` | `normal` | Open Go to Line. |
| 14 | `Ctrl+Shift+I` | `lsp_code_actions` | `normal` | Open LSP code actions; closest available equivalent to applying Add Missing Imports. |
| 15 | `Ctrl+Shift+7` | `toggle_comment` | `normal` | Toggle the line comment; approximates Remove Comment Line. |
| 16 | `Ctrl+7` | `toggle_comment` | `normal` | Toggle the line comment; approximates Add Comment Line. |
| 17 | `Super+Shift+7` | `toggle_comment` | `normal` | Toggle the line comment; approximates Remove Comment Line. |
| 18 | `Super+7` | `toggle_comment` | `normal` | Toggle the line comment; approximates Add Comment Line. |
| 19 | `Super+Shift+A` | `command_palette` | `global` | Open the command palette. |
| 20 | `Super+Shift+P` | `command_palette` | `global` | Open the command palette. |
| 21 | `Ctrl+Shift+A` | `command_palette` | `global` | Open the command palette. |
| 22 | `Ctrl+Shift+Up` | `move_line_up` | `normal` | Move the current line or selection up. |
| 23 | `Ctrl+Shift+Down` | `move_line_down` | `normal` | Move the current line or selection down. |
| 24 | `Alt+Shift+Down` | `add_cursor_below` | `normal` | Add a cursor on the line below. |
| 25 | `Alt+Shift+Up` | `add_cursor_above` | `normal` | Add a cursor on the line above. |
| 26 | `Super+C` | `copy` | `normal` | Copy the selection. |
| 27 | `Super+Z` | `undo` | `normal` | Undo the last edit. |
| 28 | `Super+X` | `cut` | `normal` | Cut the selection. |
| 29 | `Super+V` | `paste` | `normal` | Paste from the clipboard. |
| 30 | `Super+Alt+T` | `open_terminal_below` | `global` | Open a terminal below the editor; closest equivalent to Toggle Terminal. |
| 31 | `Ctrl+Shift+T` | `open_terminal_below` | `global` | Open a new terminal below the editor. |
| 32 | `Super+Left` | `move_line_start` | `normal` | Move the cursor to the start of the line. |
| 33 | `Super+Right` | `move_line_end` | `normal` | Move the cursor to the end of the line. |
| 34 | `Super+Shift+Up` | `select_document_start` | `normal` | Select from the cursor to the start of the document. |
| 35 | `Super+Shift+Down` | `select_document_end` | `normal` | Select from the cursor to the end of the document. |
| 36 | `Super+Shift+Left` | `select_line_start` | `normal` | Select from the cursor to the start of the line. |
| 37 | `Super+Shift+Right` | `select_line_end` | `normal` | Select from the cursor to the end of the line. |
| 38 | `Shift+Home` | `select_line_start` | `normal` | Select to the exact line start rather than Fresh's smart-home position. |
| 39 | `Super+Up` | `move_document_start` | `normal` | Move the cursor to the start of the document. |
| 40 | `Super+Down` | `move_document_end` | `normal` | Move the cursor to the end of the document. |
| 41 | `Alt+Space` | `lsp_completion` | `normal` | Trigger LSP completion; kept as a fallback next to `Ctrl+Space`. |
| 42 | `Ctrl+Space` | `lsp_completion` | `normal` | Trigger LSP completion, as in VS Code. Free because herdr's prefix is `Ctrl+B`. |
| 43 | `Super+0` | `focus_file_explorer` | `normal` | Focus the file explorer from the editor. |
| 44 | `Super+0` | `focus_file_explorer` | `terminal` | Focus the file explorer from Fresh's embedded terminal. |
| 45 | `Super+1` | `prev_split` | `normal` | Focus the previous Fresh split. |
| 46 | `Super+1` | `prev_split` | `terminal` | Focus the previous Fresh split from the embedded terminal. |
| 47 | `Super+2` | `next_split` | `normal` | Focus the next Fresh split. |
| 48 | `Super+2` | `next_split` | `terminal` | Focus the next Fresh split from the embedded terminal. |
| 49 | `Ctrl+L` | `goto_lsp_symbol` | `normal` | Open Go to Symbol in File; replaces Fresh's default Go to Line on this chord (Go to Line stays on `Super+N`). `Ctrl+Q` keeps Fresh's default Quit. |
| 50 | `Ctrl+Shift+Home` | `unbind` | `normal` | Remove Fresh's default Select to Document Start binding. |
| 51 | `Ctrl+Shift+End` | `unbind` | `normal` | Remove Fresh's default Select to Document End binding. |
| 52 | `Ctrl+Home` | `unbind` | `normal` | Remove Fresh's default Move to Document Start binding in the editor. |
| 53 | `Ctrl+End` | `unbind` | `normal` | Remove Fresh's default Move to Document End binding in the editor. |
| 54 | `F1` | `unbind` | `normal` | Remove Fresh's Help binding, corresponding to the VS Code Show Commands removal. |
| 55 | `ScrollLock` | `toggle_maximize_split` | `normal` | Toggle the maximized Fresh split; closest equivalent to Toggle Maximized Panel. |
| 56 | `Ctrl+P` | `quick_open_files` | `global` | Quick Open in file mode, without the `>` prefix (`quick_open` and the command palette start in command mode). Same as VS Code's Go to File. |
| 57 | `Ctrl+Tab` | `next_buffer` | `normal` | Switch to the next open tab (wraps around). Needs a terminal and herdr that pass the keyboard protocol; `Ctrl+PageDown` is the default fallback. |
| 58 | `Ctrl+Shift+Tab` | `prev_buffer` | `normal` | Switch to the previous open tab. Fallback: `Ctrl+PageUp`. |

## Herdr integration

Herdr remains the **outer workspace and pane orchestrator**, while Fresh runs in named session mode (`fresh -a <project>`).

- **Ctrl+B is herdr's prefix**, so herdr takes it before Fresh does: Fresh's built-in `Ctrl+B` (toggle file explorer, from the `vscode` keymap) does not reach the editor. Use `Super+0` to focus the explorer. `Ctrl+Space` is free for Fresh completion.
- `Super+1` and `Super+2` navigate **Fresh's internal splits**, not herdr's outer panes.
- `Super+PageUp` and `Super+PageDown` are **not bound in Fresh**. (They were meant for herdr tab switching, but herdr cannot bind PageUp/PageDown, so they are simply unused.)
- Terminal shortcuts apply to Fresh's embedded terminal. Coding agents and development servers are intended to run in sibling herdr panes instead.
- Ctrl+Home, Ctrl+PageUp, and Ctrl+PageDown have no custom terminal-context overrides, so Fresh can pass those keys through to embedded terminal programs.

## Check against `herdr/config.toml`

Checked against `herdr/config.toml`:

- **One direct conflict.** Every herdr action binding is `prefix+<key>`; the only direct (non-prefix) chord herdr claims is the prefix itself, `ctrl+b`, which collides with Fresh's built-in toggle file explorer (see above); `Ctrl+Space` is Fresh's (#42). Herdr's `remote_image_paste = ctrl+v` is only active in `herdr --remote`.
- Everything after the prefix (`prefix+c`, `prefix+s`, `prefix+q`, ...) is consumed by herdr, so none of Fresh's bindings need to avoid those letters.
- **`Super+…` chords (#10, #13, #26–#48) only work if the terminal forwards them.** Alacritty's config in `docs/` has no keyboard bindings for Super, and it is unverified whether herdr passes the kitty keyboard protocol through to Fresh. Test `Super+S` inside herdr before relying on this group.

### Things to double-check

- **#54 removes `F1` Help.** `Ctrl+Q` is Fresh's default Quit again; `Ctrl+L` is Go to Symbol and shadows Fresh's default Go to Line on that chord.

## Check against Alacritty

Alacritty has its own default keybindings. They take a key before herdr and Fresh can see it. Checked against Alacritty 0.17.0 on Linux:

- **`Ctrl+Shift+F` and `Ctrl+Shift+B` clash with Fresh.** Alacritty starts its own search with these keys. `../alacritty/arch/.alacritty.toml` sets `action = "ReceiveChar"` for both keys, so they reach Fresh. `Ctrl+Shift+F` is #5 (`open_live_grep`).
- `Ctrl+Shift+C`, `Ctrl+Shift+V` and `Shift+Insert` copy and paste in Alacritty. Fresh does not use them.
- `Ctrl+Shift+Space` starts the vi mode of Alacritty. Fresh uses `Ctrl+Space` (#42), which is a different key.
- `Ctrl+0`, `Ctrl+=`, `Ctrl++` and `Ctrl+-` change the font size in Alacritty. No custom Fresh binding uses them. The `vscode` base keymap is not checked.
- `Shift+Home`, `Shift+End`, `Shift+PageUp` and `Shift+PageDown` scroll Alacritty only outside the alternate screen. herdr and Fresh use the alternate screen, so these keys reach them (#38 is safe).
- Alacritty binds no `Super` chord and no other `Ctrl+Shift` chord on Linux.
- **Calibrate Input** in Fresh confirmed that `Super+S` and `Ctrl+Shift+F` reach Fresh inside herdr.

## Compatibility notes

- Fresh aliases **Ctrl+H** and **Ctrl+Backspace**. Keeping Ctrl+H as Replace therefore also maps Ctrl+Backspace to Replace; the conflicting VS Code unbinding cannot be represented independently.
- Fresh has separate **toggle comment** behavior rather than distinct Add Comment Line and Remove Comment Line actions.
- **Alt+Enter → Change All Occurrences** was not ported because Fresh has no direct equivalent action.
- **F3** maps to Go to Definition. Fresh cannot reproduce VS Code's provider-dependent choice between Go to Declaration and Go to Implementation on the same key.
- The `open_terminal_below` bindings approximate terminal creation/toggling; Fresh has no exact `workbench.action.terminal.toggleTerminal` equivalent.
- No Emmet, Julia, Copilot, or tmux-specific mappings are included.
- A project-level `.fresh/config.json` `keybindings` array replaces the user-level array rather than appending to it.
- External configuration changes require a Fresh restart. When using daemon mode, restart the daemon as well; reattaching alone does not reload the config.

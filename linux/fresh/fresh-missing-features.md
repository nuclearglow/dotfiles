# Fresh: missing features and how we got around them

Gaps found while setting up Fresh 0.5.9 (herdr 0.9.1, Windows Terminal over SSH) as a VS Code replacement, and what was done about each. Everything here was checked against the real behavior of this build, mostly in throwaway Fresh instances driven through a pty. "Not verified" marks what could only be tested outside the real terminal chain.

## Overview

| # | Gap | Outcome | Where |
|---|---|---|---|
| 1 | Config keys from the setup guide do not exist | Own config on the real schema | `config.json` |
| 2 | Project config arrays replace the global ones | Repeat entries, template | `templates/angular-oxc.json` |
| 3 | Project-local `oxfmt`/`oxlint`/`stylelint` are not found | Project-relative commands | project `.fresh/config.json` |
| 4 | Saved workspace state overrides config | Wipe state while Fresh is stopped | procedure below |
| 5 | No colors for hidden/ignored explorer entries | Shared gray via a theme key | `themes/one-monokai-darker.json` |
| 6 | No Ctrl+Click go to definition | **No solution**, use `F3` | |
| 7 | No Angular template highlighting | Custom language pack | `languages/angular-template/` |
| 8 | No Angular language server setup | Wrapper plus `lsp.angular` | `bin/angular-language-server` |
| 9 | HTML tag names uncolored | Theme `property` color | theme |
| 10 | No Ctrl+Tab binding | Bound to next/previous tab | `config.json` |
| 11 | Explorer unsaved-changes dot cannot be turned off | Startup script hides it | `init.ts` |
| 12 | Diagnostics panel cannot open itself or be sized | Startup script | `init.ts` |
| 13 | No stylelint or SCSS language server | `stylelint-lsp` with a settings workaround | project config |
| 14 | Formatter defaults do not fit oxc | oxfmt per language | `config.json` |
| 15 | VS Code settings without an equivalent | Approximations, some dropped | listed below |
| 16 | Config changes cannot be reloaded from outside | Restart Fresh | |
| 17 | Misleading messages | Documented | |
| 18 | No CSS variable completion ("CSS Var Complete") | LSP proxy around the extension's server | `bin/css-variables-ls` |

## 1. The setup guide's config does not match 0.5.9

`docs/herdr_fresh_coding_agents_setup_guide.md` uses `ui.*`, `editor.auto_reload` and `lsp.oxlint.languages`. None of these exist. LSP servers are keyed by language name and hold an array of servers, and `tsx`/`jsx` are not separate languages (`typescript` covers ts/tsx/mts, `javascript` covers js/jsx/mjs). **Solution:** `config.json` is written against the real schema (`fresh --cmd config show` prints the effective one). External file changes are picked up by polling (`editor.auto_revert_poll_interval_ms`, 2000 ms), so there is nothing to enable.

## 2. Project config replaces arrays instead of merging them

A project `.fresh/config.json` `lsp.<language>` array (and `keybindings`) replaces the global one completely. An entry without `root_markers` makes Fresh use the open file's own folder as the LSP root, so tsserver misses `tsconfig.json` and reports a false "Decorators are not valid here" on `@Inject(...)`. **Workaround:** repeat every server entry with its `root_markers` in the project file. `languages.*` objects do merge per language, so the project only needs the fields it changes. The ready-made version is `templates/angular-oxc.json`.

## 3. Project-local tools are not found

Bare commands (`oxfmt`, `oxlint`, `stylelint-lsp`'s helpers) are resolved on Fresh's `PATH`, which does not include a project's `node_modules/.bin`. Symptoms: status bar `Formatter 'oxfmt' not found`, and the oxlint server failing to start. **Workaround:** the project config uses `./node_modules/.bin/oxfmt` and `./node_modules/.bin/oxlint` for formatters, the save action and the oxlint server. The global `config.json` keeps the bare commands as a fallback for projects that install them globally.

## 4. Saved workspace state beats the config

Each project has a saved workspace state (`~/.local/share/fresh/workspaces/<project>.ws-*.json`) that restores tabs, layout and explorer flags (`show_hidden_files`, `show_gitignored_files`). A changed `file_explorer.show_hidden` or `show_gitignored` does not apply to a project that already has state. There is no option to restore the layout but not these flags (`restore_previous_session: false` and `--no-restore` drop the whole session). **Workaround:** stop Fresh, back up and delete the project's `*.ws-*.json` (keep `trust.json` and `env.json` in the subfolder, or Fresh asks about trust again), start Fresh. The running Fresh rewrites the state every few minutes and on exit, so deleting it while Fresh runs does nothing. LSP settings are not stored there, so they never need a wipe.

## 5. Hidden and gitignored explorer entries have no colors of their own

The theme has no keys for them: Fresh draws both with `editor.line_number_fg`, which also colors the line numbers. **Workaround:** `line_number_fg` is `#858585` (VS Code's gray), so hidden and ignored entries share that gray and so do the line numbers. Separate colors for the two would need per-path name colors from the explorer slot API in `init.ts` (`nameColor`); not built.

## 6. Ctrl+Click go to definition: no solution

Fresh has no native Ctrl+Click. The plugin `mouse_click` hook reports only Shift in `modifiers`: Ctrl and Alt clicks arrive with an empty string and middle clicks produce no event, so a plugin cannot implement it (checked with synthetic SGR mouse events). **Alternative:** `F3` runs Go to Definition on the cursor, and works in TypeScript and, with section 8, in Angular templates. Needs an upstream change (report Ctrl in the hook).

## 7. Angular template highlighting

VS Code gets it from TextMate injection grammars of the Angular extension. Fresh only loads Sublime `.sublime-syntax` grammars, has no injection mechanism, and its package registry has no Angular or HTML pack. **Solution:** `languages/angular-template/` is a language pack with its own grammar on top of the built-in HTML and JavaScript grammars: control flow (`@if`, `@for` with `of`/`track`, `@let`, ...), `*ngIf`, `[x]` / `(x)` / `[(x)]` bindings, `#ref`, `{{ }}` (also inside attribute strings) and pipes. Details and limits are in the README. Findings that shaped it:

- The pack's `extensions` field cannot select `*.component.html`: Fresh uses the file's last extension (`html`). A `filenames` glob on a separate `angular` language in `config.json` does work, although the docs say "exact file names".
- The grammar is built in the background, so a file opened in the first moments after launch can come up as plain HTML; reopen it.
- `{{` and `}}` take the rainbow-bracket colors, which override syntax scopes.
- Scopes map to the theme's fixed categories, so colors cannot match VS Code exactly (`@if` is red like any keyword).

## 8. Angular language server

Fresh has no built-in Angular support. **Solution:** `lsp.angular` runs `bin/angular-language-server`, a wrapper that finds `ngserver` and passes the probe locations the server insists on (`--tsProbeLocations` / `--ngProbeLocations`, pointing at the package's own `node_modules`), with `language_id_overrides: {"angular": "html"}`. `F3` on `menuItems()` in a template jumps to the component class, opening or switching to the tab (tested, and the server also gives template diagnostics). Installed with `npm i -g @angular/language-server`; added to `coder-probau`'s `deka-check-npm-globals`, which skips existing workspaces while `ng` is on `PATH` (use `--force`).

## 9. HTML tag names are not colored by default

Fresh maps HTML tag names to the theme's `property` category and has no `tag` key. Your `property` color was the plain text color, so tags looked unhighlighted. **Workaround:** `property` is `#9CDCFE`. Side effect: TypeScript property accesses use it too (as in VS Code).

## 10. Ctrl+Tab and Ctrl+Shift+Tab

No default binding; the defaults are Ctrl+PageDown/PageUp (`next_buffer`/`prev_buffer`). **Solution:** `config.json` binds Ctrl+Tab and Ctrl+Shift+Tab to them. A terminal cannot tell Ctrl+Tab from Tab without the enhanced keyboard protocol, so every hop must cooperate. Windows Terminal needs both chords unbound in its `settings.json`, herdr must not bind them (it relays the protocol to the pane), and Fresh asks for the protocol by default. "Calibrate Input" in Fresh's palette shows what actually arrives. Setup note: `../herdr/README.md`.

## 11. The explorer's unsaved-changes dot

Fresh draws a `●` in the explorer on every file with unsaved changes and on each folder above it, in `diagnostic.warning_fg`. No config option, and no theme key of its own (recoloring `diagnostic.warning_fg` would hide real warnings too). **Workaround:** `init.ts` clears the trailing explorer badge of modified files and their parent folders through `editor.setFileExplorerSlots`, updating only when the set of unsaved files changes. Side effect: the git badge (`M`, `U`) of an unsaved file is hidden too, because it shares the trailing slot.

## 12. Diagnostics panel: no auto-open and no size setting

The panel (Show Diagnostics Panel) only opens on command, and the plugin creates it with a hardcoded `ratio: 0.3` that gave it about 70% of the area (39 of 60 rows in a test). **Workaround, both in `init.ts`:**
- It opens the panel when the active file gets an error (severity 1), once per file so a manual close sticks, and hands focus back to the editor. Closing again when the errors are gone is untested.
- A resize on the panel's own `buffer_activated` hook caps it at 10 rows, about 5 ms after creation with no redraw in between (measured). A flicker-free version would need a fork of the plugin.

## 13. SCSS linting with stylelint

Fresh has no language server for SCSS and no stylelint support (VS Code uses the `stylelint-plus` extension). **Solution:** `lsp.scss` runs the npm package `stylelint-lsp --stdio`, which uses the project's own stylelint and `.stylelintrc.json`; it reported the same error as the project's CLI. **Required workaround:** the server asks the client for its settings and reads `settings.stylelintplus`. Fresh answers with nothing, so every request threw `Cannot read properties of null (reading 'stylelintplus')` and no diagnostics ever arrived. `initialization_options: {"stylelintplus": {}}` fixes it. No save-time `stylelint --fix` yet (`on_save` entry on `scss` would do it).

## 14. Formatters

Fresh defaults to prettier for ts/js/json/jsonc/yaml and to nothing for html, scss and markdown. **Solution:** `config.json` sets oxfmt with `format_on_save` for typescript, javascript, json, jsonc, css, scss, html, yaml, markdown and the `angular` language, and the project config repeats it with the local binary (section 3). oxfmt picks up the project's own `oxfmt.config.*` by itself, no path option needed, and formats Angular control flow correctly. Related to VS Code's save actions:
- `source.fixAll.oxc` is approximated by an `on_save` entry running `./node_modules/.bin/oxlint --fix $FILE`. The order against the save-time formatter is undocumented.
- `source.organizeImports` has no equivalent (the `Ctrl+Shift+I` code-action menu is the manual route).
- `formatOnPaste` and `formatOnType` do not exist.

## 15. VS Code settings with no equivalent

| VS Code | Fresh |
|---|---|
| `files.exclude` and `search.exclude` | One list, `file_explorer.custom_ignore_patterns`, shared by explorer, Quick Open, search and Live Grep. Not applied yet; whether it works with `show_gitignored` on is not verified |
| `oxc.lint.run`, `oxc.fixKind` | Only through LSP `initialization_options` that need an absolute `workspaceUri` per project; skipped |
| `oxc.configPath`, `oxc.fmt.configPath` | Not needed, both tools find their config themselves |
| `css/less/scss.validate: false` | Closest: `enabled: false` on a language server |
| Ctrl+K style comment add/remove | Single `toggle_comment` |
| Alt+Enter "change all occurrences" | No action |
| F12 declaration vs implementation | One `lsp_goto_definition` on `F3` |
| Toggle terminal | `open_terminal_below` only |
| Angular template, Jest, EditorConfig extensions | Angular via section 8; EditorConfig is built in; the rest not looked at |

More compatibility notes: `docs/keybindings.md`.

## 16. Configuration cannot be reloaded from outside

Fresh refuses scripted control from another process (`no capability token: script evaluation is not authorized`), so `fresh --cmd init reload` and `command run` do not work from a shell. Every config, theme, language pack and `init.ts` change needs a Fresh restart (and a restart of the `fresh -a` session). `fresh --cmd init check` validates `init.ts` without running it; `fresh --no-init` and `fresh --safe` recover from a bad script.

## 17. Messages that mislead

- "TypeScript Language Server Not Found" popup: shown for any failing server of the `typescript` language, here when `oxlint` was missing, while `typescript-language-server` ran fine.
- `Ctrl+P` vs `Ctrl+Shift+P`: the built-in `quick_open` starts in command mode with `>` typed. A real file chooser is `quick_open_files`, bound to `Ctrl+P` in `config.json`.
- The oxfmt status message names only the command (`Formatter 'oxfmt' not found`), not the `PATH` problem behind it.

## 18. CSS variable completion

VS Code's "CSS Var Complete" indexes `--custom-properties` from the project's CSS/SCSS files and offers them in `var(...)`, with hover and go to definition. Fresh's plugin API has no way to supply completion candidates, hover or definitions to the editor (only panel widgets), but its LSP client accepts any server. **Solution:** the extension's engine is the npm package `css-variables-language-server`; `bin/css-variables-ls` wraps it. Findings:

- Fresh answers `workspace/workspaceFolders` with null, so the stock server indexes nothing and completion returns `[]`. Fresh does send the folders in `initialize`, so the wrapper answers the request itself.
- Fresh answers `workspace/configuration` from `initialization_options` (section name as key), which is how `lookupFiles`/`blacklistFolders` are set. With null the server crashes on startup; the wrapper substitutes the defaults.
- The server updates on `workspace/didChangeWatchedFiles` only, which Fresh never sends. The wrapper sends it on `didSave` of a CSS/SCSS file, and rewrites the server's sync capability so Fresh sends `didSave` at all.
- `culori.parse("blur(3px)")` throws and the server's `isColor` does not catch it, so one such variable fails every completion request (open-props and the Frodoworks theme each have some). The wrapper starts the server with a preload that replaces `parse`/`formatHex`.
- `fast-glob` applies `blacklistFolders` to explicit `lookupFiles`, so variables from `node_modules` (open-props, the theme) need `**/node_modules` out of the blacklist and explicit file paths.
- A project `lsp.scss` replaces the global one (section 2), so the Angular template repeats the css-variables entry.

Details, limits and the project setup are in the README, "CSS variables".

## Open

- **Explorer at startup for new projects** (checked in throwaway instances with no saved state): there is no config option. Fresh opens the explorer by itself for `fresh` and `fresh -a .` without files, but not when a file is passed, with `--no-restore`, or in a named session (`fresh -a <name>`, which starts on an empty `[No Name]` buffer). A startup script can fill the gap: on the `ready` hook, if the only buffer is unnamed (nothing restored), run `focus_file_explorer` and then `focus_editor`. That made the explorer appear in a new named session (focus handback not verified). Not added to `init.ts` yet; a project with saved state keeps whatever the session had.
- Ctrl+Click (section 6).
- Separate colors for hidden and gitignored entries (section 5).
- `files.exclude` / `search.exclude` equivalent (section 15).

## Related herdr limits that shaped the Fresh setup

herdr rejects PageUp, PageDown and Home as binding keys, so `Super+PageUp/PageDown` cannot switch herdr tabs and are unused in Fresh. See `../herdr/README.md`.

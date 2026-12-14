# Fresh

Config for the [Fresh](https://github.com/sinelaw/fresh) terminal editor (checked against 0.5.9), run inside herdr as `fresh -a <project>`.

## Layout

| Path | Linked to | What it is |
|---|---|---|
| `config.json` | `~/.config/fresh/config.json` | Base config: theme, status bar, vscode keymap + 58 overrides, oxfmt formatter, oxlint LSP |
| `themes/one-monokai-darker.json` | `~/.config/fresh/themes/one-monokai-darker.json` | VS Code (Dark+/Modern) look with green accents |
| `bin/angular-language-server` | `~/bin/angular-language-server` | Wrapper that starts the Angular language server for Fresh |
| `bin/css-variables-ls` | `~/bin/css-variables-ls` | Proxy that starts the CSS Variables language server for Fresh (see "CSS variables") |
| `init.ts` | `~/.config/fresh/init.ts` | Startup script: hides the file explorer's unsaved-changes dot and auto-opens the diagnostics panel on errors (see the two sections below) and has the commands that copy GitLab links (see "GitLab links") |
| `languages/angular-template/` | `~/.config/fresh/languages/packages/angular-template` | Language pack: Angular template syntax highlighting (see "Angular templates" below) |
| `templates/angular-oxc.json` | not linked | Template for a project's `.fresh/config.json` (see "Project template" below) |
| `shell-hooks.zsh` | not linked | Shell function `fdiff`: opens the git diff of the repository in Fresh (see "Git diff from the shell" below). Activated from `~/.extras` |
| `fresh-missing-features.md` | | Gaps found in Fresh 0.5.9 and the solutions or workarounds used for each |
| `docs/keybindings.md` | | Every custom keybinding, plus the herdr check |

## Config

- **Keymap:** `active_keybinding_map: "vscode"` with the overrides in `keybindings` (see `docs/keybindings.md`). A project-level `.fresh/config.json` `keybindings` array *replaces* this one.
- **Editor:** blinking bar cursor, nerd-font icons, prompt line, completion popup auto-show, custom status bar (adds `{workboard:attention}`).
- **Hidden files:** shown in both the file explorer (`file_explorer.show_hidden`) and the open-file dialog (`file_browser.show_hidden`). The explorer also shows gitignored files (`file_explorer.show_gitignored`), so `node_modules`, build output and `.fresh/` are visible.
- **Updates:** `check_for_updates` and `self_update` are off.
- **Shell dotfiles:** `languages.bash.filenames` adds `.aliases`, `.exports`, `.extras`, `.functions`, `.keys` and `.p10k.zsh` (the files that `.zshrc` sources). The list repeats the built-in names, because a config array replaces the default one.
- **Config changes need a Fresh restart**, and a daemon restart if you use `fresh -a`.

## oxlint and oxfmt

- **Format:** `typescript` (ts/tsx/mts), `javascript` (js/jsx/mjs), `json`, `jsonc`, `css`, `scss`, `html`, `yaml` and `markdown` use `oxfmt --stdin-filepath $FILE` with `format_on_save`. oxfmt finds the project's `oxfmt.config.*` / `.oxfmtrc.json` by itself. `Alt+Shift+F` formats on demand.
- **Lint:** oxlint runs as a second LSP next to `typescript-language-server` for TypeScript and JavaScript (`oxlint --lsp`, root marker `.oxlintrc.json`).
- **Install:** both binaries must be on `PATH`. They are not installed on this machine yet: `npm i -g oxlint oxfmt` (global installs are per Node version under fnm).
- **Per project:** projects bring their own `.oxlintrc.json` / `.oxfmtrc.json` when they use the tools; nothing is kept here. oxfmt falls back to its defaults without one.
- **Project-local binaries:** a project `.fresh/config.json` can point the `command` fields at `./node_modules/.bin/oxfmt` and `./node_modules/.bin/oxlint`. This is from `docs/Fresh-Editor-Project-Config.md` and is untested here.

`docs/herdr_fresh_coding_agents_setup_guide.md` shows a config with `ui`, `editor.auto_reload` and `lsp.oxlint.languages`. Those keys do not exist in Fresh 0.5.9, so they are not used here. Fresh already polls for external file changes (`editor.auto_revert_poll_interval_ms`, default 2000).

## Theme

`one-monokai-darker` extends `builtin://dark` and sets the VS Code palette: `#1E1E1E` editor and tab background, `#C5C5C5` folder icons and tree arrows in the file explorer, `#252526` menus and popups, `#264F78` selection, `#094771` list selection, `#0078D4` menu highlight, VS Code diagnostic and git-status colors. The accent differs from stock VS Code: green (`#1EC503` cursor, active-pane border and hover, `#00D22B` brackets and terminal text, matching `docs/nukycolors.json`). Syntax colors are One Dark/Monokai-style. `line_number_fg` is `#858585` (VS Code's line-number gray); Fresh also uses it for hidden and gitignored entries in the file explorer, so they share that gray. `property` is `#9CDCFE` (VS Code's property color); Fresh also uses it for HTML tag names.

No VS Code `settings.json` exists on this machine, so the theme was carried over as-is and not compared against your live VS Code setup.

## Project template: Angular + oxc

`templates/angular-oxc.json` is the `.fresh/config.json` used in the esgengagement project. It is meant for Angular projects that bring oxlint and oxfmt in their own `node_modules`. It is copied, never symlinked, so each project can deviate.

```sh
mkdir -p <project>/.fresh && cp ~/workspace/dotfiles/linux/fresh/templates/angular-oxc.json <project>/.fresh/config.json
```

What it does:
- **Formatting:** `typescript`, `javascript`, `css`, `scss`, `html`, `json`, `jsonc`, `yaml`, `markdown` and `angular` (`*.component.html`) format on save with `./node_modules/.bin/oxfmt --stdin-filepath $FILE`. oxfmt finds the project's own `oxfmt.config.*` by itself. The global `config.json` runs the bare `oxfmt` for these languages, which is not on `PATH` when oxfmt only lives in the project's `node_modules` (status bar: `Formatter 'oxfmt' not found`), so the project config has to repeat them.
- **Save action:** `./node_modules/.bin/oxlint --fix $FILE` runs on save for both languages (safe fixes only, 20 s timeout). The order against the save-time formatter is undocumented.
- **LSP:** `typescript-language-server` plus oxlint (`./node_modules/.bin/oxlint --lsp`) for TypeScript, and `stylelint-lsp` for SCSS (diagnostics from the project's own stylelint and `.stylelintrc.json`; install it with `npm i -g stylelint-lsp`) plus the css-variables server for SCSS (see "CSS variables"; its `lookupFiles` use esgengagement's `frontend/` paths, adjust them per project).

Notes and pitfalls:
- **`root_markers` are required.** A project `lsp.<language>` array replaces the global entries completely. Without `root_markers`, Fresh uses the open file's folder as the LSP root and tsserver misses `tsconfig.json`, which shows up as a false "Decorators are not valid here" on `@Inject(...)`. The template carries the markers (`tsconfig.json`, `jsconfig.json`, `package.json`, `.git` for TypeScript; `.oxlintrc.json`, `.git` for oxlint). Adjust them if a project's `.oxlintrc.json` is not at the repo root.
- **`stylelint-lsp` needs `initialization_options: {"stylelintplus": {}}`.** It asks the client for its settings and reads `settings.stylelintplus`; Fresh answers with nothing, so without that option the server throws `Cannot read properties of null (reading 'stylelintplus')` on every request and never lints. The template carries it. There is no stylelint save action; add `on_save` with `./node_modules/.bin/stylelint --fix $FILE` to `scss` if you want fix-on-save.
- **Needs a restart.** After copying, restart Fresh (and the `fresh -a` session). Saved workspace state does not hold LSP settings, so no wipe is needed.
- **`.fresh/` is gitignored globally** through `~/.config/git/ignore`, so the copy does not show up in the project's git status.
- **Not included:** the `files.exclude`/`search.exclude` equivalent (`file_explorer.custom_ignore_patterns`). Whether it works with `show_gitignored` on is not verified yet.

## Angular templates

`languages/angular-template/` is a Fresh language pack (`package.json` of `type: "language"` plus `Angular.sublime-syntax`). It gives `*.component.html` files Angular-aware highlighting; other `.html` files stay plain HTML.

- **Selection:** `config.json` defines the language `angular` with `filenames: ["*.component.html"]` and `grammar: "Angular Template"`. The pack's own `extensions` field does not select the file: Fresh picks the language from the last extension (`html`), but a glob in `filenames` works (tested). The status bar shows **Angular** for these files.
- **Grammar:** a standalone Sublime syntax that falls through to Fresh's built-in HTML grammar and re-matches tags itself so attributes can be Angular-aware, with the built-in JavaScript grammar for expressions.
- **Highlighted:** control-flow blocks (`@if`, `@else if`, `@else`, `@for` with `of`/`track`, `@empty`, `@switch`, `@case`, `@default`, `@defer`, `@placeholder`, `@loading`, `@error`, `@let`), structural directives (`*ngIf`), property/event/two-way bindings (`[x]`, `(x)`, `[(x)]`), template references (`#ref`), interpolation (`{{ }}`, also inside attribute strings) and pipes (`| name`). Plain attribute values are plain strings.
- **Formatting:** the `angular` language uses oxfmt with format on save. oxfmt handles Angular control flow and bindings (checked with the esgengagement project's oxfmt).
- **Colors:** scopes map to the theme's existing categories, so keywords are red and bindings use the attribute color. They will not match VS Code's Angular colors exactly. `{{` and `}}` take the rainbow-bracket colors.
- **Limits:** the grammar is built in the background at startup, so a file opened in the first moments after launch can still come up as HTML; reopen it. The micro-syntax of `*ngFor` is only partly handled (`let`/`of`/`as` are keywords, `trackBy:` is not). There is no Angular language server (no template type checking or completion).
- **Go to Definition from templates:** `lsp.angular` in `config.json` runs the Angular language server through `bin/angular-language-server` (linked to `~/bin/angular-language-server`). On a template symbol, `F3` jumps to the component class: `menuItems()` in `app.component.html` lands on `menuItems = computed(...)` in `app.component.ts`, opening the tab or switching to it. Tested end to end in a throwaway Fresh instance. The same server also provides template diagnostics.
- **Language server install:** `npm i -g @angular/language-server`. The wrapper finds `ngserver` on `PATH` and uses the package's own `node_modules` as probe locations for `@angular/language-service` and `typescript`.
- **Ctrl+Click does not work in this Fresh build.** Fresh has no native Ctrl+Click go-to-definition, and its `mouse_click` plugin hook reports only the Shift modifier: Ctrl and Alt clicks arrive with no modifier, and middle clicks produce no event at all (checked with synthetic mouse events). Use `F3`.
- **Needs a Fresh restart** after changing the pack or the `angular`/`lsp.angular` entries in `config.json`.

## CSS variables

Completion, hover and Go to Definition for CSS custom properties (`var(--name)`) in `.css` and `.scss`, like the VS Code extension "CSS Var Complete". Fresh plugins cannot feed the completion popup, so this uses the extension's own engine, the npm package `css-variables-language-server`, as an LSP server.

- **Install:** `npm i -g css-variables-language-server` (or `install-npm-globals`; `~/bin/css-variables-ls` is linked from `../links-workstation.txt`).
- **Wrapper:** `bin/css-variables-ls` sits between Fresh and the server and fixes four things. Fresh answers `workspace/workspaceFolders` with null, so the server would index nothing: the wrapper answers it from `initialize`. The server only re-reads a file on `workspace/didChangeWatchedFiles`, which Fresh never sends: the wrapper sends it after a CSS/SCSS save (Fresh is asked for save notifications), so a new variable shows up after saving. `culori.parse` throws on values like `blur(3px)` and one such variable (open-props has six) makes every completion request fail: the server is started with a non-throwing `parse`/`formatHex`. Settings that Fresh answers with null fall back to the server's defaults.
- **Global:** `lsp.css` and `lsp.scss` in `config.json` run it with the defaults (`**/*.{css,scss,sass,less}` under the project's `.git` root, without `node_modules`, `dist`, `tests`, `tmp`, ...). Only completion, hover and definition are used.
- **Settings:** `initialization_options.cssVariables` with `lookupFiles` and `blacklistFolders` (same as the VS Code settings). `fast-glob` applies the blacklist to explicit `lookupFiles` too, so a file in `node_modules` only works when `**/node_modules` is not blacklisted.
- **Per project:** a project that defines its own `lsp.scss` (such as the Angular template, for stylelint) must repeat the css-variables entry, because the array replaces the global one. `templates/angular-oxc.json` does, and adds the variables from `open-props` and `@fosys/frodoworks-shared-client` (about 720 variables in esgengagement instead of 69). `lsp.css` needs nothing, it keeps the global entry.
- **Checked:** completion, definition and hover over the real protocol (against esgengagement's files and the proxy), completion and the save notification in a real Fresh instance, and the merged config with `fresh --cmd config show`. Not checked: how the popup looks.
- **Limits:** only `--custom-properties` (no SCSS `$vars`), hover shows the raw value only, no color swatches, no Ctrl+Click (use `F3`). Only `.css` and `.scss` are wired up: the server offers every variable on any typing, which would be noise in HTML templates and TypeScript. Add `html`/`angular` entries to your project config if you want it there.
- **Needs a Fresh restart** after changing the config, and again for the server to pick up files that change outside Fresh (only saves from inside Fresh are reported).

## Explorer unsaved dot

Fresh draws a `●` in the file explorer on every file with unsaved changes and on each folder above it, in the warning color (`diagnostic.warning_fg`). The tab already shows unsaved state, and there is no config option or separate theme key for the dot (recoloring `diagnostic.warning_fg` would also change real warnings). `init.ts` hides it: whenever buffers change, it clears the trailing badge of the modified files and their parent folders through `editor.setFileExplorerSlots`.

- **Verified** in a throwaway Fresh instance: the same edit draws 3 dots without `init.ts` and none with it.
- **Side effect:** while a file is unsaved, its git badge (`M`, `U`, ...) in the explorer is hidden too, because it shares the trailing slot.
- **Needs a Fresh restart** (`init.ts` is read at startup). If it breaks the editor, `fresh --no-init` skips it and `fresh --safe` also skips all plugins.

## Diagnostics panel on errors

Fresh has no setting to open the diagnostics panel by itself, so `init.ts` drives it from the `diagnostics_updated` and `buffer_activated` hooks: when the active file has at least one error (severity 1), it runs "Show Diagnostics Panel".

- **Once per file:** it opens when a file first has an error and does not reopen while the errors persist, so closing the panel by hand sticks until the file is clean again.
- **Focus stays in the editor:** after opening, focus goes back to the editor split, so typing is not interrupted. Verified in a throwaway Fresh: keys typed after the panel opened landed in the file.
- **Closing:** when the active file has no errors left, it closes the panel again, but only if the script opened it. This path is untested.
- **Scope:** only the active file's errors count; warnings, infos and hints do not open it. The panel itself still lists all diagnostics of the current file.
- **Height cap:** the panel plugin hardcodes its size as a share of the editor area, which was huge with many errors (39 rows in a 60-row test terminal). `init.ts` resizes the panel's split to at most 10 rows (`DIAGNOSTICS_PANEL_MAX_ROWS`) once per opening, also for a panel opened by hand. The resize runs on its own `buffer_activated` hook with no waiting, about 5 ms after the panel is created and with no redraw in between (measured in a throwaway Fresh), so the oversized panel should not be visible. The panel plugin itself can only be sized at creation (`ratio: 0.3`); a fully flicker-free version would need a forked copy of the plugin. Longer lists scroll inside the panel. If you drag the divider yourself, it is not reset until the panel is reopened.
- **Needs a Fresh restart.** `fresh --no-init` skips the script if it ever gets in the way.

## Git diff from the shell

`fdiff` opens the git diff of the current repository in Fresh. Fresh shows it with the bundled plugin `audit_mode` (command `Review Diff`).

**Activate:** add this line to `~/.extras` and open a new shell:

```zsh
source ~/workspace/dotfiles/linux/fresh/shell-hooks.zsh
```

Then restart the Fresh session once (`init.ts` is read at start) or run `fresh --cmd init reload` in a Fresh terminal pane.

**Use:** run `fdiff` in any folder of a git repository. It goes to the repository root and runs `fresh -a`. If a session is running, Fresh attaches to it. If not, Fresh starts one. The diff opens in a new tab.

- **Keys in the review:** `n` / `p` next and previous hunk, `Alt+O` opens the editable file, `s` / `u` stage and unstage, `d` discards (destructive), `c` adds a comment, `?` shows help, `q` closes.
- **How it works:** `fdiff` writes a marker file `<XDG_RUNTIME_DIR or /tmp>/fresh-review/<session name>` with the content `worktree <unix seconds>`. A timer in `init.ts` (`pollReviewMarker`, every 500 ms) reads the file, deletes it and runs `Review Diff`. A daemon does not see the environment of a new client, and the `ready` event fires only once, so the file replaces an environment variable. A marker older than 30 seconds is ignored. Every daemon runs the timer, also the `orchestrator`. So each daemon reads only the marker with its own session name, which it takes from `--session-name` in `/proc/self/cmdline`. A daemon without a name opens no review.
- **Layout:** the review opens side-by-side (`2` in the review) with the files panel on the left (`F`), which lists the STAGED and UNSTAGED files. Side-by-side shows one file, the file under the cursor. Use `,` and `.` for the previous and next file, and `1` for the unified view. `F` is a toggle, so `init.ts` shows the panel only if it is hidden: a second `fdiff` does not hide it. A panel that you hide by hand in an open review stays hidden, because `fdiff` only reads whether the panel has content. To change this, edit `REVIEW_SIDE_BY_SIDE_ACTION` and `REVIEW_FILES_PANEL_ACTION` in `init.ts`. A change needs `fresh --cmd init reload`.
- **Not a git repository:** `fdiff` prints `fdiff: not a git repository` and does nothing.
- **Checked** in a throwaway Fresh with its own `HOME`: with no session, and with a running session from a subfolder. Not checked: the live orchestrator of this workspace, a workspace restore at the same time, and a `--locale` other than English (the command name must match).
- **After an edit:** save the file, then run `Review Diff: Refresh`. The diff showed the new state after this. Whether a save alone updates it is not checked.

## Fresh in the session of the folder

`fhere` opens Fresh in the session of the current folder. It is in `shell-hooks.zsh`, together with `fdiff`.

- **Why:** `fresh -a` without a name can join a session of another folder, for example `orchestrator`. Then the editor works in the wrong folder, and `fdiff` shows 0 hunks.
- **Use:** run `fhere` in a folder. It goes to the git root and runs `fresh -a <name>`. Fresh starts the session in that folder if it does not run yet. Arguments of `fhere` go to `fresh`.
- **Session name:** the name of the git root folder. Outside a git repository, the name of the current folder. Each character other than a letter, a digit, `-` or `_` becomes `_`.
- **Same name:** two folders with the same name share one session. Rename a session folder or use `fresh -a <name>` by hand to avoid this.
- **`fdiff`:** `fdiff` uses the same session name as `fhere`. Run `fdiff` and `fhere` in the same folder to use one session.
- **Checked:** `fresh -a <name>` starts a new session with the working directory of the shell. Not checked: `fhere` in the live shell, and a session that was started by a plain `fresh -a`.

## GitLab links

`init.ts` has three commands in the command palette (`Ctrl+Shift+P`). They work like the extension "Git Web Links" of VS Code.

| Command | Copies |
|---|---|
| `Copy GitLab Link to Selection` | Link to the selected lines (or the cursor line) of the file, on the current commit: `<project URL>/-/blob/<commit>/<file>#L<start>-<end>` |
| `Copy GitLab Link to Selection (Branch)` | The same link, with the current branch name instead of the commit |
| `Copy GitLab MR to Selection` | URL of the open merge request of the current branch |

- **Remote:** the commands use the remote `origin` (`GITLAB_REMOTE`). They accept `https://`, `ssh://` and `git@host:path` URLs.
- **Selection:** a selection that ends at column 0 of a line does not include that line.
- **Merge request:** the commands read `GITLAB_URL` and `GITLAB_TOKEN` from the environment of Fresh and ask the GitLab API for the open merge request with the current branch as source. With a detached HEAD, they use the current commit. The line selection has no effect, because GitLab has no stable link to a line of the merge request.
- **Success** shows in the status bar as `GitLab: Link copied (commit)`, `(branch)` or `(MR)`. Fresh cannot color a status message, so it is not green.
- **Errors** show in the status bar: `GITLAB_TOKEN is not set`, `no open merge request for branch <name>`, a file outside a repository, a detached HEAD for the branch link. The token is sent only if the remote host is the host of `GITLAB_URL`.
- **Limit:** `curl` gets the token as an argument, so other users on the same machine can see it in the process list.
- **Verified:** the remote parsing and the API call (HTTP 200, empty list) outside Fresh. The commands themselves are not run in Fresh yet, because `fresh --cmd init reload` is blocked. Restart Fresh once to load them.

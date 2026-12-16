# Claude Code setup

Own Claude Code instructions and the plugin `nuky-dev` (skills for herdr and fresh).

| Path | What it is |
|---|---|
| `CLAUDE.custom.md` | Own instructions. Linked to `~/.claude/CLAUDE.custom.md`; `~/.claude/CLAUDE.md` imports it with `@CLAUDE.custom.md` |
| `statusline.sh` | Status line script. Linked to `~/.claude/scripts/statusline.sh`; `statusLine` in `~/.claude/settings.json` runs it. It reads the Fable limit from `.claude.json` and refreshes it with `claude -p /usage` |
| `.claude-plugin/marketplace.json` | Marketplace `nuky` with the plugin `nuky-dev` |
| `plugins/nuky-dev/` | Plugin with the skills `herdr` and `fresh`. The `SKILL.md` files are generated |
| `release.sh` | Raises plugin versions (`sync`), shows them (`status`), loads them into Claude Code (`update`) |
| `hooks/post-commit` | Git hook: raises the version on commit and amends it into the commit |
| `ai-setup.sh` | Links `CLAUDE.custom.md` and `statusline.sh`, sets `statusLine` in `settings.json`, generates the skills, registers the marketplace, installs the plugin, runs `release.sh sync` and `update`, links the git hook |

## Use

```sh
./ai-setup.sh --dry-run   # show what would happen
./ai-setup.sh             # do it
```

Run it again after an upgrade of herdr or fresh. It rewrites the skills with `herdr --skill` and `fresh --skill`. Existing files are never overwritten, except the two generated skills.

The skills load only when you name herdr or fresh. A skill is not available if its binary is not in `PATH` when you run the script.

## Versions

Claude Code keeps a copy of each plugin in `~/.claude/plugins/cache`. A copy changes only when the `version` in `plugin.json` changes.

- `.release-hash` holds a hash of all plugin files except `plugin.json`. `release.sh sync` compares it with the files. When they differ, it raises the version and shows a warning box.
- Without a commit message, the level is patch. With one, it follows the conventional commit: `feat` is minor, `!` or `BREAKING CHANGE:` is major, everything else is patch.
- `ai-setup.sh` runs `sync`, so a regenerated skill gets a new patch version at once.
- The git hook `post-commit` runs `sync` with the commit message when a commit contains files of `plugins/`. It amends the new version into that commit, so the commit hash changes. A rebase, merge or cherry-pick does not raise the version.
- After a release, run `./release.sh update` and then `/reload-plugins` in Claude Code, or restart the session.

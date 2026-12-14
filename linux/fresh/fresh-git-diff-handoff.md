# Handoff: see and edit the git diff in Fresh

Written 2026-12-09 for Fresh 0.5.9. Status 2026-12-09: implemented as `fdiff` (see `README.md`, section "Git diff from the shell"). Test plan steps 1 to 5 done in a throwaway Fresh; the live orchestrator is not tested.
All command names and keys come from the bundled plugin source in `~/.cache/fresh/embedded-plugins/*/audit_mode.ts`.
Check them in the editor before you rely on them.

## Goal

Open the git diff of a folder in Fresh from zsh with one command. Edit the files directly from the diff.

## What Fresh already has

The bundled `audit_mode` plugin has a diff review mode. Run these from the command palette:

| Palette name | Use |
|---|---|
| `Review Diff` | Git status and diffs in one review session (file tree and diff panel). |
| `Review Diff: Range (Commit or Branch)` | Review `main..HEAD`, `HEAD~3..HEAD` or one commit SHA. |
| `Side-by-Side Diff` | Current file only. Old version left (HEAD, read-only). Working file right (editable). |
| `Git Log: PR Branch` | Browse the commits of the branch against a base ref. |
| `Review Diff: Refresh` | Update the list after files change. |
| `Review Diff: Stop` | Leave the review session. |

Keys in the review session (from `audit_mode.ts`):

| Key | Action |
|---|---|
| `Enter` on a file in the tree | Open the side-by-side view. |
| `Enter` in the side-by-side view | Open the file version under the cursor. |
| `Alt+O` | Open the editable working file at the line under the cursor (also in the side-by-side view). |
| `s` / `u` / `d` | Stage / unstage / discard the file or hunk under the cursor. `d` is destructive. |
| `S` / `U` / `D` | Same, always for the whole file. |
| `v` | Line selection (stage or discard single lines). |
| `]` / `[` | Next / previous review comment. |
| `e` | Export the review session. |

Editing: the right pane of the side-by-side view and the file opened with `Alt+O` are normal editable buffers.

## Why `fresh --cmd command run "Review Diff"` fails in a plain zsh

1. Error `not inside a Fresh session`: the command needs a session. Pass `--session NAME` after the `--cmd ...` part.
   `fresh --session NAME --cmd ...` does not work (`unexpected argument '--session'`).
   Get names with `fresh --cmd daemon list`.
2. Next error `no capability token: script evaluation is not authorized`: Fresh puts `FRESH_SESSION` and `FRESH_CMD_TOKEN`
   only in the environment of terminals and agents that it starts itself. The binary also reads `FRESH_CLI_ALLOW_SCRIPT`.
   I did not find a documented way to give a plain zsh a token. It looks like a deliberate limit.
3. Inside a Fresh terminal pane, `fresh --cmd command run "Review Diff"` should work with no flags. Not tested.

## Idea to implement: `fdiff` from zsh

Add a hook to `fresh/init.ts` (this file is linked to `~/.config/fresh/init.ts`):

```ts
registerHandler("openReviewOnStart", async function () {
  if (editor.getEnv("FRESH_OPEN_REVIEW") !== "1") return;
  await editor.runCommand("Review Diff");
});
editor.on("ready", "openReviewOnStart");
```

Add a zsh function (for example in the `.extras`, just like the zsh hooks for fresh):

```zsh
fdiff() { FRESH_OPEN_REVIEW=1 fresh "$@"; }
```

API facts (from `fresh --cmd script api`): `editor.runCommand(name)` runs a command by its exact palette name and rejects on an unknown name.
`editor.getEnv(name)` reads an environment variable. `ready` is an editor event. `init.ts` already uses `registerHandler` and `editor.on`.

## Open risks (test these first)

1. **Daemon env.** Fresh runs the editor in a background daemon. `fresh` in a folder with a running daemon attaches to it.
   The daemon does not see the env var of the new client. Then `fdiff` does nothing.
   Test with and without a running daemon (`fresh --cmd daemon list`). Fallback: pass the trigger by a marker file or by a CLI argument.
2. **Race at start.** `dashboard.ts` had a race between its `ready` hook and its own command (see `fresh --cmd help plugin`).
   Check that `Review Diff` still opens when a workspace restore runs at the same time (`--no-restore` is an option).
3. **Palette name.** `runCommand` needs the exact English name. With another `--locale`, the name may change.
4. **Not a git repo.** Decide what `fdiff` does outside a repo (the command may fail or show nothing).

## Test plan

1. In a scratch git repo, make a change in two files. Start `fresh` and run `Review Diff` from the palette. Check the keys in the table above.
2. Run `Alt+O` on a changed line. Edit and save. Run `Review Diff: Refresh`. The diff must update.
3. Add the hook and the zsh function. Run `fdiff` with no daemon. The review must open at start.
4. Run `fdiff` again with a running daemon for the folder. Record whether the review opens (risk 1).
5. Run `fdiff` outside a git repo. Record the behavior (risk 4).
6. Run `fresh --cmd init reload`, then `fresh --cmd command run "Review Diff"` from a Fresh terminal pane. Record the result.

## Useful commands

```
fresh --cmd daemon list                       names of running daemons
fresh --cmd script api <word>                 search the editor API
fresh --cmd command list <word> --session NAME   needs the token (works in a Fresh terminal only)
fresh --cmd help plugin                       runtime contract for init.ts and plugins
fresh --cmd init reload                       re-read init.ts
```

## Not done

- No change to `init.ts`, no zsh function, no commit.
- `ai-cli` has other uncommitted changes (`README.md`, `ai-setup.sh`, plugin files). They are not part of this note.

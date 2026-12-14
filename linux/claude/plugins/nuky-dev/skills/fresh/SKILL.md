---
name: fresh
description: "Drive and script Fresh, a terminal text editor, from a shell: open files at a line, show diffs, run editor commands, run TypeScript against the editor API. Use only when the user explicitly mentions Fresh or asks to control their Fresh editor session."
---

Scripting the editor (TypeScript)

Drive a running Fresh with the same API plugins use. A script runs as
the body of an async function with an `editor` global; whatever it
returns is printed as JSON. Source comes from a file or stdin.

  fresh --cmd script run [FILE|-]           evaluate against this workspace
  fresh --cmd script check [FILE|-]         parse + check editor.* names, no run
  fresh --cmd script api <query> [--json]   search the API by name/description
  fresh --cmd script types                  paths of the API declaration files

Driving the editor without a script file:

  fresh --cmd init reload                   re-read + run ~/.config/fresh/init.ts
  fresh --cmd command run "<name>"          run a command by its palette name
  fresh --cmd command list [QUERY]          list registered commands

Those three are the author → reload → test loop for customizing the editor:
edit init.ts, `init reload`, then `command run` the command you registered.
No keystroke from the user is needed at any point.

Target a specific daemon with --session NAME (default: the daemon of the
current working directory). Inside a Fresh terminal the right session is
already in `$FRESH_SESSION`, so no flag is needed — reach for --session only
when running from outside, where `fresh --cmd daemon list` names the
candidates.

Examples:
  echo 'return editor.listBuffers().map(b => b.path)' | fresh --cmd script run
  fresh --cmd script api splitWindow
  fresh --cmd command list dashboard     # did my registerCommand land?
  fresh --cmd script run make-tour.ts    # author + open a code tour
                                         # (see: fresh --cmd help tour)

See also: fresh --cmd help plugin   — the runtime contract, and a worked
                                      auto-refreshing panel

API surface of this build (generated from the shipped declarations):
  fresh.d.ts: 1302 documented members, 395 callable

Search it with `fresh --cmd script api <query>`; `fresh --cmd script types`
prints where the full declaration files live on disk.

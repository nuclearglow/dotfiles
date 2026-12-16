# herdr shell hooks: show long-running commands in the herdr sidebar.
#
# A command that runs longer than HERDR_HOOK_DELAY seconds makes its pane
# report "working" (same indicator as a coding agent). When it ends, the hook
# releases the pane, so a command never shows "done". The hook does not report
# on a pane that has a coding agent. Short commands never call herdr, so the
# prompt stays as fast as before.
#
# Not linked automatically. Activate by adding this line to ~/.extras:
#   source ~/workspace/dotfiles/linux/herdr/shell-hooks.zsh
# Deactivate by removing the line (new shells), or `export HERDR_HOOK_DISABLE=1`.
#
# Settings (set before the source line in ~/.extras):
#   HERDR_HOOK_DELAY=2      seconds a command must run before it is flagged
#   HERDR_HOOK_SKIP=(...)   commands that are never flagged: interactive
#                           programs and agents that show their own state.
#                           Only the first word is checked, so `VAR=x cmd` and
#                           `sudo cmd` are matched as VAR=x / sudo.

# Only inside a herdr pane of an interactive shell.
[[ -o interactive && "${HERDR_ENV:-}" == 1 && -n "${HERDR_PANE_ID:-}" ]] || return 0
(( $+commands[herdr] )) || return 0

: "${HERDR_HOOK_DELAY:=2}"
(( $+HERDR_HOOK_SKIP )) || HERDR_HOOK_SKIP=(
	vi vim nvim nano fresh emacs less more man
	ssh herdr tmux fzf zsh bash sh fish exec
	claude codex gemini cursor opencode copilot
)

zmodload zsh/datetime zsh/mathfunc
zmodload -F zsh/files b:zf_rm
autoload -Uz add-zsh-hook

typeset -g _herdr_hook_start=0
# Per-shell flag files tell the delayed job whether its command is still
# running. Killing the job alone is not reliable: it can already be past its
# sleep when the command ends, which left the pane stuck on "working".
typeset -g _herdr_hook_flag="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/herdr-hook-$$"

# Microsecond timestamp in REPLY (no subshell), also used as --seq so a late
# "working" report can never overwrite the release of a command that
# already ended.
function _herdr-hook-now() { REPLY=$(( int(EPOCHREALTIME * 1000000) )); }

function _herdr-hook-report() { # <state> <seq> [message]
	local -a message=()
	[[ -n "${3:-}" ]] && message=(--message "$3")
	herdr pane report-agent "$HERDR_PANE_ID" --source shell-hook --agent shell \
		--state "$1" --seq "$2" "${message[@]}" >/dev/null 2>&1
}

# Names the pane's foreground process (program name plus
# arguments from its command line, ~ for $HOME), so the sidebar shows what is
# really running (`dotnet run`, `node ng serve`) instead of just "shell". The
# shell's own pid is skipped; falls back to the typed command if the process
# is already gone.
function _herdr-hook-describe() { # <typed command line>
	local line
	line=$(herdr pane process-info --pane "$HERDR_PANE_ID" 2>/dev/null \
		| jq -r --argjson shell "$$" '[.result.process_info.foreground_processes[] | select(.pid != $shell)][0].argv // empty | join(" ")' 2>/dev/null)
	[[ -n "$line" ]] || line="$1"
	line="${line//$HOME/~}"
	local program="${line%% *}" arguments=""
	[[ "$line" == *" "* ]] && arguments=" ${line#* }"
	line="${program:t}${arguments}"
	(( ${#line} > 40 )) && line="${line[1,39]}…"
	print -rn -- "$line"
}

# The delayed "working" report: state first (it carries the seq), then the name.
function _herdr-hook-working() { # <seq> <typed command line>
	# The flag holds the seq of the running command; precmd removes it when the
	# command ends, and "fired" tells precmd to send idle. A job of an earlier
	# command finds a different seq (or none) and stands down. The check runs
	# again after "fired" is set to close the gap to a precmd in between.
	local current=
	[[ -r "$_herdr_hook_flag" ]] && read -r current <"$_herdr_hook_flag"
	[[ "$current" == "$1" ]] || return 0
	# A report from this hook replaces the state of a coding agent. Stop if the
	# pane has one.
	local agent
	agent=$(herdr pane get "$HERDR_PANE_ID" 2>/dev/null | jq -r '.result.pane.agent // empty' 2>/dev/null)
	[[ -z "$agent" || "$agent" == shell ]] || return 0
	: >|"${_herdr_hook_flag}.fired"
	current=
	[[ -r "$_herdr_hook_flag" ]] && read -r current <"$_herdr_hook_flag"
	if [[ "$current" != "$1" ]]; then
		[[ -z "$current" ]] || return 0 # a newer command owns "fired" now
		zf_rm -f "${_herdr_hook_flag}.fired"
		return 0
	fi
	_herdr-hook-report working "$1" "${2[1,80]}"
	herdr pane report-metadata "$HERDR_PANE_ID" --source shell-hook --agent shell \
		--display-agent "$(_herdr-hook-describe "$2")" >/dev/null 2>&1
}

function _herdr-hook-preexec() {
	_herdr_hook_start=0
	[[ -n "${HERDR_HOOK_DISABLE:-}" ]] && return 0
	# The array is necessary: a subscript on one word gives one character.
	local -a words=(${(z)1})
	(( ${HERDR_HOOK_SKIP[(Ie)${words[1]:t}]} )) && return 0

	_herdr-hook-now
	_herdr_hook_start=$REPLY
	print -r -- "$_herdr_hook_start" >|"$_herdr_hook_flag"
	# Delayed report in a detached background job; precmd cancels it for
	# commands that finish in time.
	{ sleep "$HERDR_HOOK_DELAY" && _herdr-hook-working "$_herdr_hook_start" "$1" } &!
}

function _herdr-hook-precmd() {
	local start=$_herdr_hook_start
	(( start )) || return 0
	_herdr_hook_start=0

	_herdr-hook-now
	local now=$REPLY
	# Cancels a job that is still waiting; one that already fired is answered with a release.
	zf_rm -f "$_herdr_hook_flag"
	if [[ -e "${_herdr_hook_flag}.fired" ]] || (( now - start >= HERDR_HOOK_DELAY * 1000000 )); then
		zf_rm -f "${_herdr_hook_flag}.fired"
		# Background so the prompt never waits on herdr; seq orders it after "working".
		{ herdr pane release-agent "$HERDR_PANE_ID" --source shell-hook --agent shell \
			--seq "$now" >/dev/null 2>&1 } &!
	fi
}

function _herdr-hook-zshexit() { zf_rm -f "$_herdr_hook_flag" "${_herdr_hook_flag}.fired" }

add-zsh-hook preexec _herdr-hook-preexec
add-zsh-hook precmd _herdr-hook-precmd
add-zsh-hook zshexit _herdr-hook-zshexit

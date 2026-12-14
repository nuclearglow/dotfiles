# Fresh shell functions.
#
# Not linked automatically. Activate by adding this line to ~/.extras:
#   source ~/workspace/dotfiles/linux/fresh/shell-hooks.zsh
#
# fresh_session_root: print the folder of the Fresh session. It is the git root, or the current folder outside a git repository.
function fresh_session_root() {
	git rev-parse --show-toplevel 2>/dev/null || print -r -- "${PWD}"
}

# fresh_session_name: print the Fresh session name of a folder. It is the folder name.
# Characters other than letters, digits, "-" and "_" become "_".
# Arguments: $1 folder
function fresh_session_name() {
	local name="${1:t}"
	print -r -- "${name//[^A-Za-z0-9_-]/_}"
}

# fhere: open Fresh in the session of the current folder.
# The session is named after the git root, or after the current folder outside a git repository.
# Fresh starts the session in that folder if it does not run yet.
# Never use a plain "fresh -a" for this: it can join a session of another folder, for example "orchestrator".
function fhere() {
	local root
	root=$(fresh_session_root)
	(cd "${root}" && fresh -a "$(fresh_session_name "${root}")" "$@")
}

# fdiff: open the git diff of the current repository in Fresh (plugin audit_mode, "Review Diff").
# It uses the session of the repository root, the same as "fhere". If none runs, it starts one.
# The marker file is named after the session, so only the daemon of that session opens the review.
# It needs the timer "pollReviewMarker" of fresh/init.ts.
function fdiff() {
	local root dir marker
	root=$(git rev-parse --show-toplevel 2>/dev/null) || {
		print -u2 "fdiff: not a git repository"
		return 1
	}
	dir="${XDG_RUNTIME_DIR:-/tmp}/fresh-review"
	marker="${dir}/$(fresh_session_name "${root}")"
	mkdir -p "${dir}" && print -r -- "worktree $(date +%s)" >| "${marker}" || return 1
	(cd "${root}" && fresh -a "$(fresh_session_name "${root}")")
	# Remove the marker if Fresh did not use it.
	command rm -f "${marker}"
}

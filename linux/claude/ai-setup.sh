#!/usr/bin/env bash
# Set up Claude Code for the tools herdr and fresh.
#   1. links CLAUDE.custom.md to ~/.claude/CLAUDE.custom.md
#      (~/.claude/CLAUDE.md must import it with the line "@CLAUDE.custom.md")
#   2. generates the skills from the installed binaries (`herdr --skill`, `fresh --skill`)
#      into the plugin nuky-dev
#   3. registers the marketplace "nuky" and installs the plugin
#   4. raises the version of the plugin when its files changed (release.sh sync) and loads it into Claude Code (release.sh update)
#   5. links the git hook post-commit, which raises the version on commit with semver from the commit message
#   6. links statusline.sh to ~/.claude/scripts/statusline.sh and sets "statusLine"
#      in ~/.claude/settings.json when the key is not there
# Usage: ./ai-setup.sh [--dry-run]   (nothing existing is overwritten except the generated skills)
set -euo pipefail

readonly DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly MANIFEST="${DIR}/.claude-plugin/marketplace.json"
readonly PLUGIN="nuky-dev"
readonly PLUGIN_DIR="${DIR}/plugins/${PLUGIN}"
readonly SKILLS_DIR="${PLUGIN_DIR}/skills"
readonly CLAUDE_DIR="${HOME}/.claude"
MARKETPLACE="$(jq -r '.name' "${MANIFEST}")"
readonly MARKETPLACE

dry_run=false
if [[ "${1:-}" == "--dry-run" ]]; then
  dry_run=true
fi

readonly FRESH_FRONTMATTER='---
name: fresh
description: "Drive and script Fresh, a terminal text editor, from a shell: open files at a line, show diffs, run editor commands, run TypeScript against the editor API. Use only when the user explicitly mentions Fresh or asks to control their Fresh editor session."
---
'

# Prints the SKILL.md for the skill $1 on STDOUT.
generate_skill() {
  case "$1" in
    herdr) herdr --skill ;;
    fresh) printf '%s\n' "${FRESH_FRONTMATTER}"; fresh --skill ;;
  esac
}

# Links the file $1 of this directory to $2.
link_file() {
  local src="${DIR}/$1"
  local dest="$2"

  if [[ -L "${dest}" && "$(readlink "${dest}")" == "${src}" ]]; then
    echo "ok       ${dest}"
  elif [[ -e "${dest}" || -L "${dest}" ]]; then
    echo "CONFLICT ${dest} exists and is not the expected link (skipped)" >&2
  elif [[ "${dry_run}" == true ]]; then
    echo "would link ${dest} -> ${src}"
  else
    mkdir -p "$(dirname "${dest}")"
    ln -s "${src}" "${dest}"
    echo "linked   ${dest} -> ${src}"
  fi
}

link_custom_md() {
  link_file CLAUDE.custom.md "${CLAUDE_DIR}/CLAUDE.custom.md"
  if ! grep -qxF "@CLAUDE.custom.md" "${CLAUDE_DIR}/CLAUDE.md" 2> /dev/null; then
    echo "NOTE     ${CLAUDE_DIR}/CLAUDE.md does not import CLAUDE.custom.md. Add the line: @CLAUDE.custom.md" >&2
  fi
}

# Sets "statusLine" in settings.json. It does not change a value that is there.
set_status_line() {
  local settings="${CLAUDE_DIR}/settings.json"
  local command='~/.claude/scripts/statusline.sh'
  local current="" tmp

  if [[ -f "${settings}" ]] && ! current="$(jq -r '.statusLine.command // empty' "${settings}")"; then
    echo "FAILED   ${settings} is not valid JSON (skipped)" >&2
  elif [[ "${current}" == "${command}" ]]; then
    echo "ok       statusLine (${settings})"
  elif [[ -n "${current}" ]]; then
    echo "CONFLICT statusLine runs ${current}, not ${command} (skipped)" >&2
  elif [[ "${dry_run}" == true ]]; then
    echo "would set statusLine in ${settings}"
  else
    mkdir -p "${CLAUDE_DIR}"
    [[ -f "${settings}" ]] || echo '{}' > "${settings}"
    tmp="$(mktemp)"
    jq --arg c "${command}" '.statusLine = {type: "command", command: $c, padding: 0}' "${settings}" > "${tmp}"
    # cat keeps the mode of the file and a symlink.
    cat "${tmp}" > "${settings}"
    rm -f "${tmp}"
    echo "set      statusLine (${settings})"
  fi
}

install_skill() {
  local name="$1"
  local dir="${SKILLS_DIR}/${name}"
  local tmp

  if ! command -v "${name}" > /dev/null 2>&1; then
    echo "SKIP     skill ${name}: '${name}' not found in PATH" >&2
    return 0
  fi
  tmp="$(mktemp)"
  if ! generate_skill "${name}" > "${tmp}"; then
    echo "FAILED   skill ${name}: '${name} --skill' failed" >&2
    rm -f "${tmp}"
    return 0
  fi
  if [[ -f "${dir}/SKILL.md" ]] && cmp -s "${tmp}" "${dir}/SKILL.md"; then
    echo "ok       skill ${name} (${dir})"
  elif [[ "${dry_run}" == true ]]; then
    echo "would install skill ${name} -> ${dir}/SKILL.md"
  else
    mkdir -p "${dir}"
    cp "${tmp}" "${dir}/SKILL.md"
    echo "installed skill ${name} -> ${dir}/SKILL.md"
  fi
  rm -f "${tmp}"
}

# Links the git hook $1 from hooks/ into .git/hooks.
link_hook() {
  local src="${DIR}/hooks/$1"
  local dest

  dest="$(git -C "${DIR}" rev-parse --absolute-git-dir)/hooks/$1"
  if [[ -L "${dest}" && "$(readlink "${dest}")" == "${src}" ]]; then
    echo "ok       ${dest}"
  elif [[ -e "${dest}" || -L "${dest}" ]]; then
    echo "CONFLICT ${dest} exists and is not the expected link (skipped)" >&2
  elif [[ "${dry_run}" == true ]]; then
    echo "would link ${dest} -> ${src}"
  else
    mkdir -p "$(dirname "${dest}")"
    ln -s "${src}" "${dest}"
    echo "linked   ${dest} -> ${src}"
  fi
}

register_plugin() {
  local id="${PLUGIN}@${MARKETPLACE}"
  local registered

  if ! command -v claude > /dev/null 2>&1; then
    echo "SKIP     plugin ${id}: 'claude' not found in PATH" >&2
    return 0
  fi
  registered="$(claude plugin marketplace list --json | jq -r --arg n "${MARKETPLACE}" '.[] | select(.name == $n) | .path // .source')"
  if [[ "${registered}" == "${DIR}" ]]; then
    echo "ok       marketplace ${MARKETPLACE} (${DIR})"
  elif [[ -n "${registered}" ]]; then
    echo "CONFLICT marketplace ${MARKETPLACE} points to ${registered}, not ${DIR} (skipped)" >&2
    return 0
  elif [[ "${dry_run}" == true ]]; then
    echo "would add marketplace ${MARKETPLACE} -> ${DIR}"
  else
    claude plugin marketplace add "${DIR}" --scope user
  fi
  if claude plugin list --json | jq -e --arg id "${id}" 'any(.[]; .id == $id)' > /dev/null; then
    echo "ok       plugin ${id}"
  elif [[ "${dry_run}" == true ]]; then
    echo "would install plugin ${id}"
  else
    claude plugin install "${id}" --scope user
  fi
}

echo "== files"
link_custom_md
echo "== status line"
link_file statusline.sh "${CLAUDE_DIR}/scripts/statusline.sh"
set_status_line
echo "== skills (${SKILLS_DIR})"
for skill in herdr fresh; do
  install_skill "${skill}"
done
echo "== plugin"
register_plugin
echo "== plugin versions"
release_args=()
if [[ "${dry_run}" == true ]]; then
  release_args+=(--dry-run)
fi
"${DIR}/release.sh" sync "${release_args[@]}"
if command -v claude > /dev/null 2>&1; then
  "${DIR}/release.sh" update "${release_args[@]}"
fi
echo "== git hook"
link_hook post-commit

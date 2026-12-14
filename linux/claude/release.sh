#!/usr/bin/env bash
# Release helper for the plugins in this folder (marketplace nuky).
# A plugin version changes when a file of the plugin changes. The version in
# plugins/<plugin>/.claude-plugin/plugin.json is the only place that holds it.
#
# Usage: ./release.sh sync [--dry-run] [--quiet] [--message-file FILE]
#                                                   raise the version of every changed plugin
#                                                   Semver from a conventional commit message in FILE:
#                                                   "feat!:" (any type with "!") or "BREAKING CHANGE:" -> major, "feat" -> minor, else patch.
#                                                   Without FILE: patch
#        ./release.sh status                       show version and state of every plugin
#        ./release.sh update [--dry-run]           load the released versions into Claude Code
#
# State: plugins/<plugin>/.release-hash holds a hash of all plugin files except
# plugin.json. A new plugin gets its first hash without a version change.
set -euo pipefail

readonly DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PLUGINS_DIR="${DIR}/plugins"
readonly MARKETPLACE_FILE="${DIR}/.claude-plugin/marketplace.json"
readonly HASH_FILE=".release-hash"

command_name="${1:-}"
dry_run=false
quiet=false
message_file=""
args=("${@:2}")
index=0
while [[ "${index}" -lt "${#args[@]}" ]]; do
  case "${args[${index}]}" in
    --dry-run) dry_run=true ;;
    --quiet) quiet=true ;;
    --message-file)
      index=$((index + 1))
      message_file="${args[${index}]:?--message-file needs a value}"
      ;;
    *) echo "ERROR: unknown option ${args[${index}]}" >&2; exit 2 ;;
  esac
  index=$((index + 1))
done

log() {
  if [[ "${quiet}" == false ]]; then
    echo "$@"
  fi
}

RELEASED=()

# Shows a yellow warning box on STDERR. Arguments: the lines of the box.
show_warning_box() {
  local line
  printf '\033[33m' >&2
  echo "WARNING" >&2
  for line in "$@"; do
    echo "  ${line}" >&2
  done
  printf '\033[0m' >&2
}

# Tells the user which plugin versions were released and what to do in Claude Code. Needs RELEASED.
show_release_box() {
  [[ "${#RELEASED[@]}" -gt 0 ]] || return 0
  show_warning_box "⚠ New plugin version" "" "${RELEASED[@]}" "" \
    "Load it: linux/claude/release.sh update" \
    "Then run /reload-plugins in Claude Code, or restart the session."
}

# Prints the hash of all files of the plugin in $1, except plugin.json and the hash file.
content_hash() {
  (
    cd "$1"
    find . -type f ! -name "${HASH_FILE}" ! -path './.claude-plugin/plugin.json' ! -path '*/__pycache__/*' -print0 \
      | LC_ALL=C sort -z \
      | xargs -0 sha256sum \
      | sha256sum \
      | cut -d' ' -f1
  )
}

# Prints the bump level (major, minor or patch) of the conventional commit message in the file $1.
# Without a readable file the level is patch.
bump_level() {
  local file="$1" subject
  [[ -n "${file}" && -f "${file}" ]] || { echo patch; return 0; }
  subject="$(grep -v '^#' "${file}" | grep -m1 -v '^[[:space:]]*$' || true)"
  if [[ "${subject}" =~ ^[a-z]+(\([^\)]*\))?!: ]] || grep -qE '^BREAKING[ -]CHANGE:' "${file}"; then
    echo major
  elif [[ "${subject}" =~ ^feat(\([^\)]*\))?: ]]; then
    echo minor
  else
    echo patch
  fi
}

# Prints the version $1 raised on the level $2 (major, minor or patch). A higher level resets the lower numbers.
next_version() {
  local major minor patch
  IFS=. read -r major minor patch <<< "$1"
  case "$2" in
    major) echo "$((major + 1)).0.0" ;;
    minor) echo "${major}.$((minor + 1)).0" ;;
    *) echo "${major}.${minor}.$((patch + 1))" ;;
  esac
}

sync_plugin() {
  local plugin_dir="$1"
  local name manifest stored current version next
  name="$(basename "${plugin_dir}")"
  manifest="${plugin_dir}/.claude-plugin/plugin.json"
  current="$(content_hash "${plugin_dir}")"
  stored="$(cat "${plugin_dir}/${HASH_FILE}" 2> /dev/null || true)"
  version="$(jq -r '.version' "${manifest}")"

  if [[ -z "${stored}" ]]; then
    log "baseline ${name} ${version}"
  elif [[ "${stored}" == "${current}" ]]; then
    log "ok       ${name} ${version}"
    return 0
  else
    next="$(next_version "${version}" "$(bump_level "${message_file}")")"
    log "release  ${name} ${version} -> ${next}"
    if [[ "${dry_run}" == false ]]; then
      RELEASED+=("${name} ${version} -> ${next}")
      jq --arg version "${next}" '.version = $version' "${manifest}" > "${manifest}.tmp"
      mv "${manifest}.tmp" "${manifest}"
    fi
  fi
  if [[ "${dry_run}" == false ]]; then
    echo "${current}" > "${plugin_dir}/${HASH_FILE}"
  fi
}

status_plugin() {
  local plugin_dir="$1"
  local stored state
  stored="$(cat "${plugin_dir}/${HASH_FILE}" 2> /dev/null || true)"
  if [[ -z "${stored}" ]]; then
    state="no baseline"
  elif [[ "${stored}" == "$(content_hash "${plugin_dir}")" ]]; then
    state="released"
  else
    state="changed, run sync"
  fi
  echo "$(basename "${plugin_dir}") $(jq -r '.version' "${plugin_dir}/.claude-plugin/plugin.json") (${state})"
}

# Claude Code installs a copy of each plugin in its cache. A new version needs an update there.
update_plugins() {
  local marketplace plugin installed
  marketplace="$(jq -r '.name' "${MARKETPLACE_FILE}")"

  if [[ "${dry_run}" == true ]]; then
    echo "would update marketplace ${marketplace} and its plugins"
    return 0
  fi
  claude plugin marketplace update "${marketplace}"
  installed="$(claude plugin list --json | jq -r '.[].id')"
  while read -r plugin; do
    if grep -qxF "${plugin}@${marketplace}" <<< "${installed}"; then
      claude plugin update "${plugin}@${marketplace}"
    else
      echo "skip     ${plugin}@${marketplace} is not installed (run ai-setup.sh)"
    fi
  done < <(jq -r '.plugins[].name' "${MARKETPLACE_FILE}")
}

case "${command_name}" in
  update)
    update_plugins
    ;;
  sync | status)
    for plugin_dir in "${PLUGINS_DIR}"/*/; do
      "${command_name}_plugin" "${plugin_dir%/}"
    done
    if [[ "${command_name}" == sync ]]; then
      show_release_box
    fi
    ;;
  *)
    echo "Usage: release.sh sync [--dry-run] [--quiet] | status | update [--dry-run]" >&2
    exit 2
    ;;
esac

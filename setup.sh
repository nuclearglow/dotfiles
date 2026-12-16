#!/usr/bin/env bash
# Set up the dotfiles on an Arch workstation. It is safe to run this script again.
#   1. checks the requirements (with --install: installs the ones that are not there)
#   2. creates the links of links-workstation.txt
#   3. creates ~/.extras, installs the fonts
#   4. sets up rtk, Claude Code (linux/claude/ai-setup.sh) and the herdr integrations
#   5. runs dotfiles-check
# Usage: ./setup.sh [--dry-run] [--install]
# The script does not overwrite a file that has other content. It shows a CONFLICT line.
# --install can ask for your sudo password. It runs installers from the internet
# (rustup, Claude Code) and builds AUR packages.
set -euo pipefail

readonly DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly ZSH_DIR="${HOME}/.oh-my-zsh"
readonly ZSH_CUSTOM_DIR="${ZSH_DIR}/custom"
readonly NODE_VERSION=26

dry_run=false
install=false
for arg in "$@"; do
  case "${arg}" in
    --dry-run) dry_run=true ;;
    --install) install=true ;;
    -h | --help) sed -n '2,/^set /{/^set /!s/^# \{0,1\}//p}' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "Usage: ./setup.sh [--dry-run] [--install]" >&2; exit 2 ;;
  esac
done

export PATH="${HOME}/.cargo/bin:${HOME}/.local/bin:${HOME}/.fzf/bin:${PATH}"

problems=()
problem() { problems+=("$1"); echo "CONFLICT $1" >&2; }
have() { command -v "$1" > /dev/null 2>&1; }

# Runs the command. With --dry-run it only shows the command.
run() {
  if [[ "${dry_run}" == true ]]; then
    echo "would run: $*"
  else
    "$@"
  fi
}

# ── requirements ──────────────────────────────────────────────────────────
# Format: "command:source:package:level". Level is "required" or "optional".
readonly TOOLS=(
  make:pacman:base-devel:required
  zsh:pacman:zsh:required
  git:pacman:git:required
  curl:pacman:curl:required
  jq:pacman:jq:required
  unzip:pacman:unzip:required
  setsid:pacman:util-linux:required
  rg:pacman:ripgrep:required
  go:pacman:go:required
  fnm:pacman:fnm:required
  direnv:pacman:direnv:required
  mkcert:pacman:mkcert:required
  delta:pacman:git-delta:required
  nvim:pacman:neovim:required
  vim:pacman:vim:required
  zoxide:pacman:zoxide:required
  uv:pacman:uv:required
  eza:pacman:eza:required
  bat:pacman:bat:required
  dust:pacman:dust:required
  fd:pacman:fd:required
  btop:pacman:btop:required
  tokei:pacman:tokei:required
  wl-copy:pacman:wl-clipboard:required
  xdg-open:pacman:xdg-utils:required
  alacritty:pacman:alacritty:required
  herdr:aur:herdr-bin:required
  cargo:rustup:-:required
  macchina:cargo:macchina:required
  fresh:cargo:fresh-editor:required
  rtk:cargo-git:https://github.com/rtk-ai/rtk:required
  claude:claude:-:required
  opencode:pacman:opencode:optional
  omp:aur:oh-my-pi:optional
  docker:pacman:docker:optional
  tldr:pacman:tealdeer:optional
  ports:cargo:ports-cli:optional
  gnome-keyring-daemon:pacman:gnome-keyring:optional
)

# Directories that .zshrc needs. Format: "path|git URL".
readonly CLONES=(
  "${ZSH_DIR}|https://github.com/ohmyzsh/ohmyzsh"
  "${ZSH_CUSTOM_DIR}/themes/powerlevel10k|https://github.com/romkatv/powerlevel10k"
  "${ZSH_CUSTOM_DIR}/plugins/zsh-autosuggestions|https://github.com/zsh-users/zsh-autosuggestions"
  "${ZSH_CUSTOM_DIR}/plugins/zsh-syntax-highlighting|https://github.com/zsh-users/zsh-syntax-highlighting"
  "${ZSH_CUSTOM_DIR}/plugins/zsh-dotnet-completion|https://github.com/memark/zsh-dotnet-completion"
  "${HOME}/.fzf|https://github.com/junegunn/fzf"
)

# Prints the entries of TOOLS that are not installed.
missing_tools() {
  local entry
  for entry in "${TOOLS[@]}"; do
    have "${entry%%:*}" || echo "${entry}"
  done
}

aur_helper() {
  local helper
  for helper in yay paru; do
    have "${helper}" && { echo "${helper}"; return 0; }
  done
  return 1
}

install_missing() {
  local entry name source package level helper tmp
  local pacman_packages=() aur_packages=() cargo_entries=()
  local need_rustup=false need_claude=false

  while read -r entry; do
    [[ -n "${entry}" ]] || continue
    IFS=: read -r name source package level <<< "${entry}"
    # The cargo-git package is a URL and contains ":".
    if [[ "${entry}" == *:cargo-git:* ]]; then
      package="${entry#*:cargo-git:}"
      package="${package%:*}"
      source=cargo-git
    fi
    case "${source}" in
      pacman) pacman_packages+=("${package}") ;;
      aur) aur_packages+=("${package}") ;;
      cargo | cargo-git) cargo_entries+=("${source} ${package}") ;;
      rustup) need_rustup=true ;;
      claude) need_claude=true ;;
    esac
  done < <(missing_tools)

  if (( ${#pacman_packages[@]} )); then
    run sudo pacman -S --needed "${pacman_packages[@]}"
  fi
  if (( ${#aur_packages[@]} )); then
    if ! helper="$(aur_helper)"; then
      tmp="$(mktemp -d)"
      run git clone --depth 1 https://aur.archlinux.org/yay-bin.git "${tmp}/yay-bin"
      run bash -c "cd '${tmp}/yay-bin' && makepkg -si"
      helper=yay
    fi
    run "${helper}" -S --needed "${aur_packages[@]}"
  fi
  if [[ "${need_rustup}" == true ]]; then
    # The official installer creates ~/.cargo/env, which .zshrc loads.
    run bash -c "set -o pipefail; curl -fsSL https://sh.rustup.rs | sh -s -- -y --no-modify-path"
  fi
  for entry in "${cargo_entries[@]}"; do
    case "${entry}" in
      "cargo-git "*) run cargo install --locked --git "${entry#* }" ;;
      *) run cargo install --locked "${entry#* }" ;;
    esac
  done
  if [[ "${need_claude}" == true ]]; then
    run bash -c "set -o pipefail; curl -fsSL https://claude.ai/install.sh | bash"
  fi
}

install_clones() {
  local entry path url
  for entry in "${CLONES[@]}"; do
    path="${entry%%|*}"
    url="${entry#*|}"
    [[ -d "${path}" ]] && continue
    run git clone --depth 1 "${url}" "${path}"
  done
  if [[ ! -x "${HOME}/.fzf/bin/fzf" ]]; then
    # --bin only: ~/.fzf.zsh comes from this repository.
    run "${HOME}/.fzf/install" --bin
  fi
}

install_node() {
  local packages=""
  have fnm || return 0
  if ! fnm list 2> /dev/null | grep -q "v${NODE_VERSION}\."; then
    run fnm install "${NODE_VERSION}"
    run fnm default "${NODE_VERSION}"
  fi
  # The list of global packages is in ~/.extras, or in the template before the first run.
  local extras="${HOME}/.extras"
  [[ -f "${extras}" ]] || extras="${DIR}/linux/.extras"
  packages="$(sed -n 's/^export NPM_GLOBAL_PACKAGES="\(.*\)"/\1/p' "${extras}")"
  if [[ -n "${packages}" ]]; then
    # shellcheck disable=SC2086 # one argument for each package
    run fnm exec --using="${NODE_VERSION}" npm install --global ${packages}
  fi
}

check_requirements() {
  local entry name level path
  local found_missing=false

  while read -r entry; do
    [[ -n "${entry}" ]] || continue
    found_missing=true
    name="${entry%%:*}"
    level="${entry##*:}"
    echo "MISSING  ${name} (${level}): ${entry#*:}" | sed 's/:[a-z]*$//'
    if [[ "${level}" == required ]]; then
      problems+=("${name} is not installed")
    fi
  done < <(missing_tools)
  for entry in "${CLONES[@]}"; do
    path="${entry%%|*}"
    if [[ ! -d "${path}" ]]; then
      found_missing=true
      echo "MISSING  ${path} (required): ${entry#*|}"
      problems+=("${path} is not there")
    fi
  done
  if [[ "${found_missing}" == false ]]; then
    echo "ok       all requirements"
  elif [[ "${install}" == false ]]; then
    echo "NOTE     run ./setup.sh --install to install them"
  fi
}

# ── links ─────────────────────────────────────────────────────────────────
create_links() {
  local live repo _ dest src count=0

  while read -r live repo _; do
    [[ -z "${live:-}" || "${live}" == \#* ]] && continue
    dest="${HOME}/${live}"
    src="${DIR}/${repo}"
    if [[ ! -e "${src}" ]]; then
      problem "${repo} is in the link list but not in the repository"
    elif [[ -L "${dest}" && "${dest}" -ef "${src}" ]]; then
      count=$((count + 1))
    elif [[ -f "${dest}" && ! -L "${dest}" ]] && cmp -s "${dest}" "${src}"; then
      run ln -sfn "${src}" "${dest}"
    elif [[ -e "${dest}" || -L "${dest}" ]]; then
      problem "${dest} has other content. To use the repository file: mv ${dest} ${dest}.bak"
    else
      run mkdir -p "$(dirname "${dest}")"
      run ln -s "${src}" "${dest}"
    fi
  done < "${DIR}/links-workstation.txt"
  echo "ok       ${count} links were there before"
}

# ── local files and fonts ─────────────────────────────────────────────────
create_extras() {
  if [[ -e "${HOME}/.extras" ]]; then
    echo "ok       ~/.extras"
  else
    run cp "${DIR}/linux/.extras" "${HOME}/.extras"
  fi
}

# The git name and email are not in the repository. A copy is in the Synology folder.
link_git_identity() {
  local dest="${HOME}/.gitconfig.local"
  local src="${HOME}/bunkerdrive/backups/dotfiles/gitconfig.local"

  if [[ -e "${dest}" ]]; then
    echo "ok       ~/.gitconfig.local"
  elif [[ -f "${src}" ]]; then
    run ln -sfn "${src}" "${dest}"
  else
    echo "NOTE     create ~/.gitconfig.local with [user] name and email"
  fi
}

install_fonts() {
  local dest="${HOME}/.local/share/fonts" font changed=false
  for font in "${DIR}"/fonts/*.ttf; do
    [[ -e "${dest}/${font##*/}" ]] && continue
    run mkdir -p "${dest}"
    run cp "${font}" "${dest}/"
    changed=true
  done
  if [[ "${changed}" == true ]] && have fc-cache; then
    run fc-cache -f "${dest}"
  else
    echo "ok       fonts"
  fi
}

# ── tools ─────────────────────────────────────────────────────────────────
setup_rtk() {
  local claude_md="${HOME}/.claude/CLAUDE.md" had_claude_md=false

  [[ -f "${claude_md}" ]] && had_claude_md=true
  if [[ -f "${HOME}/.claude/RTK.md" ]]; then
    echo "ok       rtk"
  elif have rtk; then
    run rtk init --global --auto-patch
  else
    echo "SKIP     rtk: not installed"
  fi
  # A new CLAUDE.md gets the import of the own instructions.
  if [[ "${had_claude_md}" == false ]]; then
    if [[ "${dry_run}" == true ]]; then
      echo "would add @CLAUDE.custom.md to ${claude_md}"
    elif ! grep -qxF "@CLAUDE.custom.md" "${claude_md}" 2> /dev/null; then
      mkdir -p "${claude_md%/*}"
      printf '\n@CLAUDE.custom.md\n' >> "${claude_md}"
    fi
  fi
}

setup_claude() {
  local args=()
  if ! have jq || ! have claude; then
    echo "SKIP     ai-setup.sh: jq and claude are necessary"
    return 0
  fi
  [[ "${dry_run}" == true ]] && args+=(--dry-run)
  "${DIR}/linux/claude/ai-setup.sh" "${args[@]}" || problems+=("ai-setup.sh stopped with an error")
}

setup_herdr() {
  local agent
  have herdr || { echo "SKIP     herdr integrations: herdr is not installed"; return 0; }
  for agent in opencode omp; do
    have "${agent}" || continue
    if herdr integration status 2> /dev/null | grep -q "^${agent}: current"; then
      echo "ok       herdr integration ${agent}"
    else
      run herdr integration install "${agent}" || problems+=("herdr integration ${agent} failed")
    fi
  done
}

# ── main ──────────────────────────────────────────────────────────────────
if [[ "${DIR}" != "${HOME}/workspace/dotfiles" ]]; then
  problem "the shell files expect the repository in ~/workspace/dotfiles, not in ${DIR}"
fi

if [[ "${install}" == true ]]; then
  echo "== install"
  install_missing
  install_clones
  install_node
fi
echo "== requirements"
check_requirements
echo "== links"
create_links
echo "== local files"
create_extras
link_git_identity
install_fonts
echo "== rtk"
setup_rtk
echo "== claude code"
setup_claude
echo "== herdr"
setup_herdr
echo "== check"
if [[ "${dry_run}" == true ]]; then
  echo "would run: dotfiles-check"
else
  "${DIR}/linux/bin/dotfiles-check" -q || problems+=("dotfiles-check found problems")
fi
if [[ "${SHELL:-}" != */zsh ]]; then
  echo "NOTE     make zsh your shell: chsh -s /usr/bin/zsh"
fi

if (( ${#problems[@]} )); then
  echo
  echo "Not complete:"
  printf '  - %s\n' "${problems[@]}"
  exit 1
fi
echo "Done. Open a new terminal."

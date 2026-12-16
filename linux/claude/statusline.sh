#!/usr/bin/env bash
# Claude Code status line (one line):
#   model │ dir git │ cost │ session tokens in/out/cached │ cache hit │ context │ 5h │ 7d allowance
input=$(cat)
j() { jq -r "$1 // empty" <<<"$input"; }

# ── colors ────────────────────────────────────────────────────────────────
R=$'\e[0m'; DIM=$'\e[2m'; B=$'\e[1m'
C_ACC=$'\e[38;5;209m'   # claude orange
C_CYAN=$'\e[38;5;80m'; C_BLUE=$'\e[38;5;75m'; C_MAG=$'\e[38;5;176m'; C_IN=$'\e[38;5;210m'
C_OK=$'\e[38;5;114m'; C_WARN=$'\e[38;5;221m'; C_HOT=$'\e[38;5;203m'
SEP=" ${DIM}│${R} "

pct_color() { # higher = worse
  local p=${1:-0}
  if   (( p >= 80 )); then printf '%s' "$C_HOT"
  elif (( p >= 50 )); then printf '%s' "$C_WARN"
  else printf '%s' "$C_OK"; fi
}
bar() { # bar <pct> <width>
  local p=${1:-0} w=${2:-5} out="" i full
  (( p > 100 )) && p=100
  full=$(( (p * w + 50) / 100 ))
  (( p > 0 && full == 0 )) && full=1
  for ((i = 0; i < w; i++)); do
    if (( i < full )); then out+="▰"; else out+="▱"; fi
  done
  printf '%s%s%s' "$(pct_color "$p")" "$out" "$R"
}
human() { # 1234567 -> 1.2M
  awk -v n="${1:-0}" 'BEGIN{
    if (n>=1e9) printf "%.1fB", n/1e9; else if (n>=1e6) printf "%.1fM", n/1e6;
    else if (n>=1e3) printf "%.0fk", n/1e3; else printf "%d", n }'
}
until_ts() { # epoch -> "2h14m" / "3d4h"
  local s=$(( ${1:-0} - $(date +%s) ))
  (( s <= 0 )) && { printf 'now'; return; }
  local d=$((s/86400)) h=$((s%86400/3600)) m=$((s%3600/60))
  if (( d > 0 )); then printf '%dd%dh' "$d" "$h"
  elif (( h > 0 )); then printf '%dh%02dm' "$h" "$m"
  else printf '%dm' "$m"; fi
}

# ── model / dir / git / cost ──────────────────────────────────────────────
model=$(j .model.display_name); dir=$(j .workspace.current_dir)
cost=$(j .cost.total_cost_usd); fast=$(j .fast_mode)

out="${C_ACC}${B}✻ ${model:-Claude}${R}"
[[ $fast == true ]] && out+=" ${C_WARN}⚡${R}"
out+="${SEP}${C_BLUE}${dir##*/}${R}"
if branch=$(git -C "$dir" branch --show-current 2>/dev/null) && [[ -n $branch ]]; then
  dirty=""; [[ -n $(git -C "$dir" status --porcelain 2>/dev/null | head -1) ]] && dirty="*"
  out+=" ${C_MAG}⎇ ${branch}${dirty}${R}"
fi

# ── session token totals (summed from transcript, cached by file size) ────
tp=$(j .transcript_path); sid=$(j .session_id)
tin=0; tout=0; tcr=0; tcw=0
if [[ -f $tp ]]; then
  cache="${XDG_CACHE_HOME:-$HOME/.cache}/claude-statusline/${sid}"
  mkdir -p "${cache%/*}"
  size=$(stat -c %s "$tp")
  if [[ -f $cache ]] && read -r csize tin tout tcr tcw <"$cache" && [[ $csize == "$size" ]]; then :; else
    read -r tin tout tcr tcw < <(
      jq -rn '[inputs | select(.type=="assistant" and .message.usage) | {id: .message.id, u: .message.usage}]
              | unique_by(.id) | map(.u)
              | "\(map(.input_tokens // 0)|add // 0) \(map(.output_tokens // 0)|add // 0) \(map(.cache_read_input_tokens // 0)|add // 0) \(map(.cache_creation_input_tokens // 0)|add // 0)"' \
        "$tp" 2>/dev/null)
    echo "$size ${tin:-0} ${tout:-0} ${tcr:-0} ${tcw:-0}" >"$cache"
  fi
fi
out+="${SEP}${C_CYAN}↓$(human "$tout")${R} ${C_IN}↑$(human $(( tin + tcw )))${R} ${DIM}⟳$(human "$tcr")${R}"
[[ -n $cost ]] && out+="${SEP}${C_WARN}\$$(printf '%.2f' "$cost")${R}"

# ── cache hit rate ────────────────────────────────────────────────────────
hit=$(j .prompt_cache.hit_ratio)
if [[ -n $hit ]]; then
  hp=$(awk -v h="$hit" 'BEGIN{printf "%d", h*100+0.5}')
  hc=$C_OK; (( hp < 80 )) && hc=$C_WARN; (( hp < 50 )) && hc=$C_HOT
  warm=$(j .prompt_cache.warm); exp=$(j .prompt_cache.expires_at)
  state="${DIM}cold${R}"
  [[ $warm == true && -n $exp ]] && state="${DIM}$(until_ts "$exp")${R}"
  out+="${SEP}⚡${hc}${B}${hp}%${R} ${state}"
fi

# ── context + subscription allowance ──────────────────────────────────────
ctx=$(j .context_window.used_percentage)
[[ -n $ctx ]] && out+="${SEP}ctx $(bar "$ctx") $(pct_color "$ctx")${ctx}%${R}"

for win in five_hour:5h seven_day:7d; do
  key=${win%%:*}; label=${win##*:}
  p=$(j ".rate_limits.${key}.used_percentage"); r=$(j ".rate_limits.${key}.resets_at")
  [[ -z $p ]] && continue
  p=${p%.*}
  out+="${SEP}${label} $(bar "$p") $(pct_color "$p")${B}${p}%${R}"
  [[ -n $r ]] && out+=" ${DIM}↻$(until_ts "$r")${R}"
done

# ── per-model weekly allowance (Fable) ────────────────────────────────────
# The status line input has no per-model limits. Claude Code keeps them in
# .claude.json. `claude -p /usage` refreshes them and uses no tokens. The
# refresh runs in the background, at most one time in 5 minutes.
usage_dir="${XDG_CACHE_HOME:-$HOME/.cache}/claude-statusline"
stamp="$usage_dir/usage.stamp"
mkdir -p "$usage_dir"
if [[ ! -f $stamp ]] || (( $(date +%s) - $(stat -c %Y "$stamp") >= 300 )); then
  touch "$stamp"
  (cd "$usage_dir" && setsid -f timeout 60 claude -p /usage --no-session-persistence \
    --strict-mcp-config --settings '{"disableAllHooks":true}' </dev/null >/dev/null 2>&1)
fi
while IFS=$'\t' read -r label p r; do
  [[ -z $label ]] && continue
  label=${label,,}
  out+="${SEP}${label:0:1} $(bar "$p") $(pct_color "$p")${B}${p}%${R}"
  [[ -n $r ]] && out+=" ${DIM}↻$(until_ts "$(date -d "$r" +%s)")${R}"
done < <(jq -r '.cachedUsageUtilization.utilization.limits[]?
    | select(.kind == "weekly_scoped" and .scope.model.display_name != null)
    | [.scope.model.display_name, (.percent | floor), .resets_at // ""] | @tsv' \
  "${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json" 2>/dev/null)

printf '%s\n' "$out"

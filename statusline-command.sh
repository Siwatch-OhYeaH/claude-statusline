#!/bin/bash

# Claude Code status line — context, tokens, branch, model, rate limits + countdown
# Standard status line for Oracle family
# Install: curl -fsSL https://raw.githubusercontent.com/Siwatch-OhYeaH/claude-statusline/master/install.sh | bash

input=$(cat)

cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // "~"')
model_display=$(echo "$input" | jq -r '.model.display_name // .model.id // "Claude"')
pct=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)
used_k=$(echo "$input" | jq -r '((.context_window.current_usage | .input_tokens + .cache_creation_input_tokens + .cache_read_input_tokens + .output_tokens) // 0) / 1000 | floor')
max_k=$(echo "$input" | jq -r '(.context_window.context_window_size // 0) / 1000 | floor')
total_in=$(echo "$input" | jq -r '(.context_window.total_input_tokens // 0)')
total_out=$(echo "$input" | jq -r '(.context_window.total_output_tokens // 0)')

# Model: opus/sonnet/haiku + effort
model_lower=$(echo "$model_display" | tr '[:upper:]' '[:lower:]')
if echo "$model_lower" | grep -q 'opus'; then model="opus"
elif echo "$model_lower" | grep -q 'sonnet'; then model="sonnet"
elif echo "$model_lower" | grep -q 'haiku'; then model="haiku"
else model="claude"; fi
effort=$(echo "$input" | jq -r '.effort.level // .reasoning_effort // empty')
[ -z "$effort" ] && effort=$(jq -r '.effortLevel // empty' "$cwd/.claude/settings.local.json" 2>/dev/null)
[ -z "$effort" ] && effort=$(jq -r '.effortLevel // empty' "$cwd/.claude/settings.json" 2>/dev/null)
[ -z "$effort" ] && effort=$(jq -r '.effortLevel // empty' ~/.claude/settings.json 2>/dev/null)
[ -n "$effort" ] && model="${model}/${effort}"

# Directory: basename only
display_dir=$(basename "$cwd")

# Git branch (no-lock) + dirty marker
branch=""
if git -C "$cwd" --no-optional-locks rev-parse --git-dir >/dev/null 2>&1; then
  branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null \
    || git -C "$cwd" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
  if ! git -C "$cwd" --no-optional-locks diff-index --quiet HEAD -- 2>/dev/null; then
    branch="${branch}*"
  fi
fi

# Tmux session name
tmux_session=""
[ -n "$TMUX" ] && tmux_session=$(tmux display-message -p '#S' 2>/dev/null)

# Auto-compact adjustment
compact_val=$(jq -r 'if .autoCompactEnabled == false then "false" else "true" end' ~/.claude.json 2>/dev/null)
compact_pct=${CLAUDE_AUTOCOMPACT_PCT_OVERRIDE:-80}
if [ "$compact_val" != "false" ] && [ "$max_k" -gt 0 ]; then
  max_k=$((max_k * compact_pct / 100))
  pct=$((used_k * 100 / max_k))
fi

# Context color
if [ "$pct" -ge 80 ]; then ctx_color="\033[31m"
elif [ "$pct" -ge 50 ]; then ctx_color="\033[33m"
else ctx_color="\033[32m"; fi

reset="\033[0m"
model_color="\033[36m"

# Session name color — auto-detect from oracle name, fallback to env or light blue
# Customize: export STATUSLINE_SESSION_COLOR="\033[38;2;R;G;Bm" in .zshrc
if [ -n "$STATUSLINE_SESSION_COLOR" ]; then
  session_color="$STATUSLINE_SESSION_COLOR"
else
  case "$tmux_session" in
    *miipan*)    session_color="\033[38;2;253;216;53m" ;;   # #fdd835 yellow
    *cardinal*)  session_color="\033[38;2;220;20;60m" ;;    # #dc143c crimson
    *davinci*)   session_color="\033[38;2;196;30;58m" ;;    # #c41e3a renaissance red
    *himmel*)    session_color="\033[38;2;66;165;245m" ;;   # #42a5f5 blue
    *lelouch*)   session_color="\033[38;2;124;77;255m" ;;   # #7c4dff violet
    *oda*)       session_color="\033[38;2;244;197;66m" ;;   # #f4c542 straw hat
    *sibyl*)     session_color="\033[38;2;0;230;118m" ;;    # #00e676 neon green
    *uemu*)      session_color="\033[38;2;236;64;122m" ;;   # #ec407a pink
    *)           session_color="\033[38;2;66;165;245m" ;;   # default light blue
  esac
fi

now=$(date '+%m/%d %H:%M')

# Rate limits + countdown to reset
rl_5h=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
rl_5h_reset=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
rl_7d=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
rl_7d_reset=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')
now_epoch=$(date +%s)

countdown() {
  local resets_at="$1"
  if [ -n "$resets_at" ] && [ "$resets_at" -gt "$now_epoch" ] 2>/dev/null; then
    local remain=$((resets_at - now_epoch))
    local h=$((remain / 3600)); local m=$(( (remain % 3600) / 60 ))
    if [ "$h" -ge 24 ]; then
      local d=$((h / 24)); h=$((h % 24))
      printf '⏐%dd%dh%02dm' "$d" "$h" "$m"
    else
      printf '⏐%dh%02dm' "$h" "$m"
    fi
  fi
}

rate_str=""
if [ -n "$rl_5h" ] || [ -n "$rl_7d" ]; then
  if [ -n "$rl_5h" ]; then
    rl5i=$(printf "%.0f" "$rl_5h")
    if [ "$rl5i" -lt 50 ]; then rl5c="\033[32m"; elif [ "$rl5i" -lt 80 ]; then rl5c="\033[33m"; else rl5c="\033[31m"; fi
    rl5="${rl5c}5h:${rl5i}%$(countdown "$rl_5h_reset")${reset}"
  else rl5="5h:-"; fi
  if [ -n "$rl_7d" ]; then
    rl7i=$(printf "%.0f" "$rl_7d")
    if [ "$rl7i" -lt 50 ]; then rl7c="\033[32m"; elif [ "$rl7i" -lt 80 ]; then rl7c="\033[33m"; else rl7c="\033[31m"; fi
    rl7="${rl7c}7d:${rl7i}%$(countdown "$rl_7d_reset")${reset}"
  else rl7="7d:-"; fi
  rate_str=" • ${rl5} ${rl7}"
fi

# Output
if [ -n "$tmux_session" ]; then
  printf '%b[%s]%b ' "$session_color" "$tmux_session" "$reset"
fi
printf '%s • ' "$now"
printf '%b%s%%(%sk/%sk)%b' "$ctx_color" "$pct" "$used_k" "$max_k" "$reset"
total=$((total_in + total_out))
[ "$total" -gt 0 ] && printf ' t:%s' "$(printf '%d' "$total" | sed ':a;s/\B[0-9]\{3\}$/,&/;ta')"
printf ' • %s' "$display_dir"
[ -n "$branch" ] && printf ' %s' "$branch"
printf ' • %b%s%b' "$model_color" "$model" "$reset"
printf '%b\n' "$rate_str"

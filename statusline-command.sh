#!/bin/bash
# Compact status line for Claude Code.
# Reads status JSON from stdin and renders a colored status line.
#
# Lives on native ext4 (not /mnt/c): this runs every refreshInterval, and a
# 9p/drvfs stall would otherwise freeze the prompt or blank the line entirely.

input=$(cat)

# ---------- Colors (256-color ANSI, safe for dimmed themes) ----------
RESET='\033[0m'
LIGHT_BLUE='\033[38;5;117m'
GREEN='\033[38;5;114m'
YELLOW='\033[38;5;221m'
ORANGE='\033[38;5;208m'
RED='\033[38;5;203m'
GRAY='\033[38;5;245m'
TRACK='\033[38;5;238m'
CLAUDE_ORANGE='\033[38;5;173m'
# Deliberately outside the green→yellow→orange→red usage ramp: this signals a
# pricing tier, not a fullness level, and must not be mistaken for either.
LONG_CTX='\033[38;5;176m'

# Repo-label color override, kept for compatibility with earlier releases:
#   export STATUSLINE_SESSION_COLOR="\033[38;2;255;171;0m"   # amber
[ -n "${STATUSLINE_SESSION_COLOR:-}" ] && LIGHT_BLUE="$STATUSLINE_SESSION_COLOR"

# ---------- Parse fields from stdin JSON ----------
# One jq invocation emitting newline-separated values, rather than one process
# per field — this runs on every refresh, so ~20 spawns per tick adds up.
# Booleans go through tostring: jq's // treats `false` as empty otherwise.
{
  IFS= read -r MODEL
  IFS= read -r EFFORT
  IFS= read -r CWD
  IFS= read -r GIT_WT
  IFS= read -r WT_NAME
  IFS= read -r WT_BRANCH
  IFS= read -r REPO_OWNER
  IFS= read -r REPO_NAME
  IFS= read -r TOTAL_IN
  IFS= read -r CTX_SIZE
  IFS= read -r USED_PCT
  IFS= read -r OVER_200K
  IFS= read -r PR_NUM
  IFS= read -r PR_STATE
  IFS= read -r FIVE_PCT
  IFS= read -r FIVE_RESET
  IFS= read -r WEEK_PCT
  IFS= read -r WEEK_RESET
} <<EOF
$(printf '%s' "$input" | jq -r '[
  (.model.display_name // "model"),
  (.effort.level // ""),
  (.workspace.current_dir // .cwd // ""),
  (.workspace.git_worktree // ""),
  (.worktree.name // ""),
  (.worktree.branch // ""),
  (.workspace.repo.owner // ""),
  (.workspace.repo.name // ""),
  (.context_window.total_input_tokens // 0),
  (.context_window.context_window_size // 0),
  (.context_window.used_percentage // ""),
  (.exceeds_200k_tokens | tostring),
  (.pr.number // ""),
  (.pr.review_state // ""),
  (.rate_limits.five_hour.used_percentage // ""),
  (.rate_limits.five_hour.resets_at // ""),
  (.rate_limits.seven_day.used_percentage // ""),
  (.rate_limits.seven_day.resets_at // "")
] | .[]' 2>/dev/null)
EOF

# jq failing outright (malformed stdin) leaves every var empty, not just the
# absent ones — keep a label so the line never renders as a bare separator.
[ -z "$MODEL" ] && MODEL="model"

# Bound every git call: on a stalled filesystem an unbounded call hangs the
# whole status line, and with it the prompt.
if command -v timeout >/dev/null 2>&1; then
  git_q() { timeout 1s git --no-optional-locks "$@" 2>/dev/null; }
else
  git_q() { git --no-optional-locks "$@" 2>/dev/null; }
fi

# ---------- Repo identity + location ----------
# Resolve the current worktree's top level and the main repo's root (shared
# .git dir's parent) so the repo label holds even from a subfolder or a
# linked worktree.
GIT_TOPLEVEL=""
MAIN_ROOT=""
if [ -n "$CWD" ]; then
  GIT_TOPLEVEL=$(git_q -C "$CWD" rev-parse --show-toplevel)
  GIT_COMMON_DIR=$(git_q -C "$CWD" rev-parse --git-common-dir)
  if [ -n "$GIT_COMMON_DIR" ]; then
    case "$GIT_COMMON_DIR" in
      /*) : ;;
      *) GIT_COMMON_DIR="$CWD/$GIT_COMMON_DIR" ;;
    esac
    MAIN_ROOT=$(cd "$(dirname "$GIT_COMMON_DIR")" 2>/dev/null && pwd)
  fi
fi

# Repo label: the repo name from the origin remote when Claude Code supplies
# it, else the repo root's folder name, else the cwd's. Deliberately without
# the owner prefix — it's the same for every repo you own, so it costs width
# without distinguishing anything.
if [ -n "$REPO_NAME" ]; then
  AGENT_NAME="$REPO_NAME"
elif [ -n "$MAIN_ROOT" ]; then
  AGENT_NAME=$(basename "$MAIN_ROOT")
elif [ -n "$CWD" ]; then
  AGENT_NAME=$(basename "$CWD")
else
  AGENT_NAME="claude"
fi

# Location shows only what the repo label does NOT already convey: the path
# *below* the repo root. At the root it collapses to empty and the whole
# segment is dropped, instead of echoing the repo name a second time.
SUBPATH=""
if [ -n "$MAIN_ROOT" ] && [ -n "$CWD" ]; then
  case "$CWD" in
    "$MAIN_ROOT") SUBPATH="" ;;
    "$MAIN_ROOT"/*) SUBPATH="${CWD#"$MAIN_ROOT"/}" ;;
    *) SUBPATH=$(basename "$CWD") ;;
  esac
elif [ -n "$CWD" ]; then
  # Not in a repo: the label is already the cwd's basename, so add nothing.
  SUBPATH=""
fi

# Worktree label: only when CWD sits in a *linked* worktree (its toplevel
# differs from the main repo root), so the display can call it out by name.
WT_LABEL=""
if [ -n "$GIT_TOPLEVEL" ] && [ -n "$MAIN_ROOT" ] && [ "$GIT_TOPLEVEL" != "$MAIN_ROOT" ]; then
  WT_LABEL=$(basename "$GIT_TOPLEVEL")
fi

BRANCH=""
if [ -n "$WT_BRANCH" ]; then
  BRANCH="$WT_BRANCH"
elif [ -n "$GIT_WT" ]; then
  BRANCH="$GIT_WT"
elif [ -n "$WT_NAME" ]; then
  BRANCH="$WT_NAME"
elif [ -n "$CWD" ]; then
  BRANCH=$(git_q -C "$CWD" branch --show-current)
fi

PAREN=""
if [ -n "$WT_LABEL" ] && [ -n "$BRANCH" ]; then
  PAREN="${WT_LABEL}:${BRANCH}"
elif [ -n "$WT_LABEL" ]; then
  PAREN="$WT_LABEL"
elif [ -n "$BRANCH" ]; then
  PAREN="$BRANCH"
fi

LOCATION=""
if [ -n "$SUBPATH" ] && [ -n "$PAREN" ]; then
  LOCATION="${SUBPATH} ${GRAY}(${PAREN})${RESET}"
elif [ -n "$SUBPATH" ]; then
  LOCATION="$SUBPATH"
elif [ -n "$PAREN" ]; then
  LOCATION="${GRAY}(${PAREN})${RESET}"
fi

# ---------- Model / effort ----------
# Drop a trailing "(… context)" qualifier: the context segment right next to
# this already prints the window size, so the parenthetical is pure repetition
# and costs ~12 columns.
MODEL="${MODEL% (*context)}"
MODEL_STR="${CLAUDE_ORANGE}${MODEL}${RESET}"
[ -n "$EFFORT" ] && MODEL_STR="${MODEL_STR} ${CLAUDE_ORANGE}[${EFFORT}]${RESET}"

# ---------- Context usage bar ----------
CTX_STR=""
if [ -n "$CTX_SIZE" ] && [ "$CTX_SIZE" != "0" ] && [ "$CTX_SIZE" != "null" ]; then
  if [ -z "$USED_PCT" ] || [ "$USED_PCT" = "null" ]; then
    USED_PCT=$(awk -v a="$TOTAL_IN" -v b="$CTX_SIZE" 'BEGIN{ if (b>0) printf "%.1f", (a/b)*100; else print 0 }')
  fi

  PCT_INT=$(awk -v p="$USED_PCT" 'BEGIN{v=int(p); if(v<0)v=0; if(v>100)v=100; print v}')

  if [ "$PCT_INT" -ge 80 ]; then
    CTX_COLOR="$RED"
  elif [ "$PCT_INT" -ge 60 ]; then
    CTX_COLOR="$ORANGE"
  elif [ "$PCT_INT" -ge 30 ]; then
    CTX_COLOR="$YELLOW"
  else
    CTX_COLOR="$GREEN"
  fi

  BAR_LEN=4
  # Round to nearest segment, but guarantee at least 1 filled segment as soon as
  # usage is > 0% — otherwise low single-digit usage rounds down to 0 filled
  # segments and the whole bar renders in the dim track color with no accent
  # color visible at all.
  FILLED=$(awk -v p="$PCT_INT" -v len="$BAR_LEN" 'BEGIN{f=int((p*len)/100 + 0.5); if(p>0 && f<1) f=1; if(f>len) f=len; print f}')

  # Battery-style bar: filled portion (usage, grows left→right) in the alert
  # color, remaining portion in a dim track color — two-tone like a battery gauge.
  FILL_BAR=""
  i=1
  while [ "$i" -le "$FILLED" ]; do
    FILL_BAR="${FILL_BAR}█"
    i=$((i + 1))
  done
  EMPTY_BAR=""
  i=$((FILLED + 1))
  while [ "$i" -le "$BAR_LEN" ]; do
    EMPTY_BAR="${EMPTY_BAR}█"
    i=$((i + 1))
  done

  BAR="${CTX_COLOR}${FILL_BAR}${RESET}${TRACK}${EMPTY_BAR}${RESET}"

  # k below a million, M at or above it — 258k/1M rather than 258k/1000k.
  # Provider-agnostic: a 500k or 2M window formats just as sensibly.
  fmt_tokens() {
    awk -v t="$1" 'BEGIN{
      if (t >= 1000000) { v = t/1000000; if (v == int(v)) printf "%dM", v; else printf "%.1fM", v }
      else printf "%dk", int(t/1000 + 0.5)
    }'
  }
  IN_K=$(fmt_tokens "$TOTAL_IN")
  MAX_K=$(fmt_tokens "$CTX_SIZE")

  # Past 200k the long-context pricing tier kicks in. Recolor the token count
  # rather than appending a glyph — costs zero columns, and a marker sitting
  # flush against the window size read as part of it ("1M⁺") instead of as a
  # property of the amount used.
  TOK_COLOR="$CTX_COLOR"
  [ "$OVER_200K" = "true" ] && TOK_COLOR="$LONG_CTX"

  CTX_STR="${GRAY}Ctx${RESET} ${BAR} ${TOK_COLOR}${IN_K}/${MAX_K}${RESET}"
fi

# ---------- Open PR for the current branch ----------
PR_STR=""
if [ -n "$PR_NUM" ]; then
  case "$PR_STATE" in
    approved)          PR_MARK=" ${GREEN}✓${RESET}" ;;
    changes_requested) PR_MARK=" ${RED}✗${RESET}" ;;
    pending)           PR_MARK=" ${YELLOW}·${RESET}" ;;
    draft)             PR_MARK=" ${GRAY}○${RESET}" ;;
    *)                 PR_MARK="" ;;
  esac
  PR_STR="${GRAY}PR#${RESET}${PR_NUM}${PR_MARK}"
fi

# ---------- Rate limit usage (5h / 7d), when provided by Claude Code ----------
color_for_pct() {
  local p="$1"
  local pi
  pi=$(awk -v p="$p" 'BEGIN{v=int(p); if(v<0)v=0; print v}')
  if [ "$pi" -ge 75 ]; then
    printf '%s' "$RED"
  elif [ "$pi" -ge 50 ]; then
    printf '%s' "$YELLOW"
  else
    printf '%s' "$GREEN"
  fi
}

# Normalize a resets_at value to epoch seconds. Claude Code sends epoch
# seconds, but accept epoch-millis and ISO-8601 too so the countdown doesn't
# silently vanish if the field's shape ever changes.
to_epoch() {
  local v="$1"
  case "$v" in
    *[!0-9]*) date -d "$v" +%s 2>/dev/null ;;
    ????????????*) awk -v v="$v" 'BEGIN{printf "%d", v/1000}' ;;
    *) printf '%s' "$v" ;;
  esac
}

NOW_EPOCH=$(date +%s)

# Seconds remaining until a reset. Emits nothing — same as a missing field —
# when the target is zero or already past, so callers hide the countdown
# entirely. A rolled-over window has no countdown to show, and rendering it as
# "0h0m" reads like "quota exhausted" when it means the opposite: the window
# reset and the full allowance is available. Applies to both 5h and 7d.
secs_left() {
  local target
  target=$(to_epoch "$1")
  [ -z "$target" ] && return 1
  awk -v t="$target" -v n="$NOW_EPOCH" 'BEGIN{d=t-n; if(d<=0) exit 1; printf "%d", d}'
}

RATE_STR=""
if [ -n "$FIVE_PCT" ] && [ "$FIVE_PCT" != "null" ]; then
  FIVE_COLOR=$(color_for_pct "$FIVE_PCT")
  FIVE_PCT_INT=$(awk -v p="$FIVE_PCT" 'BEGIN{printf "%d", p}')
  FIVE_LEFT_STR=""
  if [ -n "$FIVE_RESET" ] && [ "$FIVE_RESET" != "null" ]; then
    S=$(secs_left "$FIVE_RESET")
    # 5h window: hour/minute remaining, e.g. "2h34m"
    [ -n "$S" ] && FIVE_LEFT_STR="${GRAY}(⏳$(awk -v s="$S" 'BEGIN{printf "%dh%dm", int(s/3600), int((s%3600)/60)}'))${RESET}"
  fi
  RATE_STR="${FIVE_COLOR}5h:${FIVE_PCT_INT}%${RESET}${FIVE_LEFT_STR}"
fi

if [ -n "$WEEK_PCT" ] && [ "$WEEK_PCT" != "null" ]; then
  WEEK_COLOR=$(color_for_pct "$WEEK_PCT")
  WEEK_PCT_INT=$(awk -v p="$WEEK_PCT" 'BEGIN{printf "%d", p}')
  WEEK_LEFT_STR=""
  if [ -n "$WEEK_RESET" ] && [ "$WEEK_RESET" != "null" ]; then
    S=$(secs_left "$WEEK_RESET")
    # 7d window: days/hours remaining, e.g. "3d12h"
    [ -n "$S" ] && WEEK_LEFT_STR="${GRAY}(📅 $(awk -v s="$S" 'BEGIN{printf "%dd%dh", int(s/86400), int((s%86400)/3600)}'))${RESET}"
  fi
  # 5h and 7d are one logical group, so a plain space binds them tighter than
  # the pipe that divides the top-level segments.
  [ -n "$RATE_STR" ] && RATE_STR="${RATE_STR} "
  RATE_STR="${RATE_STR}${WEEK_COLOR}7d:${WEEK_PCT_INT}%${RESET}${WEEK_LEFT_STR}"
fi

# ---------- Assemble ----------
SEP=" ${GRAY}|${RESET} "

OUT="${LIGHT_BLUE}${AGENT_NAME}${RESET}${SEP}${MODEL_STR}"
[ -n "$CTX_STR" ]  && OUT="${OUT}${SEP}${CTX_STR}"
[ -n "$RATE_STR" ] && OUT="${OUT}${SEP}${RATE_STR}"
[ -n "$PR_STR" ]   && OUT="${OUT}${SEP}${PR_STR}"
# Location goes last: least volatile field, so trailing it keeps the
# model/context/rate-limit readouts at a stable position near the left edge.
[ -n "$LOCATION" ] && OUT="${OUT}${SEP}${LOCATION}"

printf "%b\n" "$OUT"

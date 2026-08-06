#!/bin/bash
# Install the Claude Code status line.
#
#   curl -fsSL https://raw.githubusercontent.com/Siwatch-OhYeaH/claude-statusline/master/install.sh | bash
#
# or, from a clone:
#
#   ./install.sh
#
# Flags: --uninstall   restore the previous statusLine setting and remove the script
#        --dry-run     show what would change, write nothing

set -euo pipefail

REPO_RAW="https://raw.githubusercontent.com/Siwatch-OhYeaH/claude-statusline/master"
DEST="${HOME}/.claude/statusline-command.sh"
SETTINGS="${HOME}/.claude/settings.json"
REFRESH_INTERVAL=30

GREEN='\033[0;32m'; CYAN='\033[0;36m'; YELLOW='\033[0;33m'; RED='\033[0;31m'; NC='\033[0m'
info() { echo -e "${GREEN}✓${NC} $*"; }
warn() { echo -e "${YELLOW}!${NC} $*"; }
die()  { echo -e "${RED}✗${NC} $*" >&2; exit 1; }

DRY_RUN=0
UNINSTALL=0
for arg in "$@"; do
  case "$arg" in
    --dry-run)   DRY_RUN=1 ;;
    --uninstall) UNINSTALL=1 ;;
    -h|--help)   sed -n '2,11p' "$0" | sed 's/^# \?//'; exit 0 ;;
    *) die "Unknown option: $arg" ;;
  esac
done

command -v jq >/dev/null 2>&1 || die "jq is required.  Debian/Ubuntu: sudo apt install jq   macOS: brew install jq"

# Timestamped backup of settings.json before any write, so a bad merge is
# always recoverable.
backup_settings() {
  [ -f "$SETTINGS" ] || return 0
  local b="${SETTINGS}.bak.$(date +%Y%m%d%H%M%S)"
  cp "$SETTINGS" "$b"
  info "Backed up settings.json → $(basename "$b")"
}

# ---------- uninstall ----------
if [ "$UNINSTALL" = "1" ]; then
  if [ -f "$SETTINGS" ]; then
    [ "$DRY_RUN" = "1" ] || { backup_settings; tmp=$(mktemp); jq 'del(.statusLine)' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"; }
    info "Removed statusLine from settings.json"
  fi
  [ "$DRY_RUN" = "1" ] || rm -f "$DEST"
  info "Removed $DEST"
  echo -e "${GREEN}Uninstalled.${NC}"
  exit 0
fi

# ---------- obtain the script ----------
# Prefer a sibling file when running from a clone: installing from a checkout
# should install *that* checkout, not silently pull master over the top of the
# local edits you were trying to test.
SRC_LOCAL="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd)/statusline-command.sh"

echo -e "${CYAN}Installing Claude Code status line...${NC}"
mkdir -p "${HOME}/.claude"
STAGED=$(mktemp)
trap 'rm -f "$STAGED"' EXIT

if [ -f "$SRC_LOCAL" ]; then
  cp "$SRC_LOCAL" "$STAGED"
  info "Source: local checkout ($SRC_LOCAL)"
else
  command -v curl >/dev/null 2>&1 || die "curl is required to download the script."
  curl -fsSL "${REPO_RAW}/statusline-command.sh" -o "$STAGED" || die "Download failed."
  info "Source: ${REPO_RAW}"
fi

# Validate before installing — a truncated download or an HTML error page must
# not land on disk as your status line.
head -n1 "$STAGED" | grep -q '^#!' || die "Downloaded file is not a script (truncated or an error page?)."
bash -n "$STAGED" || die "Script failed syntax check; refusing to install."

if [ "$DRY_RUN" = "1" ]; then
  warn "--dry-run: would install to $DEST"
else
  cp "$STAGED" "$DEST"
  chmod +x "$DEST"
  info "Installed: $DEST"
fi

# ---------- configure settings.json ----------
CMD="bash \"\$HOME/.claude/statusline-command.sh\""

if [ ! -f "$SETTINGS" ]; then
  if [ "$DRY_RUN" = "1" ]; then
    warn "--dry-run: would create $SETTINGS"
  else
    jq -n --arg cmd "$CMD" --argjson ri "$REFRESH_INTERVAL" \
      '{statusLine: {type: "command", command: $cmd, refreshInterval: $ri}}' > "$SETTINGS"
    info "Created settings.json with statusLine"
  fi
else
  jq -e . "$SETTINGS" >/dev/null 2>&1 || die "$SETTINGS is not valid JSON — fix it first, then re-run."

  CURRENT=$(jq -r '.statusLine.command // ""' "$SETTINGS")
  if [ "$CURRENT" = "$CMD" ]; then
    info "settings.json already points here (unchanged)"
  else
    # A statusLine pointing somewhere else is someone else's config: say so
    # rather than silently clobbering it (the old installer skipped instead,
    # which left the script installed but never actually running).
    [ -n "$CURRENT" ] && warn "Replacing existing statusLine: $CURRENT"
    if [ "$DRY_RUN" = "1" ]; then
      warn "--dry-run: would set statusLine.command to $CMD"
    else
      backup_settings
      tmp=$(mktemp)
      jq --arg cmd "$CMD" --argjson ri "$REFRESH_INTERVAL" \
        '.statusLine = {type: "command", command: $cmd, refreshInterval: $ri}' \
        "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
      info "Updated statusLine in settings.json"
    fi
  fi
fi

# ---------- show the result ----------
if [ "$DRY_RUN" != "1" ] && [ -x "$DEST" ]; then
  echo ""
  echo "Preview:"
  printf '%s' '{"model":{"display_name":"Sonnet 5"},"effort":{"level":"high"},"cwd":"'"$PWD"'","workspace":{"current_dir":"'"$PWD"'"},"context_window":{"total_input_tokens":58000,"context_window_size":200000},"rate_limits":{"five_hour":{"used_percentage":12,"resets_at":'"$(( $(date +%s) + 9240 ))"'},"seven_day":{"used_percentage":63,"resets_at":'"$(( $(date +%s) + 304200 ))"'}}}' \
    | bash "$DEST" | sed 's/^/  /'
fi

echo ""
echo -e "${GREEN}Done.${NC} The status line appears on your next Claude Code interaction."
command -v timeout >/dev/null 2>&1 || warn "coreutils 'timeout' not found — git calls will run unbounded."

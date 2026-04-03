#!/bin/bash
# Install Oracle standard status line for Claude Code
# Usage: curl -fsSL https://raw.githubusercontent.com/Siwatch-OhYeaH/claude-statusline/master/install.sh | bash

set -euo pipefail

if ! command -v jq &>/dev/null; then
  echo "⚠️  jq is required. Install it first: sudo apt install jq (Linux) or brew install jq (macOS)"
  exit 1
fi

GREEN='\033[0;32m'; CYAN='\033[0;36m'; NC='\033[0m'
info() { echo -e "${GREEN}✓${NC} $*"; }

SCRIPT_URL="https://raw.githubusercontent.com/Siwatch-OhYeaH/claude-statusline/master/statusline-command.sh"
DEST="${HOME}/.claude/statusline-command.sh"
SETTINGS="${HOME}/.claude/settings.json"

mkdir -p "${HOME}/.claude"

# Download status line script
echo -e "${CYAN}Installing Oracle status line...${NC}"
curl -fsSL "$SCRIPT_URL" -o "$DEST"
chmod +x "$DEST"
info "Script installed: $DEST"

# Configure settings.json
if [ -f "$SETTINGS" ]; then
  if ! grep -q 'statusLine' "$SETTINGS" 2>/dev/null; then
    tmp=$(mktemp)
    jq --arg cmd "bash $DEST" '. + {"statusLine": {"type": "command", "command": $cmd}}' "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
    info "Added statusLine to settings.json"
  else
    info "statusLine already in settings.json (skip)"
  fi
else
  cat > "$SETTINGS" <<EOF
{
  "statusLine": { "type": "command", "command": "bash $DEST" }
}
EOF
  info "Created settings.json with statusLine"
fi

echo ""
echo -e "${GREEN}Done! Status line will appear on next Claude Code interaction.${NC}"
echo ""
echo "Example output:"
echo "  [session] 04/02 10:30 • 42%(126k/300k) t:7,234 • myproject master* • opus/low • 5h:23%⏐2h31m 7d:41%⏐4d12h05m"

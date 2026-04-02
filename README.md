# Claude Code Status Line

> Compact, color-coded status line for Claude Code — one command install

```
[my-session] 04/02 10:30 • 42%(126k/300k) t:7,234 • myproject master* • opus/low • 5h:23%⏐2h31m 7d:41%⏐4d12h05m
```

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/Siwatch-OhYeaH/claude-statusline/master/install.sh | bash
```

## Features

- **Context window** — color-coded usage (green <50%, yellow 50-79%, red >=80%)
- **Tokens** — cumulative session total with commas
- **Git branch** — current branch + dirty `*` marker
- **Model** — opus/sonnet/haiku + effort level
- **Rate limits** — 5h/7d usage + countdown to reset (e.g. `5h:23%⏐2h31m`)
- **Tmux session** — session name in light blue (customizable)
- **Auto-compact aware** — adjusts context % for compact threshold

## Customize session color

Default is light blue. To change, add to your `.zshrc`:

```bash
export STATUSLINE_SESSION_COLOR="\033[38;2;255;171;0m"  # amber
```

Use any RGB: `\033[38;2;R;G;Bm`

## Requirements

- `jq` installed
- Claude Code Pro/Max (for rate limits)

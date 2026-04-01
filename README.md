# Claude Code Status Line

> Standard status line for Oracle family — one command install

```
[miipan] 04/02 10:30 • 42%(126k/300k) t:7,234 • myproject master* • opus/low • 5h:23%⏐2h31m 7d:41%⏐4d12h05m
```

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/Siwatch-OhYeaH/claude-statusline/master/install.sh | bash
```

## Features

- **Context window** — color-coded usage (green/yellow/red)
- **Tokens** — cumulative session total with commas
- **Git branch** — current branch + dirty `*` marker
- **Model** — opus/sonnet/haiku + effort level
- **Rate limits** — 5h/7d usage + countdown to reset
- **Tmux session** — Oracle name with character color
- **Auto-compact aware** — adjusts context % for compact threshold

## Oracle Colors

| Oracle | Color |
|--------|-------|
| Miipan | #fdd835 yellow |
| Cardinal | #ef5350 red |
| Davinci | #ffab00 amber |
| Himmel | #42a5f5 blue |
| Lelouch | #7e57c2 purple |
| Oda | #26a69a teal |
| Sibyl | #78909c blue-grey |
| Uemu | #ec407a pink |

## Requirements

- `jq` installed
- Claude Code Pro/Max (for rate limits)

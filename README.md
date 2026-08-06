# Claude Code Status Line

> A compact, colour-coded status line for [Claude Code](https://claude.com/claude-code) — one-command install.

```
my-project | Opus 5 [high] | Ctx ██▓▓ 258k/1M | 5h:12%(⏳1h1m) 7d:63%(📅 3d2h) | PR#1234 ✓
```

Everything on the line is state you can't otherwise see without running a command — how close you are to filling the context window, how close you are to a rate limit, whether the PR on this branch got approved. Segments disappear when they have nothing to say, so the line stays short in a plain directory.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/Siwatch-OhYeaH/claude-statusline/master/install.sh | bash
```

Or from a clone — this installs *your* checkout, so it's the way to test local edits:

```bash
git clone https://github.com/Siwatch-OhYeaH/claude-statusline.git
cd claude-statusline && ./install.sh
```

The installer writes `~/.claude/statusline-command.sh`, points `~/.claude/settings.json` at it, and prints a preview. It backs up `settings.json` before touching it and merges into it with `jq`, so your other settings survive.

```bash
./install.sh --dry-run     # show what would change, write nothing
./install.sh --uninstall   # remove the script, restore settings.json
```

Re-running is safe: if `settings.json` already points here, nothing is written. If it points at a *different* status line, you get a warning naming the command being replaced — not a silent overwrite.

## What the segments mean

| Segment | Example | Notes |
|---|---|---|
| Repo | `my-project` | Repo name from the origin remote (no owner prefix — it's the same across all your own repos, so it costs width without telling you anything); falls back to the repo root's folder name, then the current folder's. Stable no matter how deep you `cd`. |
| Model | `Opus 5 [high]` | Display name + reasoning effort, when the model exposes one. A trailing `(… context)` qualifier is stripped — the context segment already shows the window size. |
| Context | `Ctx ██▓▓ 258k/1M` | Four-segment gauge. Green <30%, yellow 30–59%, orange 60–79%, red ≥80%. Counts read `k` below a million and `M` at or above, so any provider's window formats sensibly. |
| Long-context | token count turns violet | Past 200k tokens the premium pricing tier begins. Signalled by colour rather than a glyph, so it costs no width — and in a hue outside the usage ramp, so a full-but-cheap window and a roomy-but-expensive one never look alike. |
| 5h limit | `5h:12%(⏳1h1m)` | Usage consumed + countdown to reset. Green <50%, yellow 50–74%, red ≥75%. |
| 7d limit | `7d:63%(📅 3d2h)` | Same, in days/hours. Joined to the 5h figure by a space rather than a separator, since the two read as one group. |
| PR | `PR#1234 ✓` | Only while an open PR exists on the branch. `✓` approved · `✗` changes requested · `·` pending · `○` draft. |
| Location | `src/deep (main)` | Path *below* the repo root plus branch. Empty at the root, so the repo name is never printed twice. Linked worktrees show as `worktree:branch`. |

Rate-limit segments require a Claude.ai Pro/Max subscription and appear after the first API response. The PR segment needs an origin remote with an open PR.

## Customise

Override the repo-label colour from your shell rc:

```bash
export STATUSLINE_SESSION_COLOR="\033[38;2;255;171;0m"   # amber
```

Any RGB works: `\033[38;2;R;G;Bm`.

To change the refresh rate, edit `refreshInterval` (milliseconds) in `~/.claude/settings.json`. The default is 30000; the script renders in ~100 ms, so dropping it to `5000` for a livelier countdown is cheap.

## Requirements

- `jq` — `sudo apt install jq` / `brew install jq`
- `bash`, `awk`, `date` (coreutils)
- `timeout` (coreutils) — optional; without it git calls run unbounded

## Notes on reliability

Two things this script deliberately does, both learned the hard way:

- **Every git call is wrapped in `timeout 1s`.** The status line runs on a timer, and an unbounded git call against a stalled filesystem (a dead WSL `/mnt/c` mount, an unresponsive network share) will hang the prompt itself, not just the status line.
- **Install to `~/.claude/`, not a synced folder.** Running the script from OneDrive/Dropbox or a WSL `/mnt/c` path means every refresh crosses that boundary, and the status line vanishes entirely whenever the mount hiccups.

The whole payload is parsed in a single `jq` invocation rather than one process per field — at one render per refresh, ~20 extra process spawns is real overhead.

## Licence

MIT

# freeswarm

Run a swarm of headless coding agents on **free LLMs**, with a live HUD, automatic model
health routing, and a hand-off to a real Claude worker when a free model fails.

freeswarm is a thin orchestration layer on top of two open-source projects:
[Free Claude Code](https://github.com/Alishahryar1/free-claude-code) (FCC) and
[FreeLLMAPI](https://github.com/tashfeenahmed/freellmapi). Claude Code or Codex CLI do the
actual work; freeswarm starts them, watches them, and recovers them.

## Built on

| Project | Role in freeswarm |
|---|---|
| [Free Claude Code](https://github.com/Alishahryar1/free-claude-code) | Local Anthropic-compatible proxy on `127.0.0.1:8082`. Every worker talks to it; it holds `MODEL` / `MODEL_FALLBACKS`, which `fcc-diag --auto` rewrites. |
| [FreeLLMAPI](https://github.com/tashfeenahmed/freellmapi) by [@tashfeenahmed](https://github.com/tashfeenahmed) | Router over dozens of free tiers on `127.0.0.1:3001`, registered in FCC as the custom provider `FreeLLMAPI`. It adds models that need no key, failover across its own providers, and a pool for any extra keys (Groq, Gemini, Mistral, …). `fcc-diag` probes its models and ranks them by real task results, like the direct providers. |

```
worker (Claude Code / Codex CLI)
   └─► FCC :8082 ──► NVIDIA NIM · OpenRouter · Cerebras        (direct providers)
                └──► FreeLLMAPI :3001 ──► Groq · Gemini · OVH · Kilo · …   (free-tier router)
```

```
FCC swarm (free) · 4 running
├─ ◯ svg-capacity · nemotron-ultra · ⚙ 1 · 9s
│  ├ ✓ thinking
│  ├ ✓ reading svgKit.ts
│  └ ▸ waiting for model 4s · nvidia_nim ok
└─ ◯ svg-loop · nemotron-ultra · ⚙ 1 · 9s
   └ ▸ answering 1s · "file:"
```

## What it does

- **`fcc-worker run`**: one headless worker (Claude Code, or Codex CLI with `-e codex`) on
  the free model pool, with `read` or `write` tool access and a hard timeout.
- **`fcc-worker swarm -f tasks.txt`**: a mixed swarm, one task per line:
  `KIND | NAME | DIR | ACCESS | TASK`, where KIND is `free`, `codex` or `claude`. Every line
  is validated before anything starts.
- **Automatic recovery**: a free worker that fails, stalls for 150 s, hits a denied tool or
  fakes tool calls is retried on another free model, then handed to a real Claude worker
  (`-F off` disables this).
- **Load limits**: at most `FCC_MAX_ACTIVE` (default 6) free workers are active at once across
  all providers and sessions, on top of the per-provider slots; the rest show as `queued`.
  Claude workers do not count. A worker that is silent because its provider is backing off
  from 429s is not treated as stalled right away: it gets up to `FCC_BACKOFF_MAX` (default
  300, `0` = off) extra seconds per attempt, noted in its `attempts.log`.
- **Verification check** (`-c CMD`, on `run` and `swarm`): the command runs in the task
  directory after a worker reports success, and only exit 0 counts as done. A failure goes
  through the same retry and Claude hand-off, with the check output passed along; if it
  still fails, the worker ends as `check-failed`. With `swarm`, `read` tasks skip it.
- **`fcc-diag --auto`**: probes every candidate model with a real tool-calling task, ranks
  them as ok, slow, limited or down, and rewrites FCC's `MODEL` and `MODEL_FALLBACKS` so
  healthy models are tried first. Workers round-robin over the healthy set.
- **`fcc-worker review`**: a read-only branch review (the GitGuardex BugHunter role when
  installed) ending in `VERDICT: CLEAN|BLOCKED`.
- **Live views**: `fcc-worker top`, a Claude Code status-line HUD (`claude-fcc-hud`), and
  a tmux popup.
- **Control**: `status`, `result`, `log`, `stop`, `takeover`, `msg`, `retry`, `clean`.
  `fcc-worker help` prints a short cheatsheet.
- **Keys in `fcc-worker top`**: `s` stop, `t` takeover, `r` retry on Claude, `m` message
  (then pick a worker by its number or id prefix; empty cancels), `?` help, `q` quit.

## Install

```bash
uv tool install free-claude-code        # FCC >= 6.19 (needs Python 3.14.10; uv >= 0.13)
systemctl --user enable --now fcc-server   # or run fcc-server however you like
git clone https://github.com/NagyVikt/freeswarm && cd freeswarm
./install.sh                            # links bin/* into ~/.local/bin
```

Put provider keys in `~/.fcc/.env` (for example `NVIDIA_NIM_API_KEY`,
`OPENROUTER_API_KEY`, `CEREBRAS_API_KEY`), then run `fcc-diag --auto`.

### FreeLLMAPI: the extra free pool

```bash
extras/freellmapi/setup.sh          # clone, build, import FCC's keys, systemd user service on :3001
extras/freellmapi/register-fcc.sh   # add it to FCC as a custom provider + re-route
```

`setup.sh` imports the provider keys already in `~/.fcc/.env` (NVIDIA, OpenRouter, Cerebras,
Groq, Mistral). More free keys widen the pool: add them on the dashboard's Keys page
(`http://127.0.0.1:3001`, login in `~/.freellmapi/.env`). FreeLLMAPI also serves several models
that need no key.

`fcc-diag` probes FreeLLMAPI's models like any other model. A model with fewer than 10 real
tasks is capped at a neutral score, so proven direct models stay ahead until it earns its place.
Pinned models (`custom_…/gpt-oss-120b`) go through one upstream and can hit its 429s;
`custom_…/auto` lets FreeLLMAPI fail over across all of them.

### Optional: status line and tmux

- Claude Code status line: point `statusLine.command` at `fcc-statusline`, or pipe your
  existing status line input through `claude-fcc-hud`.
- tmux: `source-file /path/to/freeswarm/extras/tmux/freeswarm.tmux.conf`

### Codex: session HUD

Run `fcc-worker hud --open` inside Codex in tmux. It prints a detached window ID
and name; repeat to find the same window. Select it with `tmux select-window -t @ID`
(substitute the printed ID). Ctrl-C in that window closes the monitor, not the workers.
Outside tmux use `fcc-worker hud --watch`, or just `fcc-worker hud` for one snapshot
(empty when idle). The renderer is shared with Claude Code, not the all-session `top`.
Scope is the first nonempty value of `FCC_SESSION_ID`, `CLAUDE_CODE_SESSION_ID`,
or `CODEX_THREAD_ID`. If none exists, export a unique `FCC_SESSION_ID` before
starting both the monitor and workers.

For free-only batches use `fcc-worker swarm -F off -f tasks.txt`: this rejects
paid `claude` rows before launch and disables automatic paid fallback.
To install the optional Codex skill from this checkout (without replacing an existing skill):

```bash
mkdir -p ~/.agents/skills
ln -sT "$PWD/skills/free-swarm" ~/.agents/skills/free-swarm
```

## Examples

```bash
fcc-worker run -n docs -d ~/proj -a read "Summarise how auth works in src/auth"
fcc-worker run -n fix -d ~/proj-wt -a write -t 600 "Fix the failing test in tests/test_x.py"
# done only when the test really passes
fcc-worker run -n fix -d ~/proj-wt -a write -c "pytest -q tests/test_x.py" "Fix the failing test in tests/test_x.py"

cat > tasks.txt <<'EOF'
free   | footer  | ~/proj-wt | write | Add a report footer component in src/report/Footer.tsx
codex  | lint    | ~/proj-wt | read  | List lint errors under src/ and suggest fixes
claude | hard    | ~/proj-wt | write | @brief-race-condition.md
EOF
fcc-worker swarm -f tasks.txt -w
```

Run writing workers in a git worktree or scratch directory, never in a primary checkout,
and give parallel workers disjoint files. A worker reporting "done" has not proved
anything yet: read its diff and run the tests yourself.

## Layout

| Path | Purpose |
|---|---|
| `bin/fcc-worker` | worker and swarm lifecycle, recovery, review, top |
| `bin/fcc-diag` | model probes and auto-routing (`~/.fcc/diag.json` cache) |
| `bin/fcc-bughunter` | GitGuardex BugHunter prompt and finding validator bridge |
| `bin/fcc-serverstate` | FCC server/admission state snapshot for the HUD |
| `bin/claude-fcc-hud`, `bin/fcc-statusline` | Claude Code status-line HUD |
| `extras/freellmapi/` | FreeLLMAPI setup, systemd unit, FCC registration |
| `extras/tmux/` | tmux popup binding |

## License

MIT

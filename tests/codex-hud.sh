#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export FCC_WORKER_DIR="$(mktemp -d)" FCC_LANG=en CODEX_THREAD_ID=thread-one
trap 'rm -rf -- "$FCC_WORKER_DIR"' EXIT
unset FCC_SESSION_ID CLAUDE_CODE_SESSION_ID
for id in thread-one thread-two; do
  dir="$FCC_WORKER_DIR/$id"
  mkdir "$dir"
  printf 'session=%s\nname=%s\nstarted=%s\n' "$id" "$id" "$(date +%s)" > "$dir/meta"
  echo $$ > "$dir/pid"
done
out=$(FCC_HUD_ALL=1 bin/fcc-worker hud)
[[ "$out" == *thread-one* && "$out" != *thread-two* ]]
out=$(CLAUDE_CODE_SESSION_ID=thread-two bin/fcc-worker hud)
[[ "$out" == *thread-two* && "$out" != *thread-one* ]]
touch "$FCC_WORKER_DIR/thread-one/exit"
[[ -z "$(FCC_HUD_FORCE_ALIVE=1 bin/fcc-worker hud)" ]]
if env -u CODEX_THREAD_ID bin/fcc-worker hud 2>/dev/null; then exit 1; fi
echo "claude | paid | $PWD | read | example" > "$FCC_WORKER_DIR/tasks"
if bin/fcc-worker swarm -F off -f "$FCC_WORKER_DIR/tasks" 2>"$FCC_WORKER_DIR/error"; then exit 1; fi
grep -q 'claude is not allowed' "$FCC_WORKER_DIR/error"
echo 'Session HUD and free-only checks passed'

---
name: free-swarm
description: Run free FCC workers and open their live HUD in Codex. Use for Free Swarm, FCC swarm, or “indítsd a Free Swarm HUD-ot”.
---

Use the installed `fcc-worker` and an active local `fcc-server`. If either is
unavailable, report the missing prerequisite. Never substitute a paid worker.

1. In tmux run `fcc-worker hud --open` from the Codex thread. Report the returned
   window ID and name; do not switch windows or type into another pane.
   Outside tmux use `fcc-worker hud` for snapshots or offer `fcc-worker hud --watch`
   for an interactive terminal. Do not use `top` (it includes other sessions).
   Codex workers and HUD share CODEX_THREAD_ID automatically. If Claude's session
   variable is also inherited, export FCC_SESSION_ID="$CODEX_THREAD_ID" for both.
2. For a HUD-only request stop here. For a swarm split independent tasks. Only send
   content authorized for external providers; exclude secrets and private data.
   Prefer `fcc-worker run -F off -n NAME -d DIR -a Read,Glob,Grep -- 'task'` for reads.
   For batches use `fcc-worker swarm -F off -f FILE` with rows
   `free | NAME | DIR | Read,Glob,Grep | TASK`. Give authorized writes separate
   worktrees and disjoint claimed files. Never use a paid takeover or retry.
3. Keep the returned IDs. Check each with `fcc-worker result ID`, verify the
   actual changes and run repository checks yourself. A blank HUD means no
   running workers, not successful completion. Never stop unrelated workers.

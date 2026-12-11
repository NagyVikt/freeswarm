#!/usr/bin/env bash
# Link freeswarm's commands into ~/.local/bin. A file already there that is not our link
# is moved aside as <name>.bak-<timestamp> first.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")" && pwd)
BIN=${FREESWARM_BIN:-$HOME/.local/bin}
mkdir -p "$BIN"
stamp=$(date +%Y%m%d-%H%M%S)
for f in "$ROOT"/bin/*; do
  name=$(basename "$f"); dest="$BIN/$name"
  chmod +x "$f"
  if [ -e "$dest" ] && [ "$(readlink -f "$dest")" != "$f" ]; then
    mv "$dest" "$dest.bak-$stamp"; echo "backed up $dest"
  fi
  ln -sfn "$f" "$dest"; echo "linked $name"
done
command -v fcc-server >/dev/null || echo "note: FCC not found — uv tool install free-claude-code"
echo "optional: source $ROOT/extras/tmux/freeswarm.tmux.conf from ~/.tmux.conf (prefix + F = live view)"
echo "optional: $ROOT/extras/freellmapi/setup.sh && $ROOT/extras/freellmapi/register-fcc.sh"

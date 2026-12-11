#!/usr/bin/env bash
# Register the local FreeLLMAPI router as an FCC custom provider ("FreeLLMAPI"), then let
# fcc-diag --auto put its tool-capable models into the routing chain. Needs FCC >= 6.19
# (custom providers); older servers accept the request but store nothing.
# Re-running updates the existing entry instead of adding a second one.
set -euo pipefail
python3 - <<'PY'
import json, os, re, sys, urllib.request
data = os.environ.get("FREELLMAPI_DATA", os.path.expanduser("~/.freellmapi"))
m = re.search(r"^FREELLMAPI_KEY=(.*)$", open(os.path.join(data, ".env")).read(), re.M)
if not m:
    sys.exit("no FREELLMAPI_KEY in .env — run setup.sh first")
fcc = os.environ.get("FCC_URL", "http://127.0.0.1:8082")
env = {}
for line in open(os.path.expanduser("~/.fcc/.env")):
    k, sep, v = line.partition("=")
    v = v.strip()
    if sep and not line.startswith("#"):
        if len(v) >= 2 and v[0] == v[-1] == '"':
            v = v[1:-1].replace('\\"', '"').replace("\\\\", "\\")
        elif len(v) >= 2 and v[0] == v[-1] == "'":
            v = v[1:-1]
        env[k.strip()] = v
existing = [d for d in json.loads(env.get("FCC_CUSTOM_PROVIDERS") or "[]")
            if d.get("display_name") == "FreeLLMAPI"]
values = {"display_name": "FreeLLMAPI", "base_url": "http://127.0.0.1:3001/v1",
          "api_format": "openai_chat",
          "model_ids": ["auto", "gpt-oss-120b", "qwen3.6-27b", "llama-3.3-70b",
                        "glm-5.3-flash", "qwen3.5-397b"]}
# A new provider takes its key as {"revision": null, "entries": [...]}; an update keeps the
# saved key (changing it needs the revision the Admin UI holds, so do that in /admin).
if existing:
    mutation = {"action": "update", "provider_id": existing[0]["provider_id"], "values": values}
else:
    values["api_keys"] = {"revision": None, "entries": [{"value": m.group(1).strip()}]}
    mutation = {"action": "create", "values": values}
req = urllib.request.Request(fcc + "/admin/api/config/apply",
                             data=json.dumps({"values": {}, "custom_provider": mutation}).encode(),
                             headers={"Content-Type": "application/json"})
d = json.load(urllib.request.urlopen(req, timeout=20))
print("applied" if d.get("applied") else "FAILED", d.get("errors") or "")
PY
grep -qE 'custom_[0-9a-f]{32}' "$HOME/.fcc/.env" || { echo "FCC did not store it — upgrade: uv tool upgrade free-claude-code"; exit 1; }
"$HOME/.local/bin/fcc-diag" --auto

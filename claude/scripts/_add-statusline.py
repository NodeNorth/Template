#!/usr/bin/env python3
"""Add/update only the `statusLine` key in ~/.claude/settings.json.

Key-scoped and non-destructive: loads the existing settings, sets a single
`statusLine` block pointing at model-indicator.sh, and writes back with 2-space
indent. Every other key (hooks, enabledPlugins, mcpServers, model, effortLevel,
agent, ...) is preserved untouched. A timestamped backup is written first.

Run:  python3 ~/.claude/scripts/_add-statusline.py
Then restart Claude Code (or start a new session) to load the status line.
"""
import json
import shutil
from datetime import datetime
from pathlib import Path

path = Path.home() / ".claude" / "settings.json"

if path.exists():
    with path.open("r", encoding="utf-8") as f:
        data = json.load(f)
    backup = path.with_name(f"settings.json.bak-{datetime.now():%Y%m%d-%H%M%S}")
    shutil.copy2(path, backup)
    print(f"Backup written: {backup}")
else:
    data = {}
    print("No existing settings.json — creating a new one.")

data["statusLine"] = {
    "type": "command",
    "command": "~/.claude/scripts/model-indicator.sh",
    "padding": 1,
}

with path.open("w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
    f.write("\n")

print(f"Updated {path} — statusLine set; all other keys preserved.")
print("Restart Claude Code / start a new session to activate.")

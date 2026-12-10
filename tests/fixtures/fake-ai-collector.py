#!/usr/bin/env python3
"""Stands in for an AI usage collector in tests: prints fixed providers whatever the arguments."""

import json

CLAUDE = "Claude\nSession  42%  ·  2h 10m  ·  ▲ 3 pts\nWeekly   10%  ·  3d 4h"
AG = (
    "Antigravity\nGemini 5h  0%  ·  →  ·  on track  ·  wk 93%↑  ·  ▲56 (resets 4d 8h)\n"
    "Claude/GPT 5h  0%  ·  ↓  ·  ▼100  ·  wk 0%↓  ·  ▼100 (resets now)"
)
print(
    json.dumps(
        {
            "providers": [
                {"id": "claude", "ok": True, "pct": 42, "className": "low", "tooltip": CLAUDE},
                {"id": "antigravity", "ok": True, "pct": 93, "className": "high", "tooltip": AG},
                {"id": "codex", "ok": False, "pct": 0, "className": "error", "tooltip": "token expired"},
            ]
        }
    )
)

#!/usr/bin/env python3
"""Stands in for an AI usage collector in tests: prints one provider whatever the arguments."""

import json

TIP = "Claude\nSession  42%  ·  2h 10m  ·  ▲ 3 pts\nWeekly   10%  ·  3d 4h"
print(json.dumps({"providers": [{"id": "claude", "ok": True, "pct": 42, "className": "low", "tooltip": TIP}]}))

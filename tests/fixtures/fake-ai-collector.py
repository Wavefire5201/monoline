#!/usr/bin/env python3
"""Stands in for an AI usage collector in tests: prints one provider whatever the arguments."""

import json

print(json.dumps({"providers": [{"id": "claude", "ok": True, "pct": 42, "className": "low", "tooltip": ""}]}))

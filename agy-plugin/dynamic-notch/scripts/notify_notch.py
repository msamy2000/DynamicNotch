#!/usr/bin/env python3
import json
import os
import sys
import tempfile
import time
from pathlib import Path

STATE_DIR = Path.home() / "Library" / "Application Support" / "DynamicNotch"
STATE_FILE = STATE_DIR / "agy-state.json"


def build_state(event: str, payload: dict) -> dict:
    now = time.time()
    tool_input = payload.get("tool_input")
    tool_name = (
        payload.get("tool_name")
        or payload.get("tool")
        or (tool_input.get("name") if isinstance(tool_input, dict) else None)
        or ""
    )

    if event == "PreInvocation":
        return {
            "status": "running",
            "tool": "Antigravity",
            "message": "Thinking...",
            "updatedAt": now,
        }
    if event == "PreToolUse":
        if tool_name == "ask_question":
            return {
                "status": "waiting_input",
                "tool": "ask_question",
                "message": "Waiting for your input",
                "updatedAt": now,
            }
        return {
            "status": "running",
            "tool": tool_name or "Tool",
            "message": f"Running {tool_name}" if tool_name else "Running tool",
            "updatedAt": now,
        }
    if event == "PostToolUse":
        return {
            "status": "running",
            "tool": tool_name or "Antigravity",
            "message": "Continuing...",
            "updatedAt": now,
        }
    if event == "Stop":
        return {
            "status": "idle",
            "tool": None,
            "message": "Done",
            "updatedAt": now,
        }

    return {
        "status": "running",
        "tool": tool_name or "Antigravity",
        "message": event or "Active",
        "updatedAt": now,
    }


def write_atomic(target: Path, data: dict) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(dir=str(target.parent), prefix=".agy-state-", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(data, f)
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp_path, target)
    except Exception:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass
        raise


def main() -> int:
    raw = sys.stdin.read().strip()
    payload = {}
    if raw:
        try:
            payload = json.loads(raw)
        except Exception:
            payload = {}

    event = sys.argv[1] if len(sys.argv) > 1 else (payload.get("hook_event_name") or payload.get("event") or "")
    state = build_state(event, payload)
    try:
        write_atomic(STATE_FILE, state)
    except Exception:
        pass

    print("{}")
    return 0


if __name__ == "__main__":
    sys.exit(main())

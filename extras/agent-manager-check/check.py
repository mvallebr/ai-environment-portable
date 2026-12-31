#!/usr/bin/env python3
"""Read-only inventory and reconciliation input for agent-manager workers.

The manager runs this periodically (Tern plugin `agent-manager-check`) or by
hand. It reads `tern-delegate ls --json` and `tern agents --json --all-windows`,
then reports workers whose live state needs the manager: waiting_input,
unprocessed idle turns, fault/delivery errors, exited/legacy workers and parked
workers that still need the user. Healthy working workers are inventory only.
It never reads questions, answers forms, sends to workers or writes repository
state.

Examples:
  check.py --json --dry-run
  check.py --json --manager-pane "$TERN_PANE" --processed-turn repo-1-coder=<turn>
  check.py --json --delegate-json tests/fixtures/delegate.json \
      --agents-json tests/fixtures/agents.json --manager-pane 10

Exit status is 0 for a readable inventory (even with actionable workers), 1
when the live inventory could not be read. `--dry-run` changes nothing; the
helper never mutates workers in any mode.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

SCHEMA = 1
NATIVE_STATES = {"working", "waiting_input", "idle", "exited"}
ACTIONABLE_REASONS = {
    "waiting_input",
    "idle_completion",
    "fault",
    "delivery_error",
    "exited",
    "legacy",
    "queued_idle",
    "unknown",
}
PRIORITY = {
    "waiting_input": 0,
    "fault": 1,
    "delivery_error": 1,
    "exited": 2,
    "legacy": 3,
    "queued_idle": 4,
    "idle_completion": 5,
    "unknown": 6,
}


def normalize_path(value: str | None) -> str:
    if not value:
        return ""
    path = str(value).replace("\\", "/")
    if path == "~":
        path = os.environ.get("HOME", "")
    elif path.startswith("~/"):
        path = (os.environ.get("HOME", "") + path[1:])
    return os.path.realpath(os.path.expanduser(path)).rstrip("/") or "/"


def default_manager_cwd() -> str:
    return normalize_path(os.environ.get("AGENT_MANAGER_CWD")
                          or os.path.join(os.environ.get("HOME", ""), "git", "gestor"))


def short_error(value: Any) -> str:
    return " ".join(str(value or "").split())[:240]


def run_json(argv: list[str], timeout: float) -> tuple[Any | None, str | None]:
    try:
        result = subprocess.run(
            argv,
            capture_output=True,
            text=True,
            timeout=timeout,
            env=os.environ.copy(),
        )
    except FileNotFoundError:
        return None, f"{argv[0]}: not found"
    except subprocess.TimeoutExpired:
        return None, f"{argv[0]}: timed out after {timeout:.0f}s"
    except OSError as exc:
        return None, f"{argv[0]}: {short_error(exc)}"
    if result.returncode != 0:
        detail = short_error(result.stderr or result.stdout)
        return None, f"{argv[0]} exited {result.returncode}" + (f": {detail}" if detail else "")
    try:
        return json.loads(result.stdout), None
    except json.JSONDecodeError as exc:
        return None, f"{argv[0]}: invalid JSON: {exc}"


def read_json_file(path: str) -> tuple[Any | None, str | None]:
    try:
        with open(path, encoding="utf-8") as handle:
            return json.load(handle), None
    except (OSError, json.JSONDecodeError) as exc:
        return None, f"{path}: {short_error(exc)}"


def as_agents(value: Any) -> list[dict[str, Any]]:
    if isinstance(value, list):
        return [row for row in value if isinstance(row, dict)]
    if isinstance(value, dict):
        for key in ("agents", "rows"):
            rows = value.get(key)
            if isinstance(rows, list):
                return [row for row in rows if isinstance(row, dict)]
        # `tern agents --json` is an array; a single row is useful for fixtures.
        if "pane" in value:
            return [value]
    return []


def as_workers(value: Any) -> list[dict[str, Any]]:
    if isinstance(value, dict):
        rows = value.get("workers")
        if isinstance(rows, list):
            return [row for row in rows if isinstance(row, dict)]
    if isinstance(value, list):
        return [row for row in value if isinstance(row, dict)]
    return []


def pane_id(value: Any) -> int | None:
    try:
        pane = int(value)
    except (TypeError, ValueError):
        return None
    return pane if pane > 0 else None


def manager_identity(agent: dict[str, Any] | None) -> str:
    if not agent:
        return ""
    parts = [
        str(agent.get("pane") or ""),
        str(agent.get("pid") or ""),
        str(agent.get("omp_session_file") or ""),
        str(agent.get("session") or ""),
    ]
    return hashlib.sha256("|".join(parts).encode("utf-8")).hexdigest()[:16]


def manager_candidate(
    agents: list[dict[str, Any]],
    *,
    explicit_pane: int | None,
    manager_cwd: str,
    delegate_parent: Any,
) -> tuple[dict[str, Any] | None, list[str]]:
    warnings: list[str] = []
    by_pane = {pane_id(row.get("pane")): row for row in agents}
    if explicit_pane is not None:
        row = by_pane.get(explicit_pane)
        if row is None:
            return None, [f"manager pane {explicit_pane} is not in tern agents --all-windows"]
        return row, warnings

    matches = [row for row in agents
               if normalize_path(str(row.get("cwd") or "")) == manager_cwd]
    if len(matches) > 1:
        focused = [row for row in matches if row.get("focused")]
        if len(focused) == 1:
            matches = focused
            warnings.append("multiple agents match AGENT_MANAGER_CWD; used the focused one")
        else:
            matches = sorted(matches, key=lambda row: (pane_id(row.get("pane")) or 0,))
            warnings.append("multiple agents match AGENT_MANAGER_CWD; used the lowest pane")
    if matches:
        return matches[0], warnings

    parent = pane_id(delegate_parent)
    if parent is not None and parent in by_pane:
        row = by_pane[parent]
        if normalize_path(str(row.get("cwd") or "")) == manager_cwd:
            return row, warnings
        warnings.append("delegate parent pane is not in the manager workspace; ignored")
    return None, warnings


def processed_map(values: list[str] | None) -> dict[str, str]:
    result: dict[str, str] = {}
    for value in values or []:
        if "=" not in value:
            continue
        name, turn = value.split("=", 1)
        name, turn = name.strip(), turn.strip()
        if name and turn:
            result[name] = turn
    return result


def condition_key(manager_token: str, worker: dict[str, Any], native: dict[str, Any] | None) -> str:
    turn_id = str(worker.get("turn_id") or "")
    if not turn_id and native:
        turn_id = str(native.get("turn") or native.get("omp_session_file") or "")
    if not turn_id and native and native.get("last_message"):
        turn_id = "msg:" + hashlib.sha256(str(native.get("last_message")).encode("utf-8")).hexdigest()[:16]
    fault = bool(worker.get("fault") or (native and (native.get("error") or native.get("delivery_error"))))
    payload = "|".join([
        manager_token,
        str(worker.get("name") or ""),
        str(worker.get("pane") or ""),
        str(worker.get("state") or ""),
        str((native or {}).get("state") or ""),
        turn_id,
        "fault" if fault else "",
    ])
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()[:20]


def classify_worker(
    worker: dict[str, Any],
    native: dict[str, Any] | None,
    manager_token: str,
    processed: dict[str, str],
) -> dict[str, Any]:
    name = str(worker.get("name") or "")
    pane = pane_id(worker.get("pane"))
    delegate_state = str(worker.get("state") or "unknown")
    native_state = str((native or {}).get("state") or "")
    native_error = (native or {}).get("error")
    delivery_error = (native or {}).get("delivery_error")
    worker_fault = worker.get("fault")
    legacy = bool(worker.get("legacy")) or delegate_state == "legacy"
    parked = bool(worker.get("parked"))
    queue_len = int(worker.get("queue_len") or 0) if str(worker.get("queue_len") or "0").isdigit() else 0
    turn_id = str(worker.get("turn_id") or "")
    processed_idle = bool(name and turn_id and processed.get(name) == turn_id)

    if native_error or delivery_error:
        effective = "delivery_error" if delivery_error else "fault"
    elif legacy:
        effective = "legacy"
    elif native_state in NATIVE_STATES:
        effective = native_state
    elif delegate_state in NATIVE_STATES:
        effective = delegate_state
    elif delegate_state in {"fault", "faulted"}:
        effective = "fault"
    else:
        effective = delegate_state

    stale_ls = bool(native_state in NATIVE_STATES and delegate_state in NATIVE_STATES
                    and native_state != delegate_state)
    if effective == "waiting_input":
        reason = "waiting_input"
        actionable = True
    elif effective in {"fault", "delivery_error"}:
        reason = "delivery_error" if effective == "delivery_error" else "fault"
        actionable = True
    elif effective == "exited":
        reason = "exited"
        actionable = True
    elif effective == "legacy":
        reason = "legacy"
        actionable = True
    elif effective == "idle":
        if processed_idle:
            reason = "processed_idle"
            actionable = False
        elif queue_len > 0:
            reason = "queued_idle"
            actionable = True
        else:
            reason = "idle_completion"
            actionable = True
    elif effective == "working":
        if worker_fault:
            reason = "fault"
            actionable = True
        elif native_error or delivery_error:
            reason = "fault"
            actionable = True
        else:
            reason = "healthy_working"
            actionable = False
    elif parked:
        reason = "parked_healthy"
        actionable = False
    else:
        reason = "unknown"
        actionable = True

    if parked and effective in {"working", "idle"}:
        actionable = False
        reason = "parked_healthy"
    if parked and effective == "waiting_input":
        actionable = True
        reason = "waiting_input"

    state = worker.get("state") or "unknown"
    title = str(worker.get("title") or "")
    row = {
        "name": name,
        "role": str(worker.get("role") or ""),
        "pane": pane,
        "cwd": str(worker.get("cwd") or ""),
        "title": title,
        "delegate_state": state,
        "native_state": native_state or None,
        "effective_state": effective,
        "stale_ls": stale_ls,
        "parked": parked,
        "readonly": bool(worker.get("readonly")),
        "queue_len": queue_len,
        "turn_id": turn_id or None,
        "processed_idle": processed_idle,
        "actionable": actionable,
        "reason": reason,
        "condition_key": condition_key(manager_token, worker, native),
        "has_fault": bool(worker_fault or native_error or delivery_error),
        "has_delivery_error": bool(delivery_error),
        "priority": PRIORITY.get(reason, 9),
    }
    if stale_ls:
        row["stale_note"] = f"tern-delegate says {delegate_state}; Tern agent state is {native_state}"
    return row


def build_report(
    delegate: Any,
    agents: Any,
    *,
    explicit_pane: int | None,
    manager_cwd: str,
    processed: dict[str, str],
    dry_run: bool,
    warnings: list[str] | None = None,
) -> dict[str, Any]:
    warnings = list(warnings or [])
    agent_rows = as_agents(agents)
    worker_rows = as_workers(delegate)
    parent = delegate.get("parent_pane") if isinstance(delegate, dict) else None
    manager, manager_warnings = manager_candidate(
        agent_rows,
        explicit_pane=explicit_pane,
        manager_cwd=manager_cwd,
        delegate_parent=parent,
    )
    warnings.extend(manager_warnings)
    if manager is None:
        warnings.append(f"no manager agent at {manager_cwd}")
    token = manager_identity(manager)
    manager_pane = pane_id((manager or {}).get("pane"))
    workers: list[dict[str, Any]] = []
    agents_by_pane = {pane_id(row.get("pane")): row for row in agent_rows}
    for worker in worker_rows:
        pane = pane_id(worker.get("pane"))
        if manager is not None and pane == manager_pane:
            continue
        native = agents_by_pane.get(pane) if pane is not None else None
        workers.append(classify_worker(worker, native, token, processed))

    actionable = sorted(
        (row for row in workers if row["actionable"]),
        key=lambda row: (row["priority"], row["name"]),
    )
    counts = {
        "workers": len(workers),
        "actionable": len(actionable),
        "waiting_input": sum(1 for row in workers if row["effective_state"] == "waiting_input"),
        "idle": sum(1 for row in workers if row["effective_state"] == "idle"),
        "working": sum(1 for row in workers if row["effective_state"] == "working"),
        "fault": sum(1 for row in workers if row["effective_state"] in {"fault", "delivery_error"}),
        "exited": sum(1 for row in workers if row["effective_state"] == "exited"),
        "legacy": sum(1 for row in workers if row["effective_state"] == "legacy"),
        "parked": sum(1 for row in workers if row["parked"]),
        "stale_ls": sum(1 for row in workers if row["stale_ls"]),
    }
    if worker_rows and not workers:
        warnings.append("no workers outside the manager pane")
    reminder = ""
    if actionable:
        labels = []
        for row in actionable[:8]:
            label = f"{row['name']} ({row['reason']}"
            if row["stale_ls"]:
                label += "; native state differs from tern-delegate"
            label += ")"
            labels.append(label)
        if len(actionable) > 8:
            labels.append(f"+{len(actionable) - 8} more")
        reminder = (
            "[agent-manager periodic worker check] "
            f"{len(actionable)} need attention: " + ", ".join(labels)
            + ". Run the read-only reconciliation now; do not answer worker questions or mutate workers."
        )
    return {
        "schema": SCHEMA,
        "adapter": "tern",
        "checked_at": datetime.now(timezone.utc).isoformat(),
        "dry_run": dry_run,
        "manager": {
            "pane": manager_pane,
            "cwd": str((manager or {}).get("cwd") or manager_cwd),
            "state": str((manager or {}).get("state") or "missing"),
            "busy": bool((manager or {}).get("busy")),
            "at_prompt": bool((manager or {}).get("at_prompt")),
            "identity": token or None,
        } if manager else None,
        "workers": workers,
        "actionable": actionable,
        "summary": counts,
        "reminder": reminder,
        "warnings": warnings,
        "manager_cwd": manager_cwd,
    }


def human(report: dict[str, Any]) -> str:
    manager = report.get("manager")
    lines = []
    if manager:
        lines.append(
            f"Manager pane {manager['pane']} at {manager['cwd']} is {manager['state']}"
            + (" (busy)" if manager.get("busy") else "")
        )
    else:
        lines.append("No manager pane found.")
    summary = report["summary"]
    lines.append(
        "Workers: {workers} total · {actionable} actionable · {waiting_input} waiting_input · "
        "{idle} idle · {working} working · {fault} fault · {exited} exited · {legacy} legacy · "
        "{parked} parked".format(**summary)
    )
    if report["actionable"]:
        lines.append("Actionable (read-only; do not answer worker questions):")
        for row in report["actionable"]:
            stale = " [native state differs]" if row["stale_ls"] else ""
            pane = f" pane={row['pane']}" if row["pane"] else ""
            lines.append(f"- {row['name']}{pane}: {row['reason']}{stale}")
    else:
        lines.append("No new actionable worker state.")
    for warning in report.get("warnings") or []:
        lines.append(f"warning: {warning}")
    return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--delegate-json", help="read tern-delegate ls JSON from a file")
    parser.add_argument("--agents-json", help="read tern agents JSON from a file")
    parser.add_argument("--manager-pane", type=int, help="manager agent pane (default: $AGENT_MANAGER_PANE or cwd match)")
    parser.add_argument("--manager-cwd", default=default_manager_cwd(),
                        help="manager workspace (default: $AGENT_MANAGER_CWD or $HOME/git/gestor)")
    parser.add_argument("--processed-turn", action="append", default=[],
                        metavar="WORKER=TURN", help="idle turn already processed by the manager")
    parser.add_argument("--timeout", type=float, default=12.0, help="seconds for each tern command")
    parser.add_argument("--dry-run", action="store_true", help="read only; this is the default behavior")
    parser.add_argument("--json", action="store_true", help="print JSON")
    args = parser.parse_args(argv)
    if args.manager_pane is None:
        env_pane = os.environ.get("AGENT_MANAGER_PANE")
        if env_pane and env_pane.isdigit():
            args.manager_pane = int(env_pane)
    manager_cwd = normalize_path(args.manager_cwd)
    warnings: list[str] = []
    errors: list[str] = []

    if args.delegate_json:
        delegate, err = read_json_file(args.delegate_json)
    else:
        delegate, err = run_json(["tern-delegate", "ls", "--json"], args.timeout)
    if err:
        errors.append(err)
        delegate = {"workers": []}
    if args.agents_json:
        agents, err = read_json_file(args.agents_json)
    else:
        agents, err = run_json(["tern", "agents", "--json", "--all-windows"], args.timeout)
    if err:
        errors.append(err)
        agents = []
    if errors:
        warnings.extend(errors)

    report = build_report(
        delegate,
        agents,
        explicit_pane=args.manager_pane,
        manager_cwd=manager_cwd,
        processed=processed_map(args.processed_turn),
        dry_run=args.dry_run,
        warnings=warnings,
    )
    report["ok"] = not errors
    report["errors"] = errors
    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(human(report))
        if errors:
            for error in errors:
                print(f"error: {error}", file=sys.stderr)
    return 0 if not errors else 1


if __name__ == "__main__":
    raise SystemExit(main())

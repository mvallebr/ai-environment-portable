#!/usr/bin/env python3
"""Deterministic tests for the read-only worker inventory helper."""
from __future__ import annotations

import json
import sys
import unittest
from copy import deepcopy
from pathlib import Path

HERE = Path(__file__).resolve().parent
PACKAGE = HERE.parent
sys.path.insert(0, str(PACKAGE))
import check  # noqa: E402


def fixture(name: str):
    return json.loads((HERE / "fixtures" / name).read_text(encoding="utf-8"))


DELEGATE = fixture("delegate.json")
AGENTS = fixture("agents.json")


def report(agents=None, processed=None, manager_cwd="/home/manager", explicit_pane=None):
    return check.build_report(
        DELEGATE,
        AGENTS if agents is None else agents,
        explicit_pane=explicit_pane,
        manager_cwd=check.normalize_path(manager_cwd),
        processed=processed or {},
        dry_run=True,
    )


def by_name(result, name):
    return next(row for row in result["workers"] if row["name"] == name)


class ClassificationTests(unittest.TestCase):
    def setUp(self):
        self.result = report(processed={"proj-4-coder": "turn-processed"})

    def test_manager_is_not_inventory(self):
        self.assertEqual(self.result["manager"]["pane"], 100)
        self.assertEqual(self.result["manager"]["state"], "idle")
        self.assertEqual(self.result["summary"]["workers"], 9)
        self.assertNotIn(100, [row["pane"] for row in self.result["workers"]])

    def test_waiting_input_native_wins_over_stale_ls(self):
        row = by_name(self.result, "proj-1-coder")
        self.assertEqual(row["delegate_state"], "working")
        self.assertEqual(row["native_state"], "waiting_input")
        self.assertEqual(row["effective_state"], "waiting_input")
        self.assertTrue(row["stale_ls"])
        self.assertTrue(row["actionable"])
        self.assertEqual(row["reason"], "waiting_input")
        self.assertIn("tern-delegate says working", row["stale_note"])

    def test_idle_unprocessed_is_actionable(self):
        row = by_name(self.result, "proj-1-reviewer")
        self.assertEqual(row["effective_state"], "idle")
        self.assertTrue(row["actionable"])
        self.assertEqual(row["reason"], "idle_completion")

    def test_idle_processed_is_not_actionable(self):
        row = by_name(self.result, "proj-4-coder")
        result = report(processed={"proj-4-coder": "turn-processed"})
        row = by_name(result, "proj-4-coder")
        self.assertTrue(row["processed_idle"])
        self.assertFalse(row["actionable"])
        self.assertEqual(row["reason"], "processed_idle")

    def test_healthy_working_is_ignored(self):
        row = by_name(self.result, "proj-2-coder")
        self.assertEqual(row["effective_state"], "working")
        self.assertFalse(row["actionable"])
        self.assertEqual(row["reason"], "healthy_working")

    def test_parked_waiting_surfaces_but_parked_working_does_not(self):
        waiting = by_name(self.result, "proj-2-reviewer")
        working = by_name(self.result, "proj-2-coder-2")
        self.assertTrue(waiting["parked"])
        self.assertTrue(waiting["actionable"])
        self.assertTrue(working["parked"])
        self.assertFalse(working["actionable"])
        self.assertEqual(working["reason"], "parked_healthy")

    def test_delivery_error_fault_exit_and_legacy(self):
        delivery = by_name(self.result, "proj-3-coder")
        exited = by_name(self.result, "proj-3-reviewer")
        legacy = by_name(self.result, "legacy-worker")
        self.assertEqual(delivery["effective_state"], "delivery_error")
        self.assertTrue(delivery["has_delivery_error"])
        self.assertTrue(delivery["actionable"])
        self.assertEqual(exited["effective_state"], "exited")
        self.assertTrue(exited["actionable"])
        self.assertEqual(legacy["effective_state"], "legacy")
        self.assertTrue(legacy["actionable"])

    def test_unrelated_agents_are_not_workers(self):
        panes = {row["pane"] for row in self.result["workers"]}
        self.assertNotIn(20, panes)
        self.assertNotIn("unrelated agent", {row["name"] for row in self.result["workers"]})

    def test_summary_counts(self):
        summary = self.result["summary"]
        self.assertEqual(summary["actionable"], 6)
        self.assertEqual(summary["waiting_input"], 2)
        self.assertEqual(summary["idle"], 2)
        self.assertEqual(summary["working"], 2)
        self.assertEqual(summary["fault"], 1)
        self.assertEqual(summary["exited"], 1)
        self.assertEqual(summary["legacy"], 1)
        self.assertEqual(summary["parked"], 2)
        self.assertEqual(summary["stale_ls"], 3)

    def test_private_question_and_detail_are_not_in_output(self):
        rendered = json.dumps(self.result, ensure_ascii=False)
        self.assertNotIn("PRIVATE QUESTION TEXT", rendered)
        self.assertNotIn("PRIVATE PARKED QUESTION", rendered)
        self.assertNotIn("PRIVATE DELIVERY DETAIL", rendered)
        self.assertNotIn("UNRELATED PRIVATE TEXT", rendered)
        self.assertNotIn("PRIVATE", self.result["reminder"])

    def test_reminder_is_compact_and_names_states(self):
        reminder = self.result["reminder"]
        self.assertIn("proj-1-coder (waiting_input", reminder)
        self.assertIn("proj-1-reviewer (idle_completion)", reminder)
        self.assertIn("read-only", reminder)

    def test_condition_key_stable_and_turn_sensitive(self):
        first = by_name(self.result, "proj-1-reviewer")
        second = by_name(report(), "proj-1-reviewer")
        self.assertEqual(first["condition_key"], second["condition_key"])
        changed_agents = deepcopy(AGENTS)
        next(row for row in changed_agents if row["pane"] == 12)["state"] = "working"
        changed = by_name(report(agents=changed_agents), "proj-1-reviewer")
        self.assertNotEqual(first["condition_key"], changed["condition_key"])

    def test_condition_key_changes_with_manager_identity(self):
        first = by_name(self.result, "proj-1-reviewer")
        changed_agents = deepcopy(AGENTS)
        next(row for row in changed_agents if row["pane"] == 100)["pid"] = 9999
        changed = by_name(report(agents=changed_agents), "proj-1-reviewer")
        self.assertNotEqual(first["condition_key"], changed["condition_key"])

    def test_manager_busy_is_reported(self):
        busy_agents = fixture("agents-manager-busy.json")
        result = report(agents=busy_agents)
        self.assertEqual(result["manager"]["state"], "waiting_input")
        self.assertTrue(result["manager"]["busy"])
        self.assertTrue(any(row["reason"] == "waiting_input" for row in result["workers"]))

    def test_manager_missing(self):
        result = report(agents=fixture("agents-no-manager.json"))
        self.assertIsNone(result["manager"])
        self.assertIn("no manager agent", " ".join(result["warnings"]))


class HumanOutputTests(unittest.TestCase):
    def test_human_output_does_not_copy_messages(self):
        text = check.human(report())
        self.assertIn("proj-1-coder", text)
        self.assertNotIn("PRIVATE", text)


if __name__ == "__main__":
    unittest.main()

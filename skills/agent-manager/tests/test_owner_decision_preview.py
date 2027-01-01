#!/usr/bin/env python3
"""Tests for the owner-decision form validator and renderer."""

from __future__ import annotations

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HELPER = ROOT / "skills/agent-manager/scripts/owner-decision-preview.py"
EXAMPLE = ROOT / "skills/agent-manager/examples/owner-decision.spec.json"
DECK_EXAMPLE = ROOT / "skills/agent-manager/examples/worker-question-deck.spec.json"


def load_example() -> dict:
    return json.loads(EXAMPLE.read_text(encoding="utf-8"))


def run_helper(spec: dict, *args: str) -> subprocess.CompletedProcess[str]:
    with tempfile.TemporaryDirectory() as tmp:
        spec_path = Path(tmp) / "spec.json"
        spec_path.write_text(json.dumps(spec, ensure_ascii=False), encoding="utf-8")
        command = [sys.executable, str(HELPER), str(spec_path), *args]
        return subprocess.run(command, text=True, capture_output=True, check=False)


class OwnerDecisionValidatorTests(unittest.TestCase):
    def test_example_spec_passes_check_without_writing(self) -> None:
        result = run_helper(load_example(), "--check", "--json")
        self.assertEqual(result.returncode, 0, result.stderr)
        payload = json.loads(result.stdout)
        self.assertTrue(payload["ok"])
        self.assertEqual(payload["mode"], "form")

    def test_worker_deck_context_is_required(self) -> None:
        spec = json.loads(DECK_EXAMPLE.read_text(encoding="utf-8"))
        result = run_helper(spec, "--check")
        self.assertEqual(result.returncode, 0, result.stderr)
        spec.pop("context", None)
        result = run_helper(spec, "--check")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("deck mode needs non-empty context", result.stderr)

    def test_worker_deck_renders_context_inside_form(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "deck"
            result = run_helper(
                json.loads(DECK_EXAMPLE.read_text(encoding="utf-8")),
                "--out-dir", str(out), "--cwd", tmp,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            deck = (out / "deck.html").read_text(encoding="utf-8")
            self.assertIn(
                "Triagem de findings independentes na aba do worker",
                deck,
            )
            self.assertIn("<booldeck", deck)

    def test_worker_radio_template_keeps_context_inside_form(self) -> None:
        template = (
            ROOT / "skills/agent-manager/templates/worker-question-ask.html"
        ).read_text(encoding="utf-8")
        self.assertIn("<strong>Contexto:</strong>", template)
        self.assertIn("{{context_inside_form}}", template)

    def test_lowercase_portuguese_todo_is_not_a_placeholder(self) -> None:
        spec = load_example()
        spec["chat_context"] = "todo pedido precisa de contexto no formulário."
        result = run_helper(spec, "--check")
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_check_with_out_dir_still_writes_nothing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "must-not-exist"
            result = run_helper(
                load_example(), "--check", "--json", "--out-dir", str(out)
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse(out.exists())

    def test_missing_required_fields_fail_loudly(self) -> None:
        spec = load_example()
        for key in (
            "chat_context", "context", "findings", "risks", "decisions",
            "if_hold", "if_changes", "visual_required",
        ):
            spec.pop(key, None)
        spec["evidence"] = []
        result = run_helper(spec, "--check")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("missing required field", result.stderr)
        self.assertIn("chat_context", result.stderr)
        self.assertIn("evidence is missing branch", result.stderr)

    def test_visual_required_needs_evidence_or_note(self) -> None:
        spec = load_example()
        spec["visual_required"] = True
        spec.pop("visual_evidence_note", None)
        result = run_helper(spec, "--check")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("visual_required needs visual_evidence", result.stderr)

    def test_landing_form_requires_pr_evidence_row(self) -> None:
        spec = load_example()
        spec["evidence"] = [
            row for row in spec["evidence"]
            if str(row.get("label") or "").casefold() != "pr"
        ]
        result = run_helper(spec, "--check")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("evidence is missing pr", result.stderr)

    def test_pr_row_requires_url_or_explicit_no_pr_reason(self) -> None:
        spec = load_example()
        pr_row = next(
            row for row in spec["evidence"]
            if str(row.get("label") or "").casefold() == "pr"
        )
        pr_row["value"] = "pending review"
        result = run_helper(spec, "--check")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("evidence (PR): needs the PR URL", result.stderr)

        pr_row["value"] = "not opened yet"
        result = run_helper(spec, "--check")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("evidence (PR): no PR yet needs an explicit reason", result.stderr)

        pr_row["value"] = "not opened yet — remote rejects the branch"
        result = run_helper(spec, "--check")
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_pr_url_renders_above_preview_outside_evidence_table(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "decision-previews"
            result = run_helper(
                load_example(), "--cwd", tmp, "--out-dir", str(out)
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            form = (out / "form.html").read_text(encoding="utf-8")
            pr_line = form.index(
                "<p><strong>PR:</strong> #124 https://github.com/owner/repo/pull/124"
            )
            preview = form.index("preview.svg")
            table = form.index("Evidência essencial")
            self.assertLess(pr_line, preview)
            self.assertLess(pr_line, table)
            self.assertNotIn("pull/124", form[table:])

    def test_placeholders_fail(self) -> None:
        spec = load_example()
        spec["chat_context"] = "TODO: preencher o contexto antes do ask"
        result = run_helper(spec, "--check")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("placeholder: chat_context", result.stderr)

    def test_visual_evidence_renders_outside_labels_and_cells(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            image = Path(tmp) / "after.svg"
            image.write_text("<svg xmlns=\"http://www.w3.org/2000/svg\"/>", encoding="utf-8")
            spec = load_example()
            spec["visual_required"] = True
            spec.pop("visual_evidence_note", None)
            spec["visual_evidence"] = [
                {"label": "After", "after": str(image), "viewport": "390x844"}
            ]
            out = Path(tmp) / "decision-previews"
            result = run_helper(
                spec, "--cwd", tmp, "--out-dir", str(out), "--theme", "dark"
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            form = (out / "form.html").read_text(encoding="utf-8")
            self.assertIn("After", form)
            self.assertNotRegex(form, r"<label[^>]*>[\s\S]*?<img[\s\S]*?</label>")
            self.assertNotRegex(form, r"<td[^>]*>[\s\S]*?<img[\s\S]*?</td>")

    def test_form_has_required_sections_and_no_fieldset_or_details(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "decision-previews"
            result = run_helper(
                load_example(),
                "--cwd", tmp,
                "--out-dir", str(out),
                "--theme", "dark",
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            form = (out / "form.html").read_text(encoding="utf-8")
            for text in (
                "Autorizar o landing de #123?",
                "Contexto:",
                "#123 adiciona a política de fonte",
                "Checks pass",
                "Evidência essencial",
                "Findings restantes",
                "Riscos/limitações",
                "Decisões já tomadas",
                "Se você segurar",
                "Se pedir mudanças",
                "A decisão é sua",
                "Issue",
            ):
                self.assertIn(text, form)
            self.assertNotIn("<fieldset", form)
            self.assertNotIn("<details", form)
            self.assertNotIn("one_line_context", form)


if __name__ == "__main__":
    unittest.main()

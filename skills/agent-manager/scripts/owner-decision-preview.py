#!/usr/bin/env python3
"""Build a compact ask-form and SVG preview for one owner decision.

The shared owner-decision workflow stays harness-agnostic. This helper is
optional: it turns a small JSON spec into an HTML <form> for a renderer that
supports ask forms, plus a side-by-side SVG preview used by that form. It does
not call ask and does not assume the renderer accepts the markup; verify the
rendered form in the target harness.

Usage:
  owner-decision-preview.py SPEC.json [--out-dir DIR] [--cwd DIR]
                                     [--theme dark|light] [--json] [--check]

  --check validates the spec and writes nothing. A form spec that omits
  mandatory evidence, consequences, findings/risks/decisions or an explicit
  visual declaration fails loudly before a form is generated.

Spec fields (all strings unless noted):
  issue, title, ask, chat_context (full decision context, rendered inside
  the form), context (compact facts/state)
  evidence: [{label, value}, ...]  # required labels: Branch, Head,
                                     # Commits, Diff, Checks, Review, Issue, PR
                                     # PR is the landing decision's PR URL;
                                     # "not opened yet — <reason>" is allowed
                                     # only when no PR can exist yet.
  options: [{value, label, summary, recommended?, screenshot?,
             facts?: {label: value}, effect?, tone?}, ...]
  findings: [{severity, location, note}, ...]    # form mode
  visual_required?: boolean          # true for a rendered change
  visual_evidence?: [{label?, path?, before?, after?, viewport?, theme?,
                      state?, note?}, ...]
  visual_evidence_note?: string      # explicit non-visual/no-surface reason
  risks: [string, ...]
  decisions: [string, ...]
  if_hold, if_changes, execution_note?, notes_instruction?
  mermaid?: "graph LR; ..."
  full_evidence: "issue comment #123 or URL"  # required for a manager ask
  mode?: "form" | "deck"        # default form
  cards?: [{name, question, image?, mermaid?, detail?, facts?}, ...]  # deck
  yes_label?, no_label?: deck side labels (default Sim/Não)
  theme?: "dark" | "light"
  out_dir?: path

The form references the generated preview by an absolute file:// URL, so the
manager can read the HTML with the ask tool without depending on ask's cwd.
Screenshot paths are resolved against --cwd and emitted as file:// URLs.
Remote/data URIs are kept as supplied.
"""

from __future__ import annotations

import argparse
import html
import json
import os
import re
import sys
import textwrap
from pathlib import Path
from typing import Any


PALETTES = {
    "dark": {
        "bg": "#1f2430",
        "card": "#2b3245",
        "text": "#f8f8f2",
        "muted": "#9aa3b5",
        "border": "#444b5e",
        "accent": "#8be9fd",
        "success": "#50fa7b",
        "warning": "#ffb86c",
        "error": "#ff5555",
        "recommended": "#50fa7b",
    },
    "light": {
        "bg": "#f7f8fb",
        "card": "#ffffff",
        "text": "#1f2430",
        "muted": "#5f6b7a",
        "border": "#d8dee9",
        "accent": "#0b6bcb",
        "success": "#1f7a3f",
        "warning": "#9a5b00",
        "error": "#b3261e",
        "recommended": "#1f7a3f",
    },
}


REQUIRED_FORM_TEXT = (
    "issue", "title", "ask", "chat_context", "context",
    "full_evidence", "if_hold", "if_changes",
)
REQUIRED_EVIDENCE = {
    "branch": ("branch", "branch/worktree"),
    "head": ("head", "head sha", "sha"),
    "commits": ("commits", "commit"),
    "diff": ("diff", "diff stat", "diffstat", "diff/files", "files/diff"),
    "checks": ("checks", "check", "verification", "testes"),
    "review": ("review", "review rounds", "review rounds/scores", "reviews"),
    "issue": ("issue", "issue/pr", "issue link", "issue evidence"),
    "pr": ("pr", "pr url", "pull request", "pr link", "pr url/number"),
}
PLACEHOLDER_RE = re.compile(
    r"(<[^>]+>|\bTODO\b|\bTBD\b|\bTODO:|\bTBD:|(?i:\bplaceholder\b))"
)
PR_LABELS = {alias.casefold() for alias in REQUIRED_EVIDENCE["pr"]}
PR_URL_RE = re.compile(r"https?://\S+")
PR_PATH_RE = re.compile(r"/(?:pull|pulls|merge_requests|merge-requests)/\d+")
PR_NOT_OPENED_RE = re.compile(
    r"(?i)(?:not opened yet|not opened|not created yet|n[ãa]o aberta|n[ãa]o criada|sem pr)"
)
PR_REASON_RE = re.compile(r"[—–:;(]\s*\S|\bbecause\b|\bporque\b|\bpq\b")


def pr_evidence_error(value: str) -> str | None:
    """Return why a PR evidence value cannot back a landing decision."""
    raw = " ".join(str(value or "").split())
    url = PR_URL_RE.search(raw)
    if url and PR_PATH_RE.search(url.group(0)):
        return None
    marker = PR_NOT_OPENED_RE.search(raw)
    if marker:
        rest = raw[marker.end():].strip()
        if rest and (PR_REASON_RE.search(rest) or len(rest) >= 20):
            return None
        return (
            "no PR yet needs an explicit reason "
            "(use 'not opened yet — <reason>')"
        )
    return (
        "needs the PR URL (https://<host>/<repo>/pull/<n>) or an explicit "
        "'not opened yet — <reason>'"
    )


def esc(value: Any) -> str:
    return html.escape("" if value is None else str(value), quote=True)


def slug(value: str) -> str:
    cleaned = re.sub(r"[^A-Za-z0-9._-]+", "-", value).strip("-._")
    return cleaned or "decision"


def wrap(value: str, width: int) -> list[str]:
    text = " ".join(str(value or "").split())
    if not text:
        return [""]
    return textwrap.wrap(text, width=width, break_long_words=False, break_on_hyphens=False) or [""]


def asset_uri(value: str, cwd: Path) -> str:
    raw = str(value or "").strip()
    if not raw:
        raise ValueError("empty image path")
    if raw.startswith(("http://", "https://", "data:", "file:")):
        return raw
    path = Path(os.path.expanduser(raw))
    if not path.is_absolute():
        path = cwd / path
    path = path.resolve()
    if not path.is_file():
        raise FileNotFoundError(f"preview image does not exist: {path}")
    if path.stat().st_size > 10 * 1024 * 1024:
        raise ValueError(f"preview image exceeds ask's 10 MiB limit: {path}")
    return path.as_uri()


def text_svg(x: float, y: float, lines: list[str], *, size: int, color: str,
             weight: str = "normal", leading: float | None = None) -> str:
    leading = leading or size + 4
    out = []
    for i, line in enumerate(lines):
        out.append(
            f'<text x="{x:.0f}" y="{y + i * leading:.0f}" font-family="sans-serif" '
            f'font-size="{size}" font-weight="{weight}" fill="{color}">{esc(line)}</text>'
        )
    return "\n".join(out)


def tone_color(tone: str, palette: dict[str, str]) -> str:
    return {
        "success": palette["success"],
        "warning": palette["warning"],
        "error": palette["error"],
        "accent": palette["accent"],
        "muted": palette["muted"],
    }.get(str(tone or "").lower(), palette["accent"])


def build_preview(options: list[dict[str, Any]], title: str, theme: str) -> str:
    palette = PALETTES[theme]
    card_w = 340
    gap = 24
    margin = 18
    header = 38
    card_h = 168
    width = margin * 2 + card_w * len(options) + gap * max(0, len(options) - 1)
    height = header + card_h + margin
    parts = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
        f'viewBox="0 0 {width} {height}" role="img" aria-label="{esc(title)}">',
        f'<rect width="{width}" height="{height}" rx="14" fill="{palette["bg"]}"/>',
        f'<text x="{margin}" y="26" font-family="sans-serif" font-size="14" '
        f'font-weight="bold" fill="{palette["text"]}">{esc(title)}</text>',
    ]
    for index, option in enumerate(options):
        x = margin + index * (card_w + gap)
        y = header
        tone = tone_color(str(option.get("tone") or ""), palette)
        label = " ".join(str(option.get("label") or option.get("value") or "").split())
        summary = " ".join(str(option.get("summary") or "").split())
        parts.append(
            f'<rect x="{x}" y="{y}" width="{card_w}" height="{card_h}" rx="14" '
            f'fill="{palette["card"]}" stroke="{palette["border"]}"/>'
        )
        parts.append(
            f'<rect x="{x}" y="{y}" width="{card_w}" height="5" rx="2.5" fill="{tone}"/>'
        )
        label_lines = wrap(label, 28)[:2]
        parts.append(text_svg(x + 16, y + 28, label_lines, size=16, color=palette["text"], weight="bold", leading=19))
        if option.get("recommended"):
            parts.append(
                f'<rect x="{x + card_w - 112}" y="{y + 12}" width="96" height="17" rx="8" '
                f'fill="{palette["recommended"]}" opacity="0.16" stroke="{palette["recommended"]}"/>'
                f'<text x="{x + card_w - 64}" y="{y + 24}" text-anchor="middle" '
                f'font-family="sans-serif" font-size="9" fill="{palette["recommended"]}">RECOMENDADO</text>'
            )
        cursor = y + 64
        for line in wrap(summary, 40)[:3]:
            parts.append(
                f'<text x="{x + 16}" y="{cursor:.0f}" font-family="sans-serif" '
                f'font-size="12" fill="{palette["muted"]}">{esc(line)}</text>'
            )
            cursor += 16
        parts.append(
            f'<line x1="{x + 16}" y1="{y + card_h - 30}" x2="{x + card_w - 16}" '
            f'y2="{y + card_h - 30}" stroke="{palette["border"]}"/>'
        )
        parts.append(
            f'<rect x="{x + 16}" y="{y + card_h - 18}" width="80" height="4" rx="2" fill="{tone}"/>'
        )
    parts.append("</svg>")
    return "\n".join(parts)


def option_table(options: list[dict[str, Any]]) -> str:
    labels = [str(o.get("label") or o.get("value") or "") for o in options]
    keys: list[str] = []
    for option in options:
        for key in (option.get("facts") or {}):
            if key not in keys:
                keys.append(key)
    if any(o.get("effect") for o in options):
        keys.append("Se aprovar")
    rows = []
    for key in keys:
        cells = []
        for option in options:
            if key == "Se aprovar":
                value = option.get("effect") or "—"
            else:
                value = (option.get("facts") or {}).get(key, "—")
            cells.append(f"<td>{esc(value)}</td>")
        rows.append(f"<tr><td><strong>{esc(key)}</strong></td>{''.join(cells)}</tr>")
    return (
        "<table><tr><th>Fato</th>"
        + "".join(f"<th>{esc(label)}</th>" for label in labels)
        + "</tr>"
        + "".join(rows)
        + "</table>"
    )


def evidence_table(rows: list[dict[str, Any]]) -> str:
    if not rows:
        return ""
    body = "".join(
        f"<tr><td><strong>{esc(row.get('label'))}</strong></td>"
        f"<td>{esc(row.get('value'))}</td></tr>"
        for row in rows
    )
    return f"<table>{body}</table>"


def visual_evidence_block(items: list[dict[str, Any]], note: str, cwd: Path) -> str:
    if not items and not note:
        return ""
    parts: list[str] = []
    if note:
        parts.append(f"<p><strong>Evidência visual:</strong> {esc(note)}</p>")
    for item in items:
        label = str(item.get("label") or "Evidência visual")
        meta = " · ".join(
            str(item[key]) for key in ("viewport", "theme", "state") if item.get(key)
        )
        parts.append(f"<p><strong>{esc(label)}</strong>{(' — ' + esc(meta)) if meta else ''}</p>")
        has_before = item.get("before")
        for key, caption in (
            ("before", "Antes"),
            ("after", "Depois"),
            ("path", "Depois" if has_before else "Evidência"),
        ):
            value = item.get(key)
            if not value:
                continue
            uri = asset_uri(str(value), cwd)
            alt = str(item.get("alt") or f"{label} — {caption}")
            parts.append(f"<p><strong>{esc(caption)}</strong></p>")
            parts.append(f'<p><img src="{esc(uri)}" alt="{esc(alt)}"></p>')
        if item.get("note"):
            parts.append(f"<p>{esc(item['note'])}</p>")
    return "\n".join(parts)


def findings_block(findings: list[dict[str, Any]]) -> str:
    if not findings:
        return "<p><strong>Findings restantes:</strong> nenhum.</p>"
    items = []
    for finding in findings:
        severity = str(finding.get("severity") or "minor")
        location = str(finding.get("location") or "")
        note = str(finding.get("note") or "")
        loc = f" <code>{esc(location)}</code>" if location else ""
        items.append(f"<li><strong>[{esc(severity)}]</strong>{loc} — {esc(note)}</li>")
    return "<p><strong>Findings restantes:</strong></p><ul>" + "".join(items) + "</ul>"


def list_block(title: str, values: list[Any], empty: str = "nenhum") -> str:
    if not values:
        return f"<p><strong>{esc(title)}:</strong> {esc(empty)}.</p>"
    return (
        f"<p><strong>{esc(title)}:</strong></p><ul>"
        + "".join(f"<li>{esc(value)}</li>" for value in values)
        + "</ul>"
    )


def validate_form_spec(spec: dict[str, Any]) -> None:
    errors: list[str] = []

    def text_field(name: str) -> str:
        if name not in spec:
            errors.append(f"missing required field: {name}")
            return ""
        value = spec.get(name)
        if not isinstance(value, str) or not value.strip():
            errors.append(f"required field is empty: {name}")
            return ""
        if PLACEHOLDER_RE.search(value):
            errors.append(f"required field contains a placeholder: {name}")
            return ""
        return value.strip()

    def list_field(name: str, *, nonempty: bool = False) -> list[Any]:
        if name not in spec:
            errors.append(f"missing required field: {name}")
            return []
        value = spec.get(name)
        if not isinstance(value, list):
            errors.append(f"required field must be a list: {name}")
            return []
        if nonempty and not value:
            errors.append(f"required field must not be empty: {name}")
        for index, item in enumerate(value, 1):
            if not isinstance(item, str) or not item.strip() or PLACEHOLDER_RE.search(item):
                errors.append(f"{name}[{index}] is empty or a placeholder")
        return value

    for name in REQUIRED_FORM_TEXT:
        text_field(name)

    full = str(spec.get("full_evidence") or "").strip()
    if full and not re.search(r"(#\d+|https?://)", full):
        errors.append("full_evidence must contain an issue reference or link")

    list_field("areas", nonempty=True)

    rows = spec.get("evidence")
    if not isinstance(rows, list) or not rows:
        errors.append("missing required evidence rows")
        rows = []
    seen_labels: set[str] = set()
    for index, row in enumerate(rows, 1):
        if not isinstance(row, dict):
            errors.append(f"evidence[{index}] must be an object")
            continue
        label = str(row.get("label") or "").strip()
        value = row.get("value")
        if not label:
            errors.append(f"evidence[{index}] needs a label")
        else:
            seen_labels.add(label.casefold())
        if not isinstance(value, str) or not value.strip() or PLACEHOLDER_RE.search(value):
            errors.append(f"evidence[{index}] ({label or '?'}) needs a non-placeholder value")
    for name, aliases in REQUIRED_EVIDENCE.items():
        if not any(alias.casefold() in seen_labels for alias in aliases):
            errors.append(f"evidence is missing {name} (label {aliases[0]})")

    pr_rows = [
        row for row in rows
        if isinstance(row, dict)
        and str(row.get("label") or "").strip().casefold() in PR_LABELS
    ]
    if len(pr_rows) > 1:
        errors.append("evidence has more than one PR row (keep exactly one)")
    for row in pr_rows:
        value = str(row.get("value") or "").strip()
        if value and not PLACEHOLDER_RE.search(value):
            reason = pr_evidence_error(value)
            if reason:
                errors.append(f"evidence (PR): {reason}")

    options = spec.get("options")
    if not isinstance(options, list):
        errors.append("missing required field: options")
        options = []
    if len(options) < 2:
        errors.append("form mode needs at least two options")
    values: list[str] = []
    recommended = 0
    for index, option in enumerate(options, 1):
        if not isinstance(option, dict):
            errors.append(f"options[{index}] must be an object")
            continue
        value = str(option.get("value") or "").strip()
        label = str(option.get("label") or "").strip()
        effect = str(option.get("effect") or "").strip()
        if not value or not label:
            errors.append(f"options[{index}] needs value and label")
        if not effect or PLACEHOLDER_RE.search(effect):
            errors.append(f"options[{index}] needs a concrete effect/consequence")
        if option.get("recommended"):
            recommended += 1
        if value:
            values.append(value)
    if len(values) != len(set(values)):
        errors.append("option values must be unique")
    if recommended > 1:
        errors.append("at most one option may be recommended")

    findings = spec.get("findings")
    if not isinstance(findings, list):
        errors.append("missing required field: findings (use [] when none)")
    else:
        for index, finding in enumerate(findings, 1):
            if not isinstance(finding, dict):
                errors.append(f"findings[{index}] must be an object")
                continue
            severity = str(finding.get("severity") or "").strip()
            location = str(finding.get("location") or "").strip()
            note = str(finding.get("note") or "").strip()
            if severity.casefold() not in {"blocker", "major", "minor", "nit", "none"}:
                errors.append(f"findings[{index}] needs severity blocker|major|minor|nit")
            if not location or not note or PLACEHOLDER_RE.search(location + " " + note):
                errors.append(f"findings[{index}] needs concrete file:line and note")

    for name in ("risks", "decisions"):
        list_field(name)
    for name in ("if_hold", "if_changes"):
        text_field(name)

    if "visual_required" not in spec:
        errors.append("missing required field: visual_required (true or false)")
    elif not isinstance(spec.get("visual_required"), bool):
        errors.append("visual_required must be boolean")
    visual_items = spec.get("visual_evidence")
    visual_note = str(spec.get("visual_evidence_note") or "").strip()
    if spec.get("visual_required") is True:
        if not isinstance(visual_items, list) or not visual_items:
            if not visual_note:
                errors.append("visual_required needs visual_evidence or visual_evidence_note")
        else:
            for index, item in enumerate(visual_items, 1):
                if not isinstance(item, dict):
                    errors.append(f"visual_evidence[{index}] must be an object")
                    continue
                if not any(item.get(key) for key in ("path", "before", "after")):
                    errors.append(f"visual_evidence[{index}] needs path/before/after")

    if errors:
        raise ValueError("invalid owner-decision spec: " + "; ".join(errors))


def validate_deck_spec(spec: dict[str, Any]) -> None:
    cards = spec.get("cards")
    if not isinstance(cards, list) or not cards:
        raise ValueError("deck mode needs at least one card")
    for name in ("context", "ask"):
        value = spec.get(name)
        if not isinstance(value, str) or not value.strip():
            raise ValueError(f"deck mode needs non-empty {name} inside the form")
    if any(not isinstance(card, dict) for card in cards):
        raise ValueError("every card must be an object")
    names = [str(card.get("name") or "").strip() for card in cards]
    if any(not name for name in names) or len(names) != len(set(names)):
        raise ValueError("every card needs a unique non-empty name")


def build_form(spec: dict[str, Any], preview_uri: str, cwd: Path, theme: str) -> str:
    validate_form_spec(spec)
    issue = str(spec.get("issue") or "")
    title = str(spec.get("title") or "Decisão")
    ask = str(spec.get("ask") or "")
    decision_context = str(spec.get("chat_context") or "").strip()
    context = str(spec.get("context") or "")
    options = list(spec.get("options") or [])
    if len(options) < 2:
        raise ValueError("form mode needs at least two options")
    values = [str(o.get("value") or "") for o in options]
    if any(not value for value in values) or len(set(values)) != len(values):
        raise ValueError("every option needs a unique non-empty value")
    recommended = [o for o in options if o.get("recommended")]
    if len(recommended) > 1:
        raise ValueError("at most one option may be recommended")
    notes = str(
        spec.get("notes_instruction")
        or "Use + Add note em cada opção para registrar observações antes de enviar."
    )
    areas = [str(x) for x in (spec.get("areas") or [])]
    evidence_rows = list(spec.get("evidence") or [])
    pr_rows = [
        row for row in evidence_rows
        if str(row.get("label") or "").strip().casefold() in PR_LABELS
    ]
    pr_value = str(pr_rows[0].get("value") or "").strip() if pr_rows else ""
    evidence_rows = [
        row for row in evidence_rows
        if str(row.get("label") or "").strip().casefold() not in PR_LABELS
    ]
    visual_required = bool(spec.get("visual_required"))
    visual_items = list(spec.get("visual_evidence") or [])
    visual_note = str(spec.get("visual_evidence_note") or "")
    if visual_required and not visual_items and not visual_note:
        raise ValueError("visual_required needs visual_evidence or visual_evidence_note")
    visual_block = visual_evidence_block(visual_items, visual_note, cwd)
    findings = list(spec.get("findings") or [])
    risks = [str(x) for x in (spec.get("risks") or [])]
    decisions = [str(x) for x in (spec.get("decisions") or [])]
    if_hold = str(spec.get("if_hold") or "")
    if_changes = str(spec.get("if_changes") or "")
    execution = str(
        spec.get("execution_note")
        or "A decisão é sua; o manager e os workers executam a ação aprovada. "
           "Você não faz push, PR, merge, close ou cleanup."
    )
    full_evidence = str(spec.get("full_evidence") or (f"issue comment {issue}" if issue else ""))
    mermaid = str(spec.get("mermaid") or "")
    screenshot_blocks = []
    for option in options:
        screenshot = option.get("screenshot")
        if screenshot:
            uri = asset_uri(str(screenshot), cwd)
            alt = str(option.get("screenshot_alt") or f"Prévia de {option.get('label') or option.get('value')}")
            screenshot_blocks.append(f"<p><strong>{esc(option.get('label'))}</strong></p>")
            screenshot_blocks.append(f'<p><img src="{esc(uri)}" alt="{esc(alt)}"></p>')
    radios = "".join(
        f'<p><label><input type="radio" name="decision" value="{esc(o.get("value"))}"'
        f'{" checked" if o.get("recommended") else ""}> '
        f"<strong>{esc(o.get('label'))}</strong></label></p>"
        for o in options
    )
    parts = [
        "<form>",
        f"<h1>{esc(title)}</h1>",
        f"<p><strong>{esc(ask)}</strong></p>" if ask else "",
        f"<p><strong>Contexto:</strong> {esc(decision_context)}</p>" if decision_context else "",
        f"<p><strong>Fatos atuais:</strong> {esc(context)}</p>" if context else "",
        f"<p><strong>PR:</strong> {esc(pr_value)}</p>" if pr_value else "",
        "<!-- The composite SVG is a preview; the actual visual evidence below is required for a rendered change. -->",
        f'<p><img src="{esc(preview_uri)}" alt="Comparação visual das opções"></p>',
        *screenshot_blocks,
        visual_block,
        option_table(options),
        "<p><strong>Escolha uma opção:</strong></p>",
        radios,
        f"<p>{esc(notes)}</p>",
        f"<p><strong>Se você segurar:</strong> {esc(if_hold)}</p>" if if_hold else "",
        f"<p><strong>Se pedir mudanças:</strong> {esc(if_changes)}</p>" if if_changes else "",
        list_block("O que mudou", areas),
        "<p><strong>Evidência essencial:</strong></p>",
        evidence_table(evidence_rows),
        findings_block(findings),
        list_block("Riscos/limitações", risks),
        list_block("Decisões já tomadas", decisions),
        f"<p>{esc(full_evidence)}</p>" if full_evidence else "",
        # Mermaid reads the pre's text; escaping > breaks arrows like -->.
        f'<pre class="mermaid">{mermaid}</pre>' if mermaid else "",
        f"<p><strong>{esc(execution)}</strong></p>",
        "</form>",
    ]
    return "\n".join(part for part in parts if part)


def build_deck(spec: dict[str, Any], cwd: Path) -> str:
    validate_deck_spec(spec)
    cards = list(spec.get("cards") or [])
    if not cards:
        raise ValueError("deck mode needs at least one card")
    names = [str(card.get("name") or "") for card in cards]
    if any(not name for name in names) or len(set(names)) != len(names):
        raise ValueError("every card needs a unique non-empty name")
    title = str(spec.get("title") or "Triagem")
    context = str(spec.get("context") or "")
    ask = str(spec.get("ask") or "")
    yes_label = str(spec.get("yes_label") or "Sim")
    no_label = str(spec.get("no_label") or "Não")
    notes = str(spec.get("notes_instruction") or "Use ✎ (ou ↑) em cada card para registrar uma nota.")
    card_html = []
    for card in cards:
        content = [f"<p>{esc(card.get('question') or card.get('name'))}</p>"]
        image = card.get("image")
        if image:
            uri = asset_uri(str(image), cwd)
            content.append(
                f'<p><img src="{esc(uri)}" alt="{esc(card.get("alt") or card.get("question") or "Prévia")}"></p>'
            )
        if card.get("mermaid"):
            # Mermaid reads the pre's text; escaping > breaks arrows like -->.
            content.append(f'<pre class="mermaid">{card.get("mermaid")}</pre>')
        facts = card.get("facts") or {}
        fact_text = " · ".join(f"{k}: {v}" for k, v in facts.items())
        detail = " · ".join(part for part in (fact_text, str(card.get("detail") or "")) if part)
        if detail:
            # Tern deck cards render detail paragraphs, but not tables.
            content.append(f"<p>{esc(detail)}</p>")
        card_html.append(f'<card name="{esc(card.get("name"))}">{"".join(content)}</card>')
    parts = [
        "<form>",
        f"<h1>{esc(title)}</h1>",
        f"<p><strong>{esc(ask)}</strong></p>" if ask else "",
        f"<p>{esc(context)}</p>" if context else "",
        f"<p>{esc(notes)}</p>",
        f'<booldeck yes="{esc(yes_label)}" no="{esc(no_label)}">{"".join(card_html)}</booldeck>',
        "</form>",
    ]
    return "\n".join(parts)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("spec", help="JSON spec path")
    parser.add_argument("--out-dir", help="output directory (default: <cwd>/decision-previews/<issue>)")
    parser.add_argument("--cwd", default=os.getcwd(), help="base for relative preview paths")
    parser.add_argument("--theme", choices=sorted(PALETTES), help="preview theme")
    parser.add_argument("--mode", choices=("form", "deck"), help="override spec mode")
    parser.add_argument("--json", action="store_true", help="print a JSON result")
    parser.add_argument(
        "--check",
        action="store_true",
        help="validate the spec only; write no form, preview or output directory",
    )
    args = parser.parse_args()
    cwd = Path(args.cwd).resolve()
    spec = json.loads(Path(args.spec).read_text(encoding="utf-8"))
    if not isinstance(spec, dict):
        raise SystemExit("spec must be a JSON object")
    mode = args.mode or str(spec.get("mode") or "form")
    theme = args.theme or str(spec.get("theme") or "dark")
    if theme not in PALETTES:
        raise SystemExit(f"unknown theme: {theme}")
    if args.check:
        if mode == "form":
            validate_form_spec(spec)
        else:
            validate_deck_spec(spec)
        result = {"ok": True, "mode": mode, "validated": str(Path(args.spec).resolve())}
        if args.json:
            print(json.dumps(result, ensure_ascii=False))
        else:
            print(f"spec valid: {result['validated']}")
        return 0
    if args.out_dir:
        out_dir = Path(os.path.expanduser(args.out_dir))
    elif spec.get("out_dir"):
        out_dir = Path(os.path.expanduser(str(spec["out_dir"])))
    else:
        out_dir = cwd / "decision-previews" / slug(str(spec.get("issue") or "decision"))
    if not out_dir.is_absolute():
        out_dir = cwd / out_dir
    out_dir.mkdir(parents=True, exist_ok=True)
    if mode == "form":
        options = list(spec.get("options") or [])
        preview = build_preview(options, "Comparação visual", theme)
        preview_path = out_dir / "preview.svg"
        preview_path.write_text(preview, encoding="utf-8")
        form = build_form(spec, preview_path.resolve().as_uri(), cwd, theme)
        html_path = out_dir / "form.html"
        html_path.write_text(form, encoding="utf-8")
        result = {"ok": True, "mode": mode, "form": str(html_path), "preview": str(preview_path)}
    else:
        deck = build_deck(spec, cwd)
        html_path = out_dir / "deck.html"
        html_path.write_text(deck, encoding="utf-8")
        result = {"ok": True, "mode": mode, "form": str(html_path)}
    if args.json:
        print(json.dumps(result, ensure_ascii=False))
    else:
        print(f"{mode}: {result['form']}")
        if result.get("preview"):
            print(f"preview: {result['preview']}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (OSError, ValueError, KeyError, TypeError, json.JSONDecodeError) as error:
        print(f"owner-decision-preview: {error}", file=sys.stderr)
        raise SystemExit(1)

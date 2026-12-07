#!/usr/bin/env python3
"""Autonomous Gemini Vision Mobile Agent Tester for Koto Live (Android Emulator & Real ADB Devices).

Inspired by pierridotite/mobile-agent-testers, powered by your existing Vertex AI / Gemini API key
with zero external Python dependencies (stdlib only).
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

PACKAGE_ID = "dev.sudip.koto_live"
MAIN_ACTIVITY = f"{PACKAGE_ID}/.MainActivity"

PERSONAS: dict[str, dict[str, str]] = {
    "compact_light": {
        "name": "New User (Light Mode)",
        "goal": "Explore Studio, tap Listen, check Recordings tab, open Settings and inspect API Key & Model sheets.",
        "night_mode": "no",
        "font_scale": "1.0",
    },
    "compact_dark": {
        "name": "Night User (Dark Mode)",
        "goal": "Verify dark theme contrast across Studio, Recordings, and Settings screens with zero unreadable text.",
        "night_mode": "yes",
        "font_scale": "1.0",
    },
    "large_font_a11y": {
        "name": "Accessibility User (1.4x Large Font)",
        "goal": "Check every tab and modal at 140% font scale for clipped labels, RenderFlex overflows, or unreachable buttons.",
        "night_mode": "no",
        "font_scale": "1.4",
    },
    "android_tablet": {
        "name": "Android Tablet User (Expanded Layout)",
        "goal": "Verify tablet studio toolbar, slide-over Saved Sessions drawer, Settings dialog, and bottom transport bar.",
        "night_mode": "no",
        "font_scale": "1.0",
    },
}


def run_adb(adb: str, serial: str | None, args: list[str], *, capture_bytes: bool = False) -> bytes | str:
    cmd = [adb]
    if serial:
        cmd.extend(["-s", serial])
    cmd.extend(args)
    proc = subprocess.run(cmd, capture_output=True, check=False)
    if capture_bytes:
        return proc.stdout
    return proc.stdout.decode("utf-8", errors="replace")


def call_gemini_vision(api_key: str, model: str, prompt: str, png_bytes: bytes) -> dict:
    key = api_key.strip()
    use_vertex = key.startswith("AQ.")
    enc_model = urllib.parse.quote(model, safe="")
    enc_key = urllib.parse.quote(key, safe="")
    if use_vertex:
        url = f"https://aiplatform.googleapis.com/v1/publishers/google/models/{enc_model}:generateContent?key={enc_key}"
    else:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{enc_model}:generateContent?key={enc_key}"

    payload = {
        "contents": [
            {
                "role": "user",
                "parts": [
                    {"text": prompt},
                    {
                        "inlineData": {
                            "mimeType": "image/png",
                            "data": base64.b64encode(png_bytes).decode("ascii"),
                        }
                    },
                ],
            }
        ],
        "generationConfig": {"temperature": 0.1},
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=45) as resp:
        body = json.loads(resp.read().decode("utf-8"))

    text = ""
    for cand in body.get("candidates", []):
        for part in cand.get("content", {}).get("parts", []):
            if "text" in part:
                text += part["text"]
    cleaned = re.sub(r"^```(?:json)?\s*|\s*```$", "", text.strip())
    match = re.search(r"\{[\s\S]*\}", cleaned)
    if not match:
        return {"screen": "unknown", "issues": [], "action": {"type": "done"}, "note": cleaned[:200]}
    return json.loads(match.group(0))


def get_screen_size(adb: str, serial: str | None) -> tuple[int, int]:
    out = str(run_adb(adb, serial, ["shell", "wm", "size"]))
    m = re.search(r"(\d+)x(\d+)", out)
    if m:
        return int(m.group(1)), int(m.group(2))
    return 1080, 2400


def configure_persona(adb: str, serial: str | None, persona: dict[str, str]) -> None:
    run_adb(adb, serial, ["shell", "cmd", "uimode", "night", persona["night_mode"]])
    run_adb(adb, serial, ["shell", "settings", "put", "system", "font_scale", persona["font_scale"]])
    run_adb(adb, serial, ["shell", "pm", "grant", PACKAGE_ID, "android.permission.RECORD_AUDIO"])
    time.sleep(1.0)


def collect_crash_lines(adb: str, serial: str | None) -> list[str]:
    log = str(run_adb(adb, serial, ["logcat", "-d"]))
    bad: list[str] = []
    for line in log.splitlines():
        if any(k in line for k in ("FATAL EXCEPTION", "Another exception was thrown", "Unsupported operation:", "RenderFlex overflowed")):
            bad.append(line.strip())
    return bad


def main() -> int:
    parser = argparse.ArgumentParser(description="Gemini Vision Mobile Agent Tester")
    parser.add_argument("--persona", default="compact_light", choices=list(PERSONAS.keys()))
    parser.add_argument("--steps", type=int, default=6)
    parser.add_argument("--out-dir", default="mobile_tester_output")
    parser.add_argument("--serial", default=None)
    parser.add_argument("--adb", default="adb")
    parser.add_argument("--model", default="gemini-3.5-flash-lite")
    args = parser.parse_args()

    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    persona = PERSONAS[args.persona]
    out_dir = Path(args.out_dir) / args.persona
    out_dir.mkdir(parents=True, exist_ok=True)

    width, height = get_screen_size(args.adb, args.serial)
    configure_persona(args.adb, args.serial, persona)

    run_adb(args.adb, args.serial, ["logcat", "-c"])
    run_adb(args.adb, args.serial, ["shell", "am", "force-stop", PACKAGE_ID])
    time.sleep(0.5)
    run_adb(args.adb, args.serial, ["shell", "am", "start", "-n", MAIN_ACTIVITY])
    time.sleep(3.0)

    history: list[str] = []
    all_issues: list[dict[str, str]] = []

    for step in range(1, args.steps + 1):
        png_bytes = run_adb(args.adb, args.serial, ["exec-out", "screencap", "-p"], capture_bytes=True)
        assert isinstance(png_bytes, bytes)
        img_path = out_dir / f"step_{step:02d}.png"
        img_path.write_bytes(png_bytes)

        if not api_key:
            # Deterministic smoke-walk fallback when no API key is configured
            history.append(f"Step {step}: Captured {img_path.name} (smoke mode, no GEMINI_API_KEY)")
            if step == 1:
                run_adb(args.adb, args.serial, ["shell", "input", "tap", str(width // 2), str(int(height * 0.94))])
            elif step == 2:
                run_adb(args.adb, args.serial, ["shell", "input", "tap", str(int(width * 0.83)), str(int(height * 0.94))])
            elif step == 3:
                run_adb(args.adb, args.serial, ["shell", "input", "tap", str(int(width * 0.17)), str(int(height * 0.94))])
            time.sleep(1.5)
            continue

        prompt = (
            f"You are an adversarial mobile QA tester acting as: {persona['name']}.\n"
            f"Goal: {persona['goal']}\n"
            f"Screen resolution: {width}x{height} pixels. Step {step} of {args.steps}.\n"
            f"Previous actions: {history[-4:]}\n"
            "Inspect the attached Android screenshot carefully for ANY visual/UX bugs:\n"
            "- RenderFlex yellow/black overflow stripes, clipped/truncated text, overlapping buttons\n"
            "- Unreadable low-contrast text, webpage-like clutter, broken modals\n"
            "Then choose ONE next action to continue exploring untested tabs/buttons.\n"
            "Return ONLY valid JSON:\n"
            '{"screen": "Studio|Recordings|Settings|Modal", '
            '"issues": [{"severity": "HIGH|MEDIUM|LOW", "summary": "..."}], '
            '"action": {"type": "tap|back|done", "x": 540, "y": 1200, "reason": "..."}}'
        )
        try:
            verdict = call_gemini_vision(api_key, args.model, prompt, png_bytes)
        except Exception as exc:
            history.append(f"Step {step}: Gemini Vision call failed: {exc}")
            break

        screen = str(verdict.get("screen", "unknown"))
        for iss in verdict.get("issues", []):
            if isinstance(iss, dict) and iss.get("summary"):
                all_issues.append(
                    {
                        "step": f"step_{step:02d}.png",
                        "screen": screen,
                        "severity": str(iss.get("severity", "MEDIUM")),
                        "summary": str(iss.get("summary")),
                    }
                )

        action = verdict.get("action") or {}
        act_type = str(action.get("type", "done"))
        reason = str(action.get("reason", ""))
        history.append(f"Step {step} [{screen}]: {act_type} ({reason})")

        if act_type == "tap":
            tx = max(0, min(width - 1, int(action.get("x", width // 2))))
            ty = max(0, min(height - 1, int(action.get("y", height // 2))))
            run_adb(args.adb, args.serial, ["shell", "input", "tap", str(tx), str(ty)])
            time.sleep(1.8)
        elif act_type == "back":
            run_adb(args.adb, args.serial, ["shell", "input", "keyevent", "4"])
            time.sleep(1.2)
        else:
            break

    crash_lines = collect_crash_lines(args.adb, args.serial)
    (out_dir / "logcat_errors.txt").write_text("\n".join(crash_lines), encoding="utf-8")

    # Reset accessibility overrides cleanly
    run_adb(args.adb, args.serial, ["shell", "settings", "put", "system", "font_scale", "1.0"])
    run_adb(args.adb, args.serial, ["shell", "cmd", "uimode", "night", "no"])

    report_lines = [
        f"# Mobile Agent Tester Report: {persona['name']} (`{args.persona}`)",
        "",
        f"- **Mode**: {'Gemini Vision AI Agent (' + args.model + ')' if api_key else 'Deterministic Smoke Walk (add GEMINI_API_KEY secret for AI vision analysis)'}",
        f"- **Runtime Crash / Exception Lines**: `{len(crash_lines)}`",
        f"- **Visual / UX Issues Reported**: `{len(all_issues)}`",
        "",
        "## Action Trace",
        *[f"- {h}" for h in history],
        "",
        "## Visual & UX Findings",
    ]
    if all_issues:
        for iss in all_issues:
            report_lines.append(
                f"- **[{iss['severity']}]** `{iss['step']}` ({iss['screen']}): {iss['summary']}"
            )
    else:
        report_lines.append("- None reported.")

    if crash_lines:
        report_lines.extend(["", "## Runtime Exceptions (logcat)", "```text", *crash_lines[:20], "```"])

    report_md = "\n".join(report_lines) + "\n"
    (out_dir / "AI_TESTER_REPORT.md").write_text(report_md, encoding="utf-8")
    print(report_md)

    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as fh:
            fh.write(report_md + "\n---\n")

    return 1 if crash_lines else 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Gemini Vision iOS Simulator Tester for Koto Live (iPhone & iPad on macOS GitHub Actions)."""

from __future__ import annotations

import argparse
import base64
import json
import os
import re
import subprocess
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

BUNDLE_ID = "dev.sudip.kotoLive"


def run_cmd(cmd: list[str]) -> tuple[int, str]:
    proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
    return proc.returncode, (proc.stdout + "\n" + proc.stderr).strip()


def find_simulator_udid(device_prefix: str) -> str | None:
    rc, out = run_cmd(["xcrun", "simctl", "list", "devices", "available", "-j"])
    if rc != 0:
        return None
    data = json.loads(out)
    for runtime, devices in sorted(data.get("devices", {}).items(), reverse=True):
        if "iOS" not in runtime:
            continue
        for dev in devices:
            if dev.get("isAvailable") and device_prefix.lower() in dev.get("name", "").lower():
                return str(dev["udid"])
    return None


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
        return {"issues": [], "summary": cleaned[:200]}
    return json.loads(match.group(0))


def main() -> int:
    parser = argparse.ArgumentParser(description="Gemini Vision iOS Simulator Tester")
    parser.add_argument("--app-path", default="build/ios/iphonesimulator/Runner.app")
    parser.add_argument("--device", default="iPhone")
    parser.add_argument("--appearance", default="light", choices=["light", "dark"])
    parser.add_argument("--out-dir", default="ios_tester_output")
    parser.add_argument("--model", default="gemini-3.5-flash-lite")
    args = parser.parse_args()

    udid = find_simulator_udid(args.device)
    if not udid:
        print(f"No available iOS Simulator matching '{args.device}' found.")
        return 1

    label = f"{args.device.lower().replace(' ', '_')}_{args.appearance}"
    out_dir = Path(args.out_dir) / label
    out_dir.mkdir(parents=True, exist_ok=True)

    run_cmd(["xcrun", "simctl", "boot", udid])
    run_cmd(["xcrun", "simctl", "bootstatus", udid, "-b"])
    run_cmd(["xcrun", "simctl", "ui", udid, "appearance", args.appearance])
    run_cmd(["xcrun", "simctl", "privacy", udid, "grant", "microphone", BUNDLE_ID])

    rc_install, install_out = run_cmd(["xcrun", "simctl", "install", udid, args.app_path])
    if rc_install != 0:
        print("Install failed:", install_out)
        return 1

    rc_launch, launch_out = run_cmd(["xcrun", "simctl", "launch", udid, BUNDLE_ID])
    if rc_launch != 0:
        print("Launch failed:", launch_out)
        return 1

    time.sleep(5.0)
    shot_path = out_dir / "launch_screen.png"
    run_cmd(["xcrun", "simctl", "io", udid, "screenshot", str(shot_path)])
    run_cmd(["xcrun", "simctl", "shutdown", udid])

    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    issues: list[dict[str, str]] = []
    summary_note = "Captured launch screenshot (no GEMINI_API_KEY set)."

    if api_key and shot_path.exists():
        prompt = (
            f"You are an iOS QA engineer inspecting Koto Live on {args.device} ({args.appearance} mode).\n"
            "Check this real iOS Simulator screenshot for RenderFlex overflows, safe-area/notch overlap, "
            "clipped text, contrast issues, or crash screens.\n"
            'Return ONLY JSON: {"summary": "...", "issues": [{"severity": "HIGH|MEDIUM|LOW", "summary": "..."}]}'
        )
        try:
            verdict = call_gemini_vision(api_key, args.model, prompt, shot_path.read_bytes())
            summary_note = str(verdict.get("summary", "Inspected launch screen."))
            issues = [i for i in verdict.get("issues", []) if isinstance(i, dict) and i.get("summary")]
        except Exception as exc:
            summary_note = f"Gemini Vision call failed: {exc}"

    lines = [
        f"# iOS Simulator AI Tester Report: {args.device} ({args.appearance})",
        "",
        f"- **Bundle**: `{BUNDLE_ID}`",
        f"- **Summary**: {summary_note}",
        f"- **Visual Issues**: `{len(issues)}`",
    ]
    for iss in issues:
        lines.append(f"- **[{iss.get('severity', 'MEDIUM')}]**: {iss.get('summary')}")
    report_md = "\n".join(lines) + "\n"
    (out_dir / "AI_IOS_TESTER_REPORT.md").write_text(report_md, encoding="utf-8")
    print(report_md)

    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as fh:
            fh.write(report_md + "\n---\n")

    return 0


if __name__ == "__main__":
    sys.exit(main())

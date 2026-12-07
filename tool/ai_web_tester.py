#!/usr/bin/env python3
"""Autonomous Gemini Vision Web/PWA Tester for Koto Live (iPhone Web, iPad Web, Desktop Web)."""

from __future__ import annotations

import argparse
import base64
import functools
import http.server
import json
import os
import re
import sys
import threading
import time
import urllib.parse
import urllib.request
from pathlib import Path

from playwright.sync_api import sync_playwright

VIEWPORTS: dict[str, dict[str, object]] = {
    "iphone_web": {"name": "iPhone PWA (390x844)", "width": 390, "height": 844, "mobile": True},
    "ipad_web": {"name": "iPad Tablet Web (820x1180)", "width": 820, "height": 1180, "mobile": True},
    "desktop_web": {"name": "Desktop Browser (1280x800)", "width": 1280, "height": 800, "mobile": False},
}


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
        return {"screen": "Web", "issues": [], "action": {"type": "done"}}
    return json.loads(match.group(0))


def start_static_server(web_dir: Path, port: int) -> http.server.ThreadingHTTPServer:
    handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(web_dir))
    server = http.server.ThreadingHTTPServer(("127.0.0.1", port), handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    return server


def main() -> int:
    parser = argparse.ArgumentParser(description="Gemini Vision Web/PWA Agent Tester")
    parser.add_argument("--web-dir", default="build/web")
    parser.add_argument("--out-dir", default="web_tester_output")
    parser.add_argument("--steps", type=int, default=4)
    parser.add_argument("--model", default="gemini-3.5-flash-lite")
    parser.add_argument("--port", type=int, default=8787)
    args = parser.parse_args()

    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    out_root = Path(args.out_dir)
    out_root.mkdir(parents=True, exist_ok=True)
    server = start_static_server(Path(args.web_dir), args.port)
    url = f"http://127.0.0.1:{args.port}/"

    report_sections: list[str] = ["# All-Viewport Web / PWA AI Tester Report", ""]
    total_page_errors = 0

    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(headless=True)
            for vp_key, vp in VIEWPORTS.items():
                vp_dir = out_root / vp_key
                vp_dir.mkdir(parents=True, exist_ok=True)
                w, h = int(vp["width"]), int(vp["height"])
                context = browser.new_context(
                    viewport={"width": w, "height": h},
                    is_mobile=bool(vp["mobile"]),
                )
                page = context.new_page()
                console_errors: list[str] = []
                page.on("pageerror", lambda err: console_errors.append(f"PAGEERROR: {err}"))
                page.on(
                    "console",
                    lambda msg: console_errors.append(f"CONSOLE_ERROR: {msg.text}")
                    if msg.type == "error"
                    else None,
                )

                page.goto(url, wait_until="networkidle", timeout=45000)
                time.sleep(3.0)  # Allow Flutter Web canvas/skwasm first paint

                issues: list[dict[str, str]] = []
                trace: list[str] = []

                for step in range(1, args.steps + 1):
                    img_path = vp_dir / f"step_{step:02d}.png"
                    png_bytes = page.screenshot(path=str(img_path))

                    if not api_key:
                        trace.append(f"Step {step}: Captured {img_path.name} (smoke mode)")
                        if vp["mobile"] and w < 600:
                            # Click bottom NavigationBar tabs on mobile width
                            tx = [int(w * 0.50), int(w * 0.83), int(w * 0.17)][(step - 1) % 3]
                            page.mouse.click(tx, int(h * 0.96))
                        else:
                            # Click Settings / History icons on desktop/tablet top-right toolbar
                            tx = w - 28 if step == 1 else w - 72
                            page.mouse.click(tx, 26)
                        time.sleep(1.5)
                        continue

                    prompt = (
                        f"You are an adversarial QA tester inspecting Koto Live Web on {vp['name']} ({w}x{h}).\n"
                        f"Step {step}/{args.steps}. Previous: {trace[-3:]}\n"
                        "Inspect the screenshot for overflow stripes, blank screens, clipped labels, or broken layout.\n"
                        "Pick ONE next click (x, y in CSS pixels) to explore untested screens (Settings, Recordings, Studio).\n"
                        'Return ONLY JSON: {"screen": "...", "issues": [{"severity": "HIGH|MEDIUM|LOW", "summary": "..."}], '
                        '"action": {"type": "click|done", "x": 200, "y": 400, "reason": "..."}}'
                    )
                    try:
                        verdict = call_gemini_vision(api_key, args.model, prompt, png_bytes)
                    except Exception as exc:
                        trace.append(f"Step {step}: Gemini Vision error: {exc}")
                        break

                    scr = str(verdict.get("screen", "Web"))
                    for iss in verdict.get("issues", []):
                        if isinstance(iss, dict) and iss.get("summary"):
                            issues.append(
                                {
                                    "step": img_path.name,
                                    "screen": scr,
                                    "severity": str(iss.get("severity", "MEDIUM")),
                                    "summary": str(iss.get("summary")),
                                }
                            )
                    act = verdict.get("action") or {}
                    act_type = str(act.get("type", "done"))
                    trace.append(f"Step {step} [{scr}]: {act_type} ({act.get('reason', '')})")
                    if act_type == "click":
                        cx = max(0, min(w - 1, int(act.get("x", w // 2))))
                        cy = max(0, min(h - 1, int(act.get("y", h // 2))))
                        page.mouse.click(cx, cy)
                        time.sleep(1.5)
                    else:
                        break

                context.close()
                total_page_errors += len(console_errors)
                report_sections.extend(
                    [
                        f"## {vp['name']} (`{vp_key}`)",
                        f"- Console / Page Errors: `{len(console_errors)}`",
                        f"- Visual / UX Issues: `{len(issues)}`",
                        *[f"- Trace: {t}" for t in trace],
                    ]
                )
                for iss in issues:
                    report_sections.append(
                        f"- **[{iss['severity']}]** `{iss['step']}` ({iss['screen']}): {iss['summary']}"
                    )
                if console_errors:
                    report_sections.extend(["```text", *console_errors[:10], "```"])
                report_sections.append("")

            browser.close()
    finally:
        server.shutdown()

    report_md = "\n".join(report_sections) + "\n"
    (out_root / "AI_WEB_TESTER_REPORT.md").write_text(report_md, encoding="utf-8")
    print(report_md)

    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_path:
        with open(summary_path, "a", encoding="utf-8") as fh:
            fh.write(report_md + "\n---\n")

    return 1 if total_page_errors > 0 else 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""List a public GoFile folder via api.gofile.io using browser TLS impersonation."""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

from curl_cffi import requests

UA = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
)
LANG = "en-US"
WT_PATH = Path(__file__).resolve().parent / "wt.obf.js"
API = "https://api.gofile.io"


def website_token(account_token: str) -> str:
    wt_js = WT_PATH.read_text(encoding="utf-8")
    if not wt_js.strip():
        subprocess.run(
            ["curl", "-sS", "https://gofile.io/js/wt.obf.js", "-o", str(WT_PATH)],
            check=True,
        )
        wt_js = WT_PATH.read_text(encoding="utf-8")
    script = f"""
const navigator = {{ userAgent: {UA!r}, language: {LANG!r} }};
const window = globalThis;
const document = {{}};
{wt_js}
console.log(generateWT({account_token!r}));
"""
    return subprocess.check_output(["node", "-e", script], text=True).strip()


def fetch_contents(content_id: str) -> dict:
    session = requests.Session(impersonate="chrome131")
    token = session.post(f"{API}/accounts").json()["data"]["token"]
    wt = website_token(token)
    session.get(f"https://gofile.io/d/{content_id}")
    headers = {
        "authorization": f"Bearer {token}",
        "x-website-token": wt,
        "x-bl": LANG,
        "referer": "https://gofile.io/",
        "user-agent": UA,
    }
    params = {
        "contentFilter": "",
        "page": 1,
        "pageSize": 1000,
        "sortField": "name",
        "sortDirection": 1,
    }
    response = session.get(f"{API}/contents/{content_id}", params=params, headers=headers)
    response.raise_for_status()
    payload = response.json()
    if payload.get("status") != "ok":
        raise SystemExit(json.dumps(payload, indent=2))
    return payload


def main() -> None:
    content_id = sys.argv[1] if len(sys.argv) > 1 else "05XbvwUX"
    data = fetch_contents(content_id)
    out = Path(__file__).resolve().parent / f"contents_{content_id}.json"
    out.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(data, indent=2))
    print(f"\nWrote {out}", file=sys.stderr)


if __name__ == "__main__":
    main()
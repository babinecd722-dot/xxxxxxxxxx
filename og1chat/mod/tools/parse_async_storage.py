#!/usr/bin/env python3
"""
Parse React Native AsyncStorage export (RCTAsyncLocalStorage_V1) for OG1.Chat mods.

Usage:
  python3 parse_async_storage.py /path/to/RCTAsyncLocalStorage_V1 --deleted-only

Supports:
  - manifest.json + one file per key (standard RN layout)
  - single merged .json dump from jailbreak tools
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path


def load_entries(root: Path) -> dict[str, str]:
    manifest = root / "manifest.json"
    if manifest.is_file():
        data = json.loads(manifest.read_text(encoding="utf-8"))
        out: dict[str, str] = {}
        for key, _ in data.items() if isinstance(data, dict) else []:
            # RN stores values in separate files; name is escaped key hash
            pass
        # Fallback: read all non-manifest files as raw blobs
        for f in root.iterdir():
            if f.name == "manifest.json":
                continue
            if f.is_file():
                try:
                    text = f.read_text(encoding="utf-8")
                except UnicodeDecodeError:
                    text = f.read_bytes().decode("utf-8", errors="replace")
                out[f.name] = text
        return out

    if root.is_file():
        text = root.read_text(encoding="utf-8")
        try:
            parsed = json.loads(text)
            if isinstance(parsed, dict):
                return {str(k): v if isinstance(v, str) else json.dumps(v) for k, v in parsed.items()}
        except json.JSONDecodeError:
            pass
        return {"<single-file>": text}

    raise SystemExit(f"Not a directory or file: {root}")


def deep_find_deleted(obj, path: str = "$") -> list[tuple[str, object]]:
    hits: list[tuple[str, object]] = []
    if isinstance(obj, dict):
        if obj.get("is_deleted") is True or obj.get("isDeleted") is True:
            hits.append((path, obj))
        for k, v in obj.items():
            hits.extend(deep_find_deleted(v, f"{path}.{k}"))
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            hits.extend(deep_find_deleted(v, f"{path}[{i}]"))
    return hits


def try_json_values(entries: dict[str, str]) -> list[tuple[str, object]]:
    decoded: list[tuple[str, object]] = []
    for key, raw in entries.items():
        if "persist" not in key and "persist" not in raw[:80]:
            continue
        for attempt in (raw,):
            try:
                decoded.append((key, json.loads(attempt)))
                break
            except json.JSONDecodeError:
                # redux-persist sometimes double-encodes strings
                if attempt.startswith('"') and attempt.endswith('"'):
                    try:
                        inner = json.loads(attempt)
                        decoded.append((key, json.loads(inner)))
                        break
                    except (json.JSONDecodeError, TypeError):
                        pass
    return decoded


def main() -> None:
    ap = argparse.ArgumentParser(description="Hunt deleted messages in AsyncStorage dump")
    ap.add_argument("path", type=Path, help="RCTAsyncLocalStorage_V1 dir or json file")
    ap.add_argument("--deleted-only", action="store_true", help="Only print is_deleted nodes")
    ap.add_argument("--grep", type=str, default="", help="Extra regex on raw blobs")
    args = ap.parse_args()

    entries = load_entries(args.path)
    print(f"entries: {len(entries)}", file=sys.stderr)

    if args.grep:
        rx = re.compile(args.grep)
        for name, raw in entries.items():
            if rx.search(raw):
                print(f"\n=== match {name} ({len(raw)} bytes) ===")
                print(raw[:4000])

    for key, tree in try_json_values(entries):
        deleted = deep_find_deleted(tree)
        if args.deleted_only and not deleted:
            continue
        print(f"\n=== JSON key {key} ===")
        if deleted:
            print(f"is_deleted nodes: {len(deleted)}")
            for p, node in deleted[:50]:
                preview = json.dumps(node, ensure_ascii=False)[:500]
                print(f"  {p}: {preview}")
        else:
            print("(no is_deleted found in parsed tree)")

    # Brute text search
    needle = "is_deleted"
    for name, raw in entries.items():
        if needle in raw or "isDeleted" in raw:
            print(f"\n=== raw contains deleted flag: {name} ===")
            idx = raw.find(needle)
            if idx == -1:
                idx = raw.find("isDeleted")
            start = max(0, idx - 200)
            print(raw[start : start + 600])


if __name__ == "__main__":
    main()
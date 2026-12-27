#!/usr/bin/env python3
"""Import og1_message_archive.jsonl into SQLite (archive_schema.sql)."""
from __future__ import annotations

import argparse
import json
import sqlite3
import time
from pathlib import Path


def upsert_message(cur: sqlite3.Cursor, obj: dict, seen_at: int) -> None:
    if not isinstance(obj, dict):
        return
    mid = obj.get("message_id") or obj.get("id")
    if mid is None:
        return
    chat_id = obj.get("chat_id") or obj.get("room_id")
    is_del = 1 if obj.get("is_deleted") or obj.get("isDeleted") else 0
    raw = json.dumps(obj, ensure_ascii=False)
    cur.execute(
        """
        INSERT INTO messages (message_id, chat_id, is_deleted, raw_json, first_seen_at, last_seen_at)
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(message_id) DO UPDATE SET
          chat_id=excluded.chat_id,
          is_deleted=excluded.is_deleted,
          raw_json=excluded.raw_json,
          last_seen_at=excluded.last_seen_at
        """,
        (str(mid), str(chat_id) if chat_id is not None else None, is_del, raw, seen_at, seen_at),
    )


def walk_json(cur: sqlite3.Cursor, data, seen_at: int) -> None:
    if isinstance(data, dict):
        if "message_id" in data or "messages" in data:
            upsert_message(cur, data, seen_at)
        if "messages" in data and isinstance(data["messages"], list):
            for m in data["messages"]:
                upsert_message(cur, m, seen_at)
        if "data" in data:
            walk_json(cur, data["data"], seen_at)
        for v in data.values():
            if isinstance(v, (dict, list)):
                walk_json(cur, v, seen_at)
    elif isinstance(data, list):
        for item in data:
            walk_json(cur, item, seen_at)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("jsonl", type=Path)
    ap.add_argument("-d", "--db", type=Path, default=Path("og1_archive.sqlite"))
    ap.add_argument("--schema", type=Path, default=Path(__file__).with_name("archive_schema.sql"))
    args = ap.parse_args()

    conn = sqlite3.connect(args.db)
    conn.executescript(args.schema.read_text(encoding="utf-8"))
    cur = conn.cursor()

    for line in args.jsonl.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line:
            continue
        row = json.loads(line)
        seen_at = int(row.get("ts") or time.time() * 1000)
        cur.execute(
            "INSERT INTO http_log (seen_at, method, url, body) VALUES (?, ?, ?, ?)",
            (seen_at, row.get("method"), row.get("url"), row.get("body")),
        )
        body = row.get("body") or ""
        if body:
            try:
                parsed = json.loads(body)
                walk_json(cur, parsed, seen_at)
            except json.JSONDecodeError:
                pass

    conn.commit()
    count = cur.execute("SELECT COUNT(*) FROM messages").fetchone()[0]
    print(f"messages rows: {count}, db: {args.db}")


if __name__ == "__main__":
    main()
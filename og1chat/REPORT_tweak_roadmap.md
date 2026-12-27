# OG1.Chat — roadmap клиентского твика (iOS)

Цель: **локальный архив + UI «показать удалённые»** без доступа к исходникам `chatter-frontend`.

---

## Фаза 0 — только анализ (сделано)

- IPA 3.2.0 / Hermes string table / API map
- Отчёты в `og1chat/REPORT_*.md`
- Frida: `og1_hooks.js`, `og1_message_archive.js`
- Offline: `mod/tools/parse_async_storage.py`

---

## Фаза 1 — динамика на устройстве (ты)

| # | Шаг | Артефакт |
|---|-----|----------|
| 1 | Установить OG1.Chat, войти | аккаунт |
| 2 | Frida `og1_hooks.js` → открыть чат, удалить тестовое сообщение | лог URL `messages` + тела delete |
| 3 | Скопировать `Library/.../RCTAsyncLocalStorage_V1` до и после delete | папка на Mac |
| 4 | `python3 parse_async_storage.py <dir> --deleted-only` | есть ли текст при `is_deleted` |
| 5 | Frida `og1_message_archive.js` (прописать путь Documents) | `og1_archive.jsonl` |

**Решение ветки:**

- Если persist **хранит** удалённые → **UI-мод** (фаза 2A)
- Если только API отдаёт → **архиватор** (фаза 2B) + опционально серверный скрейп

---

## Фаза 2A — «Показать удалённые» (Redux / UI)

1. Jailbreak injection: **ElleKit / libhooker** + loaded dylib **или** Frida Gadget в repack (сложнее).
2. Hermes hook (без полной декомпиляции):
   - Найти функцию, где список фильтруется по `is_deleted` / `isDisabledChatMessageRow` (поиск строки в Hermes heap, как в `REPORT_message_lifecycle.md`).
   - Патч: всегда `false` для `is_deleted` в селекторе **или** no-op `removeMessageWrapper`.
3. Альтернатива быстрее: **отдельный viewer** — читать тот же AsyncStorage dump (фаза 1) в sidecar app (нет в App Store → sideload).

**Риск:** WS `messaging_message_deleted` может снова скрыть сообщение — тогда no-op и на WS-хендлере (`handleMessageAction` / `markMessageAsDelete`).

---

## Фаза 2B — Архиватор (рекомендуется как v1)

1. `og1_message_archive.js` пишет все `.../messages` и delete/edit в jsonl.
2. SQLite на Mac:

```sql
-- mod/tools/archive_schema.sql
CREATE TABLE IF NOT EXISTS messages (
  id TEXT PRIMARY KEY,
  chat_id TEXT,
  raw_json TEXT NOT NULL,
  is_deleted INTEGER DEFAULT 0,
  seen_at INTEGER NOT NULL
);
```

3. Импортёр jsonl → SQLite (можно добавить по запросу).
4. UI: простой SwiftUI / Tauri / даже `sqlite3` + grep.

Плюс: не ломаем подпись основного IPA.

---

## Фаза 3 — Repack IPA (опционально)

1. Декомпиляция Hermes v99 — инструменты **experimental** (`hermes-dec` warning на v99).
2. Патч `main.jsbundle` → пересбор Hermes → replace в `.app`.
3. `react-native-config` в `OG1.Chat` Mach-O — при смене env патчить и бинарник.
4. Переподпись: `ldid`, Apple Dev, или TrollStore.

Долго; имеет смысл только после успеха Frida-патчей.

---

## Фаза 4 — security hardening (если ты владелец бэкенда)

См. `REPORT_security.md`: RBAC на `delete-other`, rotate Chatwoot token, pinning, Sentry scrub.

---

## Следующий коммит от агента (без девайса)

- `analysis/snake_fields.txt`, `analysis/redux_actions.txt` — артефакты Hermes
- Скрипт импорта jsonl (по необходимости)
- Патч-ноуты Frida для `markMessageAsDelete` (когда будут адреса с девайса)

**Блокер:** без логов с iPhone нельзя утверждать persist vs API-only delete.
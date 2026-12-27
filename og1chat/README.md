# OG1.Chat reverse engineering (v3.2.0 build 111)

Статический разбор IPA для модов (удалённые сообщения, read receipts, API).

## Быстрый старт

```bash
cd og1chat
# IPA уже скачан как Og1.Chat.ipa
unzip -o Og1.Chat.ipa -d extracted
```

## Отчёты

| Документ | Содержание |
|----------|------------|
| [REPORT_mod_master.md](REPORT_mod_master.md) | матрица модов и план верификации |
| [REPORT_message_lifecycle.md](REPORT_message_lifecycle.md) | delete / persist / Redux |
| [REPORT_network_strings.md](REPORT_network_strings.md) | API, auth, Centrifuge |
| [REPORT_structure.md](REPORT_structure.md) | IPA layout, RN/Hermes |
| [REPORT_security.md](REPORT_security.md) | уязвимости и риски |
| [REPORT_api_schema.md](REPORT_api_schema.md) | поля JSON и REST (инференция) |
| [REPORT_tweak_roadmap.md](REPORT_tweak_roadmap.md) | план твика по фазам |

## Frida

- `mod/frida/og1_hooks.js` — лог AsyncStorage (persist) и HTTP к `chatter.og1.ru` / `api.og1.ru`.
- `mod/frida/og1_message_archive.js` — jsonl-архив тел chatter API в Documents.

## Offline tools

```bash
python3 mod/tools/parse_async_storage.py /path/to/RCTAsyncLocalStorage_V1 --deleted-only
python3 mod/tools/import_archive_jsonl.py og1_archive.jsonl -d og1_archive.sqlite
```

Hermes extracts (regenerate): `analysis/snake_fields.txt`, `redux_actions.txt`.

## Локальные артефакты (не в git)

- `Og1.Chat.ipa`
- `extracted/`
- `hermes_out/`
- `_strings_work/` (большие дампы strings)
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

## Frida

`mod/frida/og1_hooks.js` — лог AsyncStorage (persist) и HTTP к `chatter.og1.ru` / `api.og1.ru`.

## Локальные артефакты (не в git)

- `Og1.Chat.ipa`
- `extracted/`
- `hermes_out/`
- `_strings_work/` (большие дампы strings)
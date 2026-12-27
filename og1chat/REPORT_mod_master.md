# OG1.Chat 3.2.0 (111) — карта модификаций

**Bundle:** `chatter.og1.ru`  
**Стек:** React Native 0.88 + Hermes + Redux (redux-persist → AsyncStorage) + Centrifuge  
**E2E шифрования чата в IPA не видно** — сообщения и флаги вроде `is_deleted` выглядят как обычный JSON в памяти/хранилище (нужна проверка на устройстве).

См. также: `REPORT_structure.md`, `REPORT_network_strings.md`, `REPORT_message_lifecycle.md`, `REPORT_security.md`.

---

## Архитектура (кратко)

| Слой | Что делает | Точка для мода |
|------|------------|----------------|
| REST `https://chatter.og1.ru/gw/v1/chatter/*` | история, отправка, удаление, чтение, комнаты | перехват axios / MITM |
| SSO `https://api.og1.ru/v1/token/refresh` | JWT | Keychain + refresh hook |
| WSS `wss://api.og1.ru/gw/connection/websocket` | Centrifuge (новые/удалённые/прочитано) | лог publication |
| Redux `chatReducer` / `chatListReducer` | UI state | Frida / persist |
| AsyncStorage | redux-persist | дамп файлов sandbox |
| RNFS `Documents/` | вложения | копирование файлов |

---

## Подтверждённые REST-пути (статика)

База: `https://chatter.og1.ru` (в конфиге с `/` на конце).

| Путь | Назначение |
|------|------------|
| `/gw/v1/chatter/messages` | пагинация истории (**параметры не декодированы**) |
| `/gw/v1/chatter/send-message` | отправка |
| `/gw/v1/chatter/edit-message` | редактирование |
| `/gw/v1/chatter/delete-message` | удаление своего |
| `/gw/v1/chatter/messages/delete-other` | удаление чужого (модерация) |
| `/gw/v1/chatter/read-message` | read receipt |
| `/gw/v1/chatter/unread-count` | счётчики (имя усечено в строках, путь вероятный) |
| `/gw/v1/chatter/open-dialog` | открытие диалога |
| `/gw/v1/chatter/room-info` | метаданные комнаты |
| `/gw/v1/chatter/update-room-settings` | настройки комнаты |
| `/gw/v1/chatter/general-settings` | общие настройки |
| `/gw/v1/chatter/profile` | профиль |
| `/gw/v1/chatter/files` | файлы |
| `/gw/v1/chatter/ws-token` | токен Centrifuge |
| `/gw/v1/chatter/rooms/leave` | выход |
| `/gw/v1/chatter/rooms/kick` | кик |
| `/gw/v1/chatter/rooms/block` | блок |
| `/gw/v1/chatter/rooms/unblock` | разблок |
| `/gw/v1/chatter/rooms/members-count` | число участников |
| `/gw/v1/chatter/messages` | список сообщений (Hermes string table, **чистый путь**) |
| `/gw/v1/chatter/rooms` | префикс комнат (уточнить подпути на рантайме) |
| `/gw/v1/chatter/unread-count` | непрочитанное (Hermes) |
| `/gw/v1/chatter/files` | файлы (Hermes) |

SSO (`https://api.og1.ru/`): `/v1/token/refresh`, `/v1/device/add`.

### Hermes string table (доп. идентификаторы для хуков)

Из `hermes_identifiers.txt` (34847 строк, bytecode v99):

- Delete pipeline: `markMessageAsDelete`, `removeMessageWrapper`, `removeMessageRequest`, `onRemoveMessage`, `onDeletedMessages`, `messageDelete`, `deleteMessageFromSending`, `RemoveMessageModal`
- **Важно:** `restoreDeletedValuesInNestedArray` — возможный путь восстановления значений после delete в структурах Redux (проверить на рантайме)
- Права: `isCanDeleteMyMessage`, `isCanDeleteOtherMessage`, `isDeleted`
- Persist: `PersistGate`, `createPersistoid`, `handlePersistorState`, `manualPersist`, `clearPersistence`

Поля JSON: `is_deleted`, `message_id`, `can_delete_*`, `can_edit_*`, `time_last_read_message_by_*`.

---

## Матрица функций мода

Легенда: **Достов** = уверенность статики; **Рантайм** = нужна проверка на jailbroken устройстве с аккаунтом.

| # | Функция | Идея | Достов | Подход | Рантайм |
|---|---------|------|--------|--------|---------|
| 1 | **Локально видеть удалённые** | `is_deleted` / `markMessageAsDelete` / `removeMessageWrapper` | высокая | Дамп AsyncStorage; Frida no-op delete reducer; UI без `isDisabledChatMessageRow` | Остаётся ли текст в persist после delete |
| 2 | **Архив удалённого с диска** | Фоновый лог всех `getMessages` + WS | высокая | Frida/прокси JSON в SQLite на устройстве | Фильтрует ли API deleted на сервере |
| 3 | **«Призрак» read receipt** | не слать `read-message` | средняя | Hook `readMessageRequest` / axios URL | Счётчики на сервере и duplicate WS |
| 4 | **Всегда «непрочитано» у собеседника** | блок read + подмена локального `time_last_read_*` | низкая | комбо 3 + правка Redux | Сервер authoritative |
| 5 | **Редактирование без лимита / старый текст** | `edit-message` + локальный кэш | средняя | Лог до edit; сравнить с UI | Есть ли history edits на API |
| 6 | **Скрыть typing / online** | Centrifuge typing (имена не полностью извлечены) | низкая | WS hook | Каналы Centrifuge |
| 7 | **Экспорт чата** | Redux + REST | высокая | Скрипт дампа persist + опционально API | — |
| 8 | **Обход PIN / Face ID** | `CreatePinCodeScreen`, fingerprint-scanner | средняя | Patch Hermes или hook LAContext | Только локальный UI lock |
| 9 | **Сохранить вложения после delete** | RNFS + Firebase Storage bucket | средняя | `Documents/` + `og-chatter.appspot.com` URLs из JSON | Удаляются ли объекты storage |
| 10 | **Мод-панель админа** | `delete-other`, kick, block | средняя | **Только если сервер не проверяет роль** (см. security) | IDOR на `delete-other` |
| 11 | **MITM отладка** | axios 1.21, pinning не найден | неизвестно | Charles + jailbreak SSL kill | Pinning |
| 12 | **Подмена env** | react-native-config в бинарнике | высокая | Патч `OG1.Chat` строк + resign | Нужен пересбор/переподпись IPA |
| 13 | **Отключить Sentry replay** | `@sentry/react-native` 8.33 | высокая | Блок ingest URL / patch bundle | Утечка контента в телеметрию |
| 14 | **Клон сессии** | Keychain tokens | средняя | Экспорт Keychain → второй девайс | Refresh rotation |
| 15 | **Поиск по локальному архиву** | уже есть search в UI | средняя | Расширить indexer поверх лога #2 | — |

---

## Удалённые сообщения — рабочие гипотезы

1. **Soft-delete:** сервер шлёт `is_deleted: true`; клиент вызывает `markMessageAsDelete` и прячет строку (`isDisabledChatMessageRow`).
2. **Persist:** redux-persist может **оставлять** объекты с флагом до следующей полной синхронизации — **проверить** diff размера AsyncStorage до/после delete.
3. **Жёсткое удаление из persist** маловероятно как единственный путь (есть отдельные пути `deleteMessageFromSending` для исходящих в полёте).

**Поля сообщения (из строк Hermes, не полный список):** `message_id`, `chat_id`, `message_content`, `is_deleted`, `is_archived`, `can_delete_my_message`, `can_delete_other_message`, `can_edit_my_message`, `time_last_read_message_by_users`.

---

## Практические ветки реализации

### A. Jailbreak + Frida (рекомендуется для R&D)

Скрипт-заготовка: `mod/frida/og1_hooks.js`

1. `RNCAsyncStorage` `multiGet` / `setItem` — лог ключей `persist:*`.
2. Intercept `NSURLSession` / RN networking — URL с `chatter.og1.ru` и тела JSON.
3. Hermes: поиск по heap строк `markMessageAsDelete`, `removeMessageWrapper` (без source map — ручной offset).

### B. Дамп без патча приложения

1. Установить оригинальный IPA.
2. Пообщаться, удалить сообщение.
3. Скопировать `Library/Application Support/chatter.og1.ru/RCTAsyncLocalStorage_V1/`.
4. `rg 'is_deleted|message_content' .` на хосте.

### C. Repack IPA (сложнее)

1. Декомпиляция Hermes (`hermes-dec` / hbctool) — **на этом CI не ставили стабильный пайплайн**.
2. Патч JS → recompile Hermes → замена `main.jsbundle`.
3. Переподпись (личный сертификат / sideload).

### D. Внешний «архиватор» (отдельное приложение/daemon)

Параллельный процесс на jailbreak: подписка на тот же аккаунт невозможна без второго клиента; проще **инжект в процесс OG1.Chat** и запись в локальную SQLite.

---

## Следующая верификация (короткий чеклист)

1. Delete своего сообщения → снимок AsyncStorage → есть ли `message_content` при `is_deleted:true`.
2. `GET/POST .../messages` с тем же токеном → приходит ли удалённая запись (curl + токен из Keychain).
3. Centrifuge frame при delete → сохранить JSON publication.
4. Вызов `messages/delete-other` обычным пользователем → HTTP 403 или 200 (IDOR).
5. MITM на `chatter.og1.ru` → pinning да/нет.

---

## Файлы в этом репозитории

| Файл | Содержание |
|------|------------|
| `Og1.Chat.ipa` | оригинал (локально, в git не кладём) |
| `extracted/` | распаковка |
| `_strings_work/` | дампы strings для grep |
| `mod/frida/og1_hooks.js` | Frida hooks |
| `REPORT_security.md` | уязвимости и риски |

*Статический разбор IPA; поведение на прод-сервере не гарантируется.*
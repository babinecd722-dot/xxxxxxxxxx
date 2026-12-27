# OG1.Chat — схема данных и API (инференция из Hermes v99)

**Статус:** поля и пути **подтверждены** строками `main.jsbundle`; тела запросов, query-параметры и форматы Centrifuge **не проверены** на wire.

---

## Сообщение (entity)

| Поле | Тип (предпол.) | Источник |
|------|----------------|----------|
| `message_id` | string/int | Hermes |
| `chat_id` | id | Hermes |
| `room_id` | id | Hermes |
| `user_id` | id | Hermes |
| `is_deleted` | bool | Hermes |
| `is_archived` | bool | Hermes |
| `media_type` | enum/string | Hermes |
| `pinned_at` | timestamp? | Hermes |
| `time_last_read_message_by_users` | object/map | Hermes |
| `time_last_read_message_by_me` | ts | Hermes |
| `time_last_read_message_by_anyone` | ts | Hermes |
| `message_content` / текст | string | **не найдено как snake** в таблице; вероятно другое имя (`last_message`, вложенный объект) — **unk** |

Права на действия (часто приходят с комнатой/сообщением):

- `can_delete_my_message`, `can_delete_other_message`, `can_edit_my_message`
- `can_write_messages`, `can_read`, `can_archive_chat`, `can_add_user`, `can_ban_user`, `can_exclude_user`, `can_exit_chat`, `can_edit_chat_title`, `can_edit_description`

---

## Комната / чат

| Поле | Примечание |
|------|------------|
| `private_room` | тип комнаты |
| `typing_room` | typing indicator scope |
| `unread_count`, `unread_rooms`, `unread_rooms_count` | счётчики |
| `last_message` | превью в списке |
| `num_users`, `users_count` | размер |
| `is_archived` | архив чата |

---

## REST (подтверждённые пути)

Base: `https://chatter.og1.ru`

| Метод (предпол.) | Path | Клиентские символы |
|------------------|------|---------------------|
| ? | `GET /gw/v1/chatter/messages` | `getMessages`, `chat/getMessages`, `onLoadOldMessages`, `onLoadNewMessages` |
| POST | `/gw/v1/chatter/send-message` | `sendMessageAction`, `SEND_MESSAGE` |
| POST | `/gw/v1/chatter/edit-message` | `EDIT_MESSAGE_BACKGROUND` |
| POST | `/gw/v1/chatter/delete-message` | `deleteMessageFromSending`, `messageDelete` |
| POST | `/gw/v1/chatter/messages/delete-other` | `removeOtherMessageAction` |
| POST | `/gw/v1/chatter/read-message` | read pipeline |
| GET | `/gw/v1/chatter/unread-count` | unread |
| POST | `/gw/v1/chatter/open-dialog` | open chat |
| GET | `/gw/v1/chatter/room-info` | metadata |
| POST | `/gw/v1/chatter/update-room-settings` | `updateChatSettingsAction` |
| GET/POST | `/gw/v1/chatter/profile` | profile |
| ? | `/gw/v1/chatter/files` | attachments |
| POST | `/gw/v1/chatter/ws-token` | Centrifuge connect |

SSO: `POST https://api.og1.ru/v1/token/refresh`

**Auth header:** `getNewAxiosConfigWithToken` — ожидается `Authorization: Bearer <accessToken>` (**wire unk**).

---

## Redux / persist

| Символ | Роль |
|--------|------|
| `chatReducer` | состояние активного чата / сообщения |
| `getMessagesListAction` | загрузка списка |
| `handleMessageAction` | входящее сообщение (WS/push?) |
| `removeOtherMessageAction` | чужое удаление |
| `persist:` | ключ AsyncStorage (полное имя в минификации **unk**, часто `persist:root`) |

---

## Realtime (Centrifuge)

- URL: `wss://api.og1.ru/gw/connection/websocket`
- Debug: `__centrifuge_debug:connect_frame_sent`, `centrifugo.connect`, `centrifugo-error`
- События приложения (имена в телеметрии/хендлерах): `messaging_message_received`, `messaging_message_deleted`, `messaging_message_sent`, `wstyping`, `typing_room`

**Формат канала** (`personal:#123`, `chat:uuid`, …): **unk** — снять JSON connect/subscribe в Frida.

---

## Моды ↔ точки данных

| Цель | Где брать данные |
|------|------------------|
| Удалённые локально | Redux persist + фильтр `is_deleted` |
| История с сервера | `/messages` response + пагинация `onLoadOldMessages` |
| Момент delete | WS + `messaging_message_deleted` |
| Вложения | `/files` + RNFS `Documents/` |

---

## Минимальный wire-тест (нужен `accessToken`)

```bash
# Placeholders — подставить токен с устройства (Keychain) или MITM
export TOKEN='<accessToken>'
export API='https://chatter.og1.ru'

curl -sS -H "Authorization: Bearer $TOKEN" \
  "$API/gw/v1/chatter/unread-count" | jq .

# Пагинация messages — параметры уточнить по Frida-логу первого запроса
curl -sS -H "Authorization: Bearer $TOKEN" \
  "$API/gw/v1/chatter/messages" | jq . | head
```

IDOR probe (только свой тестовый аккаунт):

```bash
curl -sS -X POST -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' \
  -d '{"message_id":"<id>","chat_id":"<id>"}' \
  "$API/gw/v1/chatter/messages/delete-other"
```

Ожидание для безопасного API: **403** без роли модератора.
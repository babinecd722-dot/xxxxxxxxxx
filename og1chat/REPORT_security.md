# OG1.Chat 3.2.0 — безопасность и поверхность атаки (статика)

**Цель:** перечень рисков для моддинга и для ответственного disclosure. Динамика (**не проверена** в этой сессии).

---

## Резюме

| Класс | Серьёзность (оценка) | Комментарий |
|-------|----------------------|-------------|
| Секреты в бинарнике | средняя | Chatwoot token, Firebase API key, Sentry DSN, путь разработчика |
| IDOR / privilege API | **высокая если сервер слабый** | клиент знает `messages/delete-other`, kick, block |
| Нет E2E в клиенте | инфо | трафик и сервер видят plaintext |
| Устаревший axios | низкая–средняя | 1.21.0 — проверить CVE для RN контекста |
| Sentry Session Replay | средняя | потенциальная утечка UI/сообщений в Sentry |
| ATS local networking | низкая | `NSAllowsLocalNetworking` — LAN MITM поверхность |
| Jailbreak / persist | высокая для пользователя | токены в Keychain, чаты в AsyncStorage без SQLCipher |

---

## 1. Вшитые секреты и метаданные

| Артефакт | Значение | Риск |
|----------|----------|------|
| `CHAT_WOOT_TOKEN` | `ffn5f1LcZm5njSqLUdumYN2Z` | отправка сообщений в support.og1.ru от имени виджета, спам/фишинг в саппорт |
| Firebase `API_KEY` | в `GoogleService-Info.plist` | публичный by design; ограничение — Firebase console rules |
| Sentry | `o447951.ingest.sentry.io` + project id в URL | инъекция фейковых событий при слабом DSN rate limit |
| Build path | `/Users/evgdega/.../chatter-frontend/.env` | утечка структуры CI/разработчика |
| Store ID | App Store `id6472879732` | OSINT |

**Проверка:** запрос к Chatwoot API с токеном (только владельцам продукта); ротация токена в новых билдах.

---

## 2. API и авторизация

- Сессия: **JWT** `accessToken` / `refreshToken`, `jwt-decode`, refresh на `api.og1.ru/v1/token/refresh`.
- Хранение: **Keychain** (`react-native-keychain`).
- В бинарнике: `X-CSRF-TOKEN`, `withXSRFToken` — возможен cookie+CSRF на части SSO (**не подтверждено**).

### Кандидаты IDOR / broken access control

Клиент содержит вызовы, которые **не должны** быть доступны обычному участнику чата:

| Endpoint | Риск |
|----------|------|
| `/gw/v1/chatter/messages/delete-other` | удаление чужих сообщений без роли |
| `/gw/v1/chatter/rooms/kick` | кик без прав админа |
| `/gw/v1/chatter/rooms/block` | блокировка без прав |

**Тест (с твоим аккаунтом):** повторить запрос из прокси с подменой только `message_id` / `room_id` / `user_id`.

### Отсутствие E2E

В IPA нет Signal/Matrix/Olm; `ITSAppUsesNonExemptEncryption = false`. Содержимое `message_content` предположительно читаемо на сервере и в MITM (если нет pinning).

---

## 3. Транспорт

| Параметр | Значение |
|----------|----------|
| ATS arbitrary loads | **off** |
| Local networking | **on** |
| Certificate pinning | **не обнаружено** строками TrustKit/Alamofire pin — **нужен MITM** |

**Риск:** корпоративный/локальный MITM + jailbreak SSL bypass → перехват Bearer token и истории.

---

## 4. Локальное хранение

| Место | Данные |
|-------|--------|
| AsyncStorage + redux-persist | списки чатов, сообщения, флаги `is_deleted` |
| Keychain | JWT |
| Documents (RNFS) | вложения |
| Firebase sqlite | очередь push, не история чата |

**Риск:** backup iTunes/Finder, forensic копия sandbox, malware на jailbreak — полный экспорт переписки.

**Нет SQLCipher** для чата в статике.

---

## 5. Реалтайм (Centrifuge)

- URL: `wss://api.og1.ru/gw/connection/websocket`
- Токен: `/gw/v1/chatter/ws-token`

**Риски:** подписка на чужие каналы при предсказуемых именах каналов; утечка событий delete/read в лог при компрометации токена. **Формат каналов не извлечён** из Hermes без рантайма.

---

## 6. Зависимости (supply chain)

Из `modules.json`:

| Пакет | Версия | Заметка |
|-------|--------|---------|
| axios | 1.21.0 | старая ветка; сверить с advisory |
| react-native | 0.88.1 | новый RN |
| centrifuge | 5.8.0 | — |
| lodash | 4.18.1 | следить за prototype pollution в dev-only путях |

---

## 7. Телеметрия и приватность

- **Sentry React Native 8.33** — в строках session replay, screenshots, `_maybeLog messages can contain user data`.
- **Firebase Analytics** в plist выключен; Messaging включён.

**Риск:** содержимое сообщений или PII в breadcrumbs/replay на стороннем SaaS.

---

## 8. Локальная защита приложения

- Face ID / PIN (`react-native-fingerprint-scanner`, `CreatePinCodeScreen`).
- Это **UI gate**, не шифрование БД; обход на jailbreak тривиален (hook / патч флага).

---

## 9. Связь с модами «удалённые сообщения»

| Сценарий | Безопасность |
|----------|--------------|
| Чтение только своего persist | локальный риск пользователя |
| Вызов API для чужих deleted | зависит от серверной политики |
| Массовый скрейп через украденный token | классический account compromise |

---

## Рекомендации владельцу продукта (если делать hardened build)

1. Сервер: строгие RBAC на `delete-other`, kick, block; audit log.
2. Ротация `CHAT_WOOT_TOKEN`; не класть в клиент долгоживущие секреты.
3. Опционально: certificate pinning для `api.og1.ru` и `chatter.og1.ru`.
4. Минимизировать Sentry replay / scrub PII в `beforeSend`.
5. Шифрование at-rest для persist (или не хранить полную историю).
6. Обновить axios; периодический dependency audit.

---

*Только статический анализ `Og1.Chat.ipa` build 111.*
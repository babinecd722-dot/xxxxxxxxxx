# OG1.Chat — client-side message lifecycle (v3.2.0 build 111)

**Source:** `Og1.Chat.ipa` → `extracted/Payload/OG1.Chat.app`  
**Bundle ID:** `chatter.og1.ru`  
**Generated:** 2025-12-27  

**Methods used:** Hermes `main.jsbundle` string extraction (bytecode; `class-dump` / `swift-demangle` / `hbcdump` not available on this host), `strings` + `nm` on `OG1.Chat`, cross-check with `REPORT_structure.md` and `og1chat/_strings_work/*`.

---

## Executive summary

OG1.Chat is **React Native 0.88 + Hermes** with almost all messaging logic in JS (`main.jsbundle`). Native code is a thin Swift shell (`OG1_Chat.AppDelegate`, `OG1_Chat.SceneDelegate`) plus RN modules (AsyncStorage, Keychain, FS, Firebase push). **No SQLCipher, Realm, WCDB, or MMKV** surfaced in app strings; message state is very likely **in-memory Redux (+ redux-persist → AsyncStorage)** and **refreshed over HTTP + Centrifuge WebSocket**, not a local encrypted SQL message DB.

Message objects expose at least **`is_deleted`** and **`is_archived`** alongside read-receipt timestamps. Delete flows hit REST endpoints; realtime updates go through **Centrifuge** (`wss://api.og1.ru/gw/connection/websocket`, token via `gw/v1/chatter/ws-token`).

---

## 1) Hypothesis: how deletes work

### Model (high confidence)

| Signal | Evidence |
|--------|----------|
| Soft-delete field on records | `is_deleted` appears in Hermes string table next to `is_archived`, `is_notificationsList1` (normalized entity props). |
| Server-authoritative delete APIs | `POST`/`DELETE`-style paths: `gw/v1/chatter/delete-message`, `gw/v1/chatter/messages/delete-other` (strings in bundle). |
| Client delete pipeline | `markMessageAsDelete`, `removeMessageWrapper`, `removeMessageRequest`, `removeOtherMessageAction`, `removeNotMyMessage`, `deleteMessageFromSending`, `deleteSendingMessage`, `findAndRemoveSentMessage`, `RemoveMessageModal`. |
| Realtime delete signal | Telemetry/event name `messaging_message_deleted` (likely Sentry breadcrumb for WS push). |
| History fetch | Redux thunk `getMessages` → `getMessages/fulfilled`; fragment `chat/getMessages` + `getMessagesListAction`; HTTP path segment **`/gw/v1/chatter/messages`** (pagination endpoint; exact query params **unverified** without decompile). |
| UI hides some rows | `isDisabledChatMessageRow`, `UNREAD_MESSAGE_BACKGROUN*` constants — suggests rendered list is **filtered**, not raw store dump. |

### Working theory (ranked)

1. **Primary: server soft-delete + client flag**  
   Server marks messages deleted; payloads include `is_deleted: true`. The client runs **`markMessageAsDelete`** and **`removeMessageWrapper`** to update Redux: either flip the flag and/or **drop** the row from the active messages collection used by `useChatMessageList` / `ChatMessageRow`.

2. **UI layer: filter, not necessarily purge**  
   List components likely skip or grey out rows where `is_deleted` (or permission flags) — `isDisabledChatMessageRow`. **Whether deleted bodies remain in `redux-persist` on disk is unverified** but plausible for tombstoned records until the next full resync.

3. **Hard local wipe: selective**  
   `deleteMessageFromSending` / `findAndRemoveSentMessage` target **optimistic / in-flight** sends, not general history. No evidence of “secure delete” or SQL `DELETE FROM messages`.

4. **Server-only delete (unlikely as sole behavior)**  
   Would not explain `is_deleted` on the client model nor `markMessageAsDelete`. Server-only might still apply to **users who never received** the message.

5. **Tombstone-only sync (unknown)**  
   No `tombstone`, `deleted_at`, or `softDelete` strings in the bundle; if the server sends tombstones, they may be folded into `is_deleted` without those names.

### Read receipts / unread (related lifecycle)

| Step | Mechanism |
|------|-----------|
| Mark read (HTTP) | `gw/v1/chatter/read-message` + `readMessageRequest` |
| Read state on entities | `time_last_read_message_by_users`, `time_last_read_message_by_anyone`, `getOthersReadTime`, `setChatReadTime`, `formatDateForMessageReadTime`, `timeLastReadMessageByMe*` (UI constant fragment) |
| Unread aggregates | `unread_count`, `unread_rooms_count`, `getUnreadCountAction` |
| Realtime | `read_message` (string hits in bundle); Centrifuge `publication` / `subscribe` / `sendWebSocketMessage` |

### Sync / cache architecture

```
┌─────────────────┐     HTTPS (axios, api.og1.ru)      ┌──────────────────┐
│  Redux store    │ ◄── getMessages, send, delete,     │  OG1 gateway     │
│  chatReducer    │     read-message, ws-token, …        │  /gw/v1/chatter/*│
│  chatListReducer│                                    └────────┬─────────┘
│  authReducer    │                                             │
└────────┬────────┘                                             │ WSS
         │ redux-persist                                        ▼
         ▼                                              ┌──────────────────┐
┌─────────────────┐                                     │  Centrifuge      │
│  AsyncStorage   │                                     │  publications    │
│  (RNCAsyncStorage)                                     └──────────────────┘
└─────────────────┘
         │
         ▼
┌─────────────────┐     RNFS / BlobUtil (attachments)
│  Documents/     │
│  Library/Caches │
└─────────────────┘
```

- **Delta/history:** `LoadOldMessages`, `jsonLoadOldMessages`, `LoadNewMessages`, `getProfileActionLoadNewMessages` — cursor/pagination details **unverified**.
- **Persistence:** `redux-persist` (`REHYDRATE`, `PERSIST`, `persistStore`, `persistCombineReducer`, `getRehydratedState`). Exact `persist:*` key names **not recovered** from minified bundle (only generic `persist:` substring).
- **No Core Data / GRDB message store** in shipped app; `libsqlite3` is linked for **Firebase RMQ** (`%@.sqlite` outgoing/incoming sync messages), not app chat history.

### Encryption at rest

| Layer | Finding |
|-------|---------|
| Message DB | **None identified** (no SQLCipher, CryptoKit usage for chat, Realm). |
| Redux on disk | AsyncStorage plist/SQLite under app sandbox — **OS data protection only** (unverified class). |
| Secrets | `react-native-keychain` (`RNKeychainManager`, `kSecUseDataProtectionKeychain`); tokens via `getNewAxiosConfigWithToken`, `v1/token/refresh`. |
| Transport | HTTPS + WSS to `api.og1.ru` (ATS disallows arbitrary loads). |

---

## 2) Concrete paths / keys on a jailbroken device

**Sandbox root:**  
`/var/mobile/Containers/Data/Application/<UUID>/`  
(resolve UUID: `find ~/Library -name "RCTAsyncLocalStorage_V1" 2>/dev/null` with app installed, or use filza / `convm` tools).

### AsyncStorage (redux-persist + misc)

| Path | Notes |
|------|--------|
| `Library/Application Support/chatter.og1.ru/RCTAsyncLocalStorage_V1/manifest.json` | Key index (RN AsyncStorage layout; exact folder name may match bundle ID). |
| `Library/Application Support/chatter.og1.ru/RCTAsyncLocalStorage_V1/<encoded-key>` | Per-key blobs; search for JSON containing `"is_deleted"`, `"chat_id"`, `"message_id"`. |
| Likely keys | `persist:root` or custom `persist:*` (**exact names unverified**); search all values for `chatReducer`, `chatListReducer`, `authReducer`. |

### Files / attachments

| Path | Notes |
|------|--------|
| `Documents/` | `react-native-fs` (`RNFSDocumentDirectoryPath`); downloaded files / exports. |
| `Library/Caches/` | Fast Image / blob util caches; not primary message store. |
| `tmp/` | transient upload/download. |

### Keychain (tokens, not message bodies)

Inspect with **Keychain-Dumper** / Frida:

- Service names often mirror JS (`service` generic string in `RNKeychainManager`).
- Firebase: `com.google.FirebaseInstanceID.Keychain`, `com.gul.KeychainStorage.*`.
- JWT used on `Authorization` via `getNewAxiosConfigWithToken` — enables fetching **server-side history including deleted** if API returns them (**unverified**).

### Push / Firebase local DB (not chat history)

| Path | Notes |
|------|--------|
| `Library/Caches/com.google.firebase.*` / RMQ `*.sqlite` | FCM sync message queue; schema `rmq_id`, `type`, `ts`, `data BLOB`. |

### What to grep in pulled storage

```bash
# Example after copying AsyncStorage dir to host
rg -l 'is_deleted|message_id|chat_id|time_last_read' RCTAsyncLocalStorage_V1/
strings RCTAsyncLocalStorage_V1/* | rg 'is_deleted'
```

### Message field names (for JSON navigation)

Observed in bundle string table (non-exhaustive):

- **Identity:** `message_id`, `chat_id`, `room_id`, `user_id`, `last_message_id`
- **Lifecycle:** `is_deleted`, `is_archived`, `created_at`, `updated_at`, `sent_at`
- **Content:** `message_content`
- **Read:** `time_last_read_message_by_users`, `time_last_read_message_by_anyone`
- **Permissions:** `can_delete_my_message`, `can_delete_other_message`, `can_edit_my_message`, `can_write_message`
- **Room:** `private_room`, `silence_time`, `typing_room`, `num_users_count`, `media_type`, `pinned_attach`

---

## 3) Mod insertion points (hooks / Frida / dylib)

**Runtime:** attach to **`OG1.Chat`**; JavaScript via **Hermes** (Frida `hermes` hooks, or **re.frida.gadget** / injected dylib loading a hook library). No custom URL scheme in Info.plist — load via **substitute / ellekit / frida-server** on jailbreak.

| Goal | Hook target | Technique | Confidence |
|------|-------------|-----------|------------|
| **Show deleted messages** | Redux selector or list filter | Frida: find `useChatMessageList` / `ChatMessageRow` module; NOP filter on `is_deleted` or patch `isDisabledChatMessageRow`. Alternatively intercept `removeMessageWrapper` to no-op when `is_deleted`. | Medium — symbols stripped; use Hermes enumeration |
| **Recover from disk** | AsyncStorage read | Dump `RCTAsyncLocalStorage_V1` before app purge; patch `markMessageAsDelete` to skip dispatch | High for persistence **if** tombstones remain (**unverified**) |
| **Block delete UI** | `isCanDeleteMyMessage` / `isCanDeleteOtherMessage` | Force `true`/`false` or hide `RemoveMessageModal` | Medium |
| **Suppress read receipts** | `readMessageRequest` or axios to `read-message` | Frida ObjC/Swift network less useful; **Hermes** hook before fetch | Medium — side effects on unread counters |
| **Log realtime deletes** | Centrifuge publication handler | Hook `sendWebSocketMessage` / publication callback; watch for `messaging_message_deleted` | Medium |
| **Restore after WS event** | `markMessageAsDelete` | Log arguments; replace with merge `{is_deleted:false}` (**server may re-delete**) | Low without server coop |
| **Export full history** | `getMessages/fulfilled` | Log response JSON before reducer | High at fetch time |

### Native (secondary)

| API | Module | Use |
|-----|--------|-----|
| `RNCAsyncStorage` | `setItem` / `getItem` | Log persist payloads |
| `RNKeychainManager` | token read | Reuse session for API scraping |
| `RCTNetworking` | New Arch networking | MITM with pinned cert bypass (**unverified pinning**) |

### Unknowns (mark explicitly)

- [ ] Exact Redux slice shape (`chatReducer` vs nested `messages` map keyed by `chat_id`).
- [ ] Whether `getMessages` HTTP response includes deleted messages or filters server-side.
- [ ] Centrifuge **channel naming** (`mapPublish`, `offSubscribeRoomId` present; channel string format not recovered).
- [ ] `redux-persist` **whitelist/blacklist** (substrings exist; config not decoded).
- [ ] Certificate pinning on `api.og1.ru`.
- [ ] Whether delete removes ciphertext attachments from `Documents/`.
- [ ] Hermes bytecode offsets for stable Frida hooks without source map.

### Suggested Frida workflow

1. Spawn `chatter.og1.ru`, enumerate Hermes globals (`HermesInternal`, `globalThis`).
2. Search heap/strings for `markMessageAsDelete`, `removeMessageWrapper`, `getMessages`.
3. Intercept `fetch`/`XMLHttpRequest` wrappers (axios) for URLs containing `chatter/messages` and `delete-message`.
4. On delete action, diff AsyncStorage file sizes before/after to see **purge vs flag**.

---

## Appendix A — REST surface (from bundle strings)

Base hosts (native strings): `https://api.og1.ru/`, `https://chatter.og1.ru/`, WebSocket `wss://api.og1.ru/gw/connection/websocket`.

| Path | Inferred role |
|------|----------------|
| `gw/v1/chatter/messages` | Message history / pagination |
| `gw/v1/chatter/send-message` | Send |
| `gw/v1/chatter/edit-message` | Edit |
| `gw/v1/chatter/delete-message` | Delete (self?) |
| `gw/v1/chatter/messages/delete-other` | Moderator delete |
| `gw/v1/chatter/read-message` | Read receipt |
| `gw/v1/chatter/ws-token` | Centrifuge auth |
| `gw/v1/chatter/open-dialog` | Open chat / initial sync? |
| `gw/v1/chatter/room-info` | Room metadata |
| `gw/v1/chatter/unread-*` | Unread state (string truncated in bundle) |
| `v1/token/refresh` | Auth refresh |
| `v1/device/add` | Device registration (push) |

## Appendix B — Redux / actions (identifiers)

**Reducers (fragment names):** `chatReducer`, `chatListReducer`, `searchChatListReducer`, `authReducer`, `persistStoreReducer`.

**Actions / thunks (sample):** `sendMessageAction`, `removeOtherMessageAction`, `getMessagesListAction`, `getChatList`, `getMoreChatListAction`, `leaveFromChatAction`, `chatList/update`, `updateMessagesList`, `LoadOldMessages`, `LoadNewMessages`.

**Components:** `ChatMessageRow`, `ChatMessageWrapper`, `useChatMessageList`, `RemoveMessageModal`.

## Appendix C — Tooling limits on this analysis

- `main.jsbundle` is **Hermes v99 bytecode** — not greppable as plaintext; strings analysis only.
- `class-dump` / `swift-demangle` unavailable; Swift types limited to mangled names in binary (`OG1_Chat.SceneDelegate`, etc.).
- No dynamic runtime capture (network, WS frames, AsyncStorage writes).

---

## 4) Top mod features by feasibility (with verification gaps)

| Rank | Feature | Feasibility | Why | Still unverified |
|------|---------|-------------|-----|------------------|
| **1** | **Dump / search persisted Redux (AsyncStorage) for `is_deleted` messages** | ★★★★★ | No SQLCipher; redux-persist + field `is_deleted` strongly indicated | Whether persist keeps deleted bodies or strips them on `markMessageAsDelete` |
| **2** | **Hook `getMessages/fulfilled` or axios to log full HTTP history** | ★★★★☆ | Clear REST + RTK thunk names; easiest full JSON capture | Server includes deleted rows in `/messages` responses |
| **3** | **Disable UI filtering (`isDisabledChatMessageRow` / `is_deleted` checks)** | ★★★☆☆ | Hermes hook or memory patch; no recompile | Exact filter location; New Arch component tree |
| **4** | **No-op `removeMessageWrapper` / `markMessageAsDelete` to keep local copies** | ★★★☆☆ | Named delete pipeline | Other code paths (`removeNotMyMessage`, WS handler) may still remove |
| **5** | **Spoof / block read receipts (`read-message`, `readMessageRequest`)** | ★★☆☆☆ | Endpoint known | Unread UI, server-side counters, WS `read_message` sync behavior |

**Honorable mention:** Centrifuge traffic logging for live `messaging_message_deleted` events — useful forensics, less useful for recovery if local store already purged.
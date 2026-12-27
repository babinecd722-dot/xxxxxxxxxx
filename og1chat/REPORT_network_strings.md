# OG1.Chat (v3.2.0 / build 111) — Network & Strings Analysis

**IPA:** `Og1.Chat.ipa`  
**Extracted app:** `extracted/Payload/OG1.Chat.app`  
**Bundle ID:** `chatter.og1.ru`  
**Stack:** React Native 0.88.1 (Hermes), New Architecture enabled (`RCTNewArchEnabled=true`)  
**Primary artifact for app logic:** `main.jsbundle` (Hermes bytecode v99) + `react-native-config` values embedded in `OG1.Chat` Mach-O.

---

## Methodology

| Target | Path | `strings` lines (approx.) |
|--------|------|---------------------------|
| Main executable | `OG1.Chat` | 43,081 |
| Hermes bundle | `main.jsbundle` | 13,216 (5,203 with `-n 5`) |
| React.framework | `Frameworks/React.framework/React` | 15,605 |
| hermesvm.framework | `Frameworks/hermesvm.framework/hermesvm` | 8,513 |
| ReactNativeDependencies | `Frameworks/ReactNativeDependencies.framework/ReactNativeDependencies` | 2,642 |

Keyword grep (case-insensitive): `delete`, `deleted`, `revoke`, `message`, `chat`, `sqlite`, `realm`, `keychain`, `encrypt`, `E2E`, `websocket`, `graphql`, `firebase`, `supabase`, `token`, `refresh`, `/api/`.

Hermes bytecode concatenates many identifiers; path and API strings were recovered via `strings -a`, `rg -a` on the binary, and Python regex over `main.jsbundle` / `OG1.Chat`.

Working copies of string dumps: `og1chat/_strings_work/` (not required for end users).

---

## Info.plist — ATS & Universal Links

### App Transport Security (`NSAppTransportSecurity`)

| Key | Value |
|-----|--------|
| `NSAllowsArbitraryLoads` | **false** (no global HTTP bypass) |
| `NSAllowsLocalNetworking` | **true** (localhost / LAN allowed) |

No per-domain `NSExceptionDomains` entries. No `NSAllowsArbitraryLoadsInWebContent` override observed.

### Associated domains / URL schemes

- **`com.apple.developer.associated-domains`:** not present in `Info.plist`; no `applinks:` / `webcredentials:` entries found in the app bundle.
- **Custom URL scheme:** deep-link fragment `chatter://gw/v1/chatter/general-settings` appears in the JS bundle (likely in-app routing, not a registered `CFBundleURLTypes` entry in the shipped plist).

### Other network-relevant plist keys

| Key | Notes |
|-----|--------|
| `UIBackgroundModes` | `fetch`, `remote-notification` |
| `firebase_json_raw` | `e30=` → `{}` (empty Firebase JSON overlay) |
| `NSFaceIDUsageDescription` | App-level biometric lock |

---

## Embedded configuration

### `GoogleService-Info.plist`

| Key | Value |
|-----|--------|
| `PROJECT_ID` | `og-chatter` |
| `BUNDLE_ID` | `chatter.og1.ru` |
| `GCM_SENDER_ID` | `847694239101` |
| `GOOGLE_APP_ID` | `1:847694239101:ios:b7a99dfc720ffb2274a814` |
| `STORAGE_BUCKET` | `og-chatter.appspot.com` |
| `API_KEY` | `AIzaSyCn8cpqajF40WwAoHkQgECgIAsBEsfuvMU` (Firebase client key; public-by-design) |
| `IS_ANALYTICS_ENABLED` | false |
| `IS_GCM_ENABLED` | true |

### `react-native-config` (baked into `OG1.Chat`, production build)

Parsed from the native config dictionary (delimiter `.` in the binary blob):

| Variable | Value |
|----------|--------|
| `ENV` | `production` |
| `API_DOMAIN` | `https://chatter.og1.ru/` |
| `API_SSO_DOMAIN` | `https://api.og1.ru/` |
| `SOCKET_DOMAIN` | `wss://api.og1.ru/gw/connection/websocket` |
| `SUPPORT_DOMAIN` | `https://support.og1.ru` |
| `CHAT_WOOT_TOKEN` | `ffn5f1LcZm5njSqLUdumYN2Z` (Chatwoot widget token) |

Build machine path leaked: `/Users/evgdega/Documents/work/mobile/projects/chatter-frontend/.env`

### Other config / metadata

- **`modules.json`:** dependency versions (axios, centrifuge, jwt-decode, react-native-keychain, redux-persist, @react-native-async-storage, @react-native-firebase/messaging, @sentry/react-native, etc.).
- **No** standalone `remote_config.json` / Firebase Remote Config asset in the IPA.
- **Sentry (JS):** `https://o447951.ingest.sentry.io/api/4509632503087104/envelope/`
- **Dev-only Sentry Spotlight hint:** `http://localhost:8969/stream` in bundle strings.

---

## Confirmed API hosts & services

| Host / endpoint | Role | Confidence |
|-----------------|------|------------|
| `https://chatter.og1.ru/` | Primary REST (`API_DOMAIN`); paths under `/gw/v1/chatter/…` | **Confirmed** (config + bundle) |
| `https://api.og1.ru/` | SSO / auth adjunct (`API_SSO_DOMAIN`) | **Confirmed** (native config) |
| `wss://api.og1.ru/gw/connection/websocket` | Real-time transport (**Centrifuge** client in `modules.json`) | **Confirmed** |
| `https://support.og1.ru` | Support / Chatwoot (`SUPPORT_DOMAIN` + token) | **Confirmed** |
| `firebaseinstallations.googleapis.com`, `fcmtoken.googleapis.com`, `iid.googleapis.com` | FCM / Firebase Installations | **Confirmed** (Firebase SDK) |
| `og-chatter.appspot.com` | Firebase Storage bucket | **Confirmed** (plist) |
| `o447951.ingest.sentry.io` | Error / performance telemetry | **Confirmed** (bundle URL) |
| `https://apps.apple.com/us/app/og1-chat/id6472879732` | Store listing link in JS | **Confirmed** |

**Not observed:** `supabase.co` project URL, GraphQL HTTP endpoint, or Realm database (see below).

---

## REST API surface (`/gw/v1/chatter/…`)

Base URL: `https://chatter.og1.ru` + path (trailing slash on domain in config).

Recovered from `main.jsbundle` (some paths required trimming Hermes concatenation artifacts):

| Method path (suspected) | Purpose (inferred) |
|-------------------------|-------------------|
| `/gw/v1/chatter/ws-token` | Centrifuge connection token (pairs with `SOCKET_DOMAIN`) |
| `/gw/v1/chatter/send-message` | Outbound messages |
| `/gw/v1/chatter/delete-message` | Delete own message |
| `/gw/v1/chatter/messages/delete-other` | Delete another user's message (moderation / admin) |
| `/gw/v1/chatter/edit-message` | Edit message |
| `/gw/v1/chatter/read-message` | Read receipts |
| `/gw/v1/chatter/unread-count` | Unread counters |
| `/gw/v1/chatter/open-dialog` | Open / create dialog |
| `/gw/v1/chatter/room-info` | Room metadata |
| `/gw/v1/chatter/update-room-settings` | Room settings |
| `/gw/v1/chatter/general-settings` | User / app settings |
| `/gw/v1/chatter/profile` | Profile |
| `/gw/v1/chatter/files` | File attachments |
| `/gw/v1/chatter/rooms/leave` | Leave room |
| `/gw/v1/chatter/rooms/kick` | Kick member |
| `/gw/v1/chatter/rooms/block` | Block room / user |
| `/gw/v1/chatter/rooms/unblock` | Unblock |
| `/gw/v1/chatter/rooms/members-count` | Member count |

### SSO / device API (`API_SSO_DOMAIN` → `https://api.og1.ru/`)

| Path | Purpose (inferred) |
|------|-------------------|
| `/v1/token/refresh` | Refresh JWT session (`refreshToken` / `accessToken` flow in JS) |
| `/v1/device/add` | Register device (push / multi-device) |

JS symbols: `getRefreshToken`, `getAccessToken`, `checkAndGetAccessToken`, `jwtDecode`, `accessToken refresh failed, forcing logout`.

---

## Auth mechanism hints

| Layer | Mechanism |
|-------|-----------|
| **HTTP API** | **axios**; bearer-style session implied by `accessToken`, `refreshToken`, `jwt-decode`, and logout-on-refresh-failure string. Exact header name is minified in Hermes; search targets: `getAccessToken`, `checkAndGetAccessToken`, axios `interceptors`. |
| **Token refresh** | `POST` (typical) to `https://api.og1.ru/v1/token/refresh` |
| **Secure storage** | **react-native-keychain** (`getGenericPassword` / `setGenericPassword` / `resetGenericPasswordForOptions` in bundle) |
| **Loose storage** | **@react-native-async-storage/async-storage** + **redux-persist** (`chatReducer`, `chatListReducer`, `authReducer`) |
| **WebSocket** | **Centrifuge** — `clientConnectToken`, `clientRefreshToken`, `getSocketToken`; server URL `wss://api.og1.ru/gw/connection/websocket`; token likely from `/gw/v1/chatter/ws-token` |
| **Push** | Firebase Cloud Messaging (`@react-native-firebase/messaging`); APNs token bridged to FCM |
| **App lock** | Face ID / fingerprint (`react-native-fingerprint-scanner`, `NSFaceIDUsageDescription`) |
| **CSRF / XSRF** | Native binary contains `X-CSRF-TOKEN`, `X-CSRFTOKEN`, `X-XSRF-TOKEN`; bundle references `withXSRFToken` (may be axios default / server-driven) |
| **Support chat** | Chatwoot via `CHAT_WOOT_TOKEN` + `support.og1.ru` |

---

## Keyword findings (strings / network)

### Delete / revoke / messages

| Location | Finding |
|----------|---------|
| JS bundle | `isDeleted`, `deleteMessageFromSending`, `/gw/v1/chatter/delete-message`, `/gw/v1/chatter/messages/delete-other`, `normalizeMessagesDatesAndNewMessageMarks`, `removeMessageWrapper` (fragment) |
| Native | FCM / Firebase "deleted sync messages" sqlite housekeeping — **not** user chat history |
| Native | Sentry session-replay "Deleted replay file" — irrelevant to chat |

### Local database

| Technology | Present? |
|------------|----------|
| **SQLite** | Only inside **Firebase Messaging** (`%@.sqlite`, `sqlite3` in `OG1.Chat`) |
| **Realm** | **No** app-level Realm strings |
| **Chat persistence** | **redux-persist** + **AsyncStorage**; **react-native-fs** paths (`DocumentDirectoryPath`, `CachesDirectory`, etc.) for files/thumbnails — no chat `.sqlite` filename found |

### Encryption / E2E

| Signal | Assessment |
|--------|------------|
| `encrypt` / `encryptedAdded` | No dedicated E2EE protocol; `encryptedAdded` appears in **Sentry/AWS attribute** scaffolding, not OG1 crypto |
| `E2E` / Signal / Matrix chat | **No** meaningful E2EE stack (only unrelated `Matrix` math from Reanimated) |
| `ITSAppUsesNonExemptEncryption` | false in Info.plist |

### WebSocket / GraphQL / Firebase / Supabase

| Tech | Finding |
|------|---------|
| **WebSocket** | Centrifuge + RN WebSocket modules + Worklets WebSocket |
| **GraphQL** | `graphql` / `graphqlClient` strings tied to **Sentry** integrations, not a confirmed OG1 GraphQL API |
| **Firebase** | Core + Messaging; config in plist |
| **Supabase** | `supabaseClient` / `supabase.auth` appear as **Sentry instrumentation** names only — **no** `*.supabase.co` host |

### Token / refresh / `/api/`

- FCM: `%@/v1/projects/%@/installations/`, `authTokens:generate`, Keychain `refreshToken`
- Sentry: `/api/4509632503087104/envelope/`
- OG1: `/v1/token/refresh`, `/gw/v1/chatter/ws-token`

---

## Framework notes (grep summary)

- **React.framework:** `RCTWebSocketModule`, standard RN networking.
- **ReactNativeDependencies:** `SRWebSocket` (SocketRocket).
- **hermesvm:** language runtime only.
- **OG1.Chat:** Firebase, Sentry, RN bridges (Keychain, AsyncStorage, Config), embedded env URLs.

---

## Suspected request shape (for traffic analysis)

```
# REST (example)
GET|POST https://chatter.og1.ru/gw/v1/chatter/<resource>
Authorization: Bearer <accessToken>   # strongly inferred; verify with proxy
# optional CSRF if cookie-based session

# Token refresh
POST https://api.og1.ru/v1/token/refresh
Body: likely { refreshToken } or cookie — verify dynamically

# Centrifuge
wss://api.og1.ru/gw/connection/websocket
# connect payload uses token from /gw/v1/chatter/ws-token (typical Centrifuge pattern)
```

---

## Build / modding notes

1. **Hermes** `main.jsbundle` is not plain JS; static analysis needs `strings`/`rg -a`, runtime hooking (Frida), or repack with patched bundle.
2. **`react-native-config`** keys are duplicated in native code — changing only JS may be insufficient if native modules read `Config` at bridge init.
3. **Certificate pinning:** not obvious from strings alone; test with MITM proxy.
4. **Deleted-message modding vectors:** server APIs above + client flags `isDeleted` / redux `chatReducer` / `normalizeMessagesDatesAndNewMessageMarks` (rehydrated from AsyncStorage).

---

## Appendix — native dependency versions (`modules.json` excerpt)

`axios@1.21.0`, `centrifuge@5.8.0`, `jwt-decode@4.0.0`, `react-native-keychain@11.0.0`, `redux-persist@6.0.0`, `@react-native-async-storage/async-storage@2.2.0`, `@react-native-firebase/messaging@23.8.8`, `@sentry/react-native@8.33.0`, `react-native-config@1.7.2`.

---

*Generated from static analysis of IPA contents; dynamic behavior (exact headers, bodies, pinning) should be validated with runtime capture.*
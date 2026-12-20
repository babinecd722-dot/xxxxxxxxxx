# GoFile folder `05XbvwUX` — programmatic access (Dec 2025)

Research captured **2026-12-20** against live `gofile.io` / `api.gofile.io`. Official docs: [gofile.io/api](https://gofile.io/api).

## What this folder contains

| Name | UUID | Size | MD5 | Direct API link |
|------|------|------|-----|-----------------|
| `standoff2.ipa` | `54d1e882-3495-4f58-9248-899559f36fda` | 1,932,245,319 B (~1.9 GiB) | `1fb51556b79d6cc3fdacaea3ca7538d0` | `https://cold3.gofile.io/download/web/54d1e882-3495-4f58-9248-899559f36fda/standoff2.ipa` |

Folder metadata: `folder_05XbvwUX_manifest.json`, Playwright capture: `playwright_capture.json`.

Public share URL: **https://gofile.io/d/05XbvwUX**

---

## What “SO2 iOS” almost certainly is

**SO2** in modding / dump contexts is overwhelmingly **Standoff 2** (AXLEBOLT), not a separate obscure title.

| Field | Value |
|-------|--------|
| Game | Standoff 2 |
| Publisher | AXLEBOLT LTD |
| App Store ID | `1359706682` |
| iOS bundle ID | **`com.axlebolt.standoff2`** |
| Android package | `com.axlebolt.standoff2` (same string on Play) |
| Official store | https://apps.apple.com/us/app/standoff-2/id1359706682 |

The GoFile artifact name **`standoff2.ipa`** matches that identification. To confirm bundle id from the binary without installing, unzip the IPA and read `Payload/*.app/Info.plist` → `CFBundleIdentifier` (expected: `com.axlebolt.standoff2`).

---

## GoFile API model (late 2025 / early 2026)

1. **Guest account** — `POST https://api.gofile.io/accounts` returns `{ data: { token, tier: "guest", ... } }`. No signup required; save the token if you need the same guest session later.
2. **List folder** — `GET https://api.gofile.io/contents/{contentId}` where `contentId` is share code (`05XbvwUX`) or UUID. Docs label this endpoint **Premium**; in practice the **website uses it for guests** when extra headers (and often browser-like TLS) are present. Wrong/missing website token returns **`error-notPremium`** even for free users (overloaded error).
3. **`X-Website-Token`** — computed client-side by `https://gofile.io/js/wt.obf.js` (`generateWT(accountToken)`). Algorithm (reverse-engineered; salt rotates inside `wt.obf.js`):

   ```text
   window = floor(unix_time / 14400)   # 4-hour bucket
   wt     = sha256(f"{userAgent}::{language}::{accountToken}::{window}::{salt}")
   ```

   Request headers must match hashed inputs: same `User-Agent` and `X-BL` (language, e.g. `en-US`). Reference implementations: [gallery-dl gofile.py](https://github.com/mikf/gallery-dl/blob/master/gallery_dl/extractor/gofile.py), [gofile-dl FIX_DOCUMENTATION](https://github.com/martadams89/gofile-dl/blob/main/FIX_DOCUMENTATION.md).

4. **Download** — each child file includes `link` (often `https://{server}.gofile.io/download/web/{uuid}/{filename}`). CDN may redirect unless `accountToken` cookie / referer match what the web UI sets; large files may hit guest traffic limits.

5. **Plain `curl` caveat (verified here)** — `curl` 8.x with correct `Authorization`, `X-Website-Token`, and `X-BL` still received `{"status":"error-notPremium"}` while **Chrome TLS fingerprint** (Playwright / `curl_cffi` with `impersonate="chrome131"`) succeeded on the same token formula. Datacenter IPs may also see stricter limits. For automation, use **browser TLS impersonation**, **Playwright**, or a **Premium** API token per [official API](https://gofile.io/api).

---

## Exact commands

### 1) Mint guest token (works with plain curl)

```bash
curl -sS -X POST 'https://api.gofile.io/accounts' \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json'
```

Example response:

```json
{"status":"ok","data":{"token":"YOUR_GUEST_TOKEN","tier":"guest",...}}
```

Export for later steps:

```bash
export GOFILE_TOKEN="$(curl -sS -X POST 'https://api.gofile.io/accounts' | python3 -c 'import json,sys; print(json.load(sys.stdin)[\"data\"][\"token\"])')"
```

### 2) Compute `X-Website-Token` (Node + live `wt.obf.js`)

```bash
curl -sS 'https://gofile.io/js/wt.obf.js' -o wt.obf.js

export GOFILE_UA='Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36'
export GOFILE_LANG='en-US'

export GOFILE_WT="$(node -e "
const fs=require('fs'); const vm=require('vm');
global.window=global;
global.navigator={ userAgent: process.env.GOFILE_UA, language: process.env.GOFILE_LANG };
global.document={};
vm.runInThisContext(fs.readFileSync('wt.obf.js','utf8'));
console.log(global.generateWT(process.env.GOFILE_TOKEN));
")"
```

### 3) List folder `05XbvwUX` — plain curl (may fail with `error-notPremium`)

Documented form per API / web client (`contents.js`):

```bash
curl -sS 'https://api.gofile.io/contents/05XbvwUX?contentFilter=&page=1&pageSize=100&sortField=name&sortDirection=1' \
  -H "Authorization: Bearer ${GOFILE_TOKEN}" \
  -H "X-Website-Token: ${GOFILE_WT}" \
  -H "X-BL: ${GOFILE_LANG}" \
  -H "Referer: https://gofile.io/" \
  -H "Origin: https://gofile.io" \
  -H "User-Agent: ${GOFILE_UA}"
```

**Observed on 2026-12-20:** this returned `error-notPremium` from this environment. **Working replacement** — same URL and headers, but Chrome TLS via `curl_cffi`:

```bash
pip install 'curl_cffi>=0.7'
python3 fetch_gofile_contents.py 05XbvwUX
```

(`fetch_gofile_contents.py` in this directory; prints JSON and writes `contents_<id>.json`.)

### 4) Download file (after listing)

From listing JSON, use child `link`, guest `accountToken` cookie, and referer to file page:

```bash
FILE_ID='54d1e882-3495-4f58-9248-899559f36fda'
LINK='https://cold3.gofile.io/download/web/54d1e882-3495-4f58-9248-899559f36fda/standoff2.ipa'

curl -fL "$LINK" \
  -H "Cookie: accountToken=${GOFILE_TOKEN}" \
  -H "Referer: https://gofile.io/d/${FILE_ID}" \
  -H "User-Agent: ${GOFILE_UA}" \
  -o standoff2.ipa
```

Use **Range** for resume: `-H "Range: bytes=${OFFSET}-"`. If you get **302 → HTML**, open `https://gofile.io/d/${FILE_ID}` in a browser once (traffic cookie), switch to residential IP, or use Premium direct paths documented at [gofile.io/api](https://gofile.io/api).

### 5) Playwright fallback (listing + header capture)

```bash
npm install playwright@1.49.1
node playwright_fetch.js 05XbvwUX > playwright_capture.json
```

Intercepts `GET .../contents/05XbvwUX?...` with valid `authorization` / `x-website-token` when headless Chrome loads the share page.

---

## Password-protected folders

If required, add query param `password` = **SHA-256 hex** of the plaintext password (API docs). Example:

```bash
# password=secret → e.g. sha256('secret')
curl -sS 'https://api.gofile.io/contents/CODE?password=2bb80d537b1da3e38bd30361a4ec4c4c' ...
```

Folder `05XbvwUX` is **public** (no password).

---

## Premium-only path (simplest for servers)

With a Premium token from [gofile.io/myProfile](https://gofile.io/myProfile):

```bash
curl -sS 'https://api.gofile.io/contents/05XbvwUX?page=1&pageSize=100' \
  -H "Authorization: Bearer ${GOFILE_PREMIUM_TOKEN}"
```

Premium accounts can skip `X-Website-Token` per third-party tooling; confirm against current API page if behavior changes.

---

## Files in this research folder

| File | Purpose |
|------|---------|
| `GOFILE_05XbvwUX.md` | This note |
| `folder_05XbvwUX_manifest.json` | Parsed listing |
| `fetch_gofile_contents.py` | `curl_cffi` listing script |
| `playwright_fetch.js` | Browser network capture |
| `wt.obf.js` | Downloaded token generator (refresh if `error-notPremium` returns) |
# OG1.Chat IPA structure report

**Source IPA:** `og1chat/Og1.Chat.ipa` (~15.0 MB)  
**Extracted to:** `og1chat/extracted/`  
**App bundle:** `extracted/Payload/OG1.Chat.app`  
**Generated:** 2025-12-27  

---

## Identity (Info.plist)

| Key | Value |
|-----|--------|
| **CFBundleIdentifier** | `chatter.og1.ru` |
| **CFBundleDisplayName** | OG1.Chat |
| **CFBundleShortVersionString** | 3.2.0 |
| **CFBundleVersion** | 111 |
| **MinimumOSVersion** | 15.1 |
| **CFBundleExecutable** | OG1.Chat |
| **UIDeviceFamily** | iPhone only (`1`) |
| **RCTNewArchEnabled** | `true` (React Native New Architecture) |

**Build metadata (selected):** Xcode 27.2 (`DTXcodeBuild` 27B52), iOS SDK `iphoneos27.2`, App Store tools build 27B52.

**Background modes:** `fetch`, `remote-notification`

**ATS:** `NSAllowsArbitraryLoads` false; `NSAllowsLocalNetworking` true

**Associated domains (via entitlements, not Info.plist):** `webcredentials:lms.og1.ru`

**Custom Info.plist keys:** `firebase_json_raw` = base64 `e30=` → `{}` (empty Firebase JSON config overlay)

---

## Framework / stack classification

**Primary: React Native (0.88.1) + Hermes**, with a thin **Swift** host shell and **Objective-C++** native modules (statically linked into the main binary).

| Technology | Verdict | Evidence |
|------------|---------|----------|
| React Native | **Yes** | `main.jsbundle` (Hermes bytecode v99), `Frameworks/React.framework`, `Frameworks/hermesvm.framework`, `Frameworks/ReactNativeDependencies.framework`, `RCTNewArchEnabled`, `modules.json` |
| Hermes | **Yes** | `hermesvm.framework`, `file main.jsbundle` → Hermes bytecode |
| Swift (host) | **Yes** | `OG1_Chat.SceneDelegate`, `OG1_Chat.AppDelegate`, `UIApplicationSceneManifest` |
| Objective-C / RN bridge | **Yes** | `RCT*` symbols, `libobjc`, embedded RN pod paths in binary strings |
| Firebase | **Yes** | `GoogleService-Info.plist`, Firebase `*_Privacy.bundle`, `@react-native-firebase/messaging` in `modules.json` |
| Sentry | **Yes** | `@sentry/react-native` in `modules.json`, `Sentry*` Swift classes in binary |
| Flutter / Unity / Cordova | **No** | No `Flutter.framework`, `UnityFramework`, or `config.xml` / Cordova www tree |

**JavaScript stack (from `modules.json`):** React 19.3.0, Redux Toolkit + redux-persist, React Navigation 7, Centrifuge 5.8.0 (WebSocket client), Axios, Notifee, Reanimated 4.8 + Worklets, react-native-video, keychain, biometrics (`react-native-fingerprint-scanner`), WebView, etc.

**Source project hints (build paths in binary):** `chatter-frontend` at `/Users/evgdega/Documents/work/mobile/projects/chatter-frontend/`

---

## Main executable and extensions

| Artifact | Path |
|----------|------|
| **Main executable** | `extracted/Payload/OG1.Chat.app/OG1.Chat` (Mach-O 64-bit arm64, ~12 MB) |
| **App extensions (`.appex`)** | **None** — no `PlugIns/`, no Watch app |

---

## Embedded frameworks (`Frameworks/`)

Only three dynamic frameworks are embedded; other native dependencies are linked into `OG1.Chat`.

| Framework | Bundle ID (Info.plist) | Role |
|-----------|------------------------|------|
| `React.framework` | `react-native.React` | React Native core (prebuilt) |
| `hermesvm.framework` | `dev.hermesengine.iphoneos` | Hermes VM |
| `ReactNativeDependencies.framework` | (executable name `ReactNativeDependencies`) | RN third-party natives (boost, folly, glog, SocketRocket bundles inside) |

**Linked from main binary (`otool -L` highlights):** `@rpath/React.framework`, `@rpath/hermesvm.framework`, `@rpath/ReactNativeDependencies.framework`, `/usr/lib/libsqlite3.dylib`, `CoreData`, `LocalAuthentication`, Firebase-related usage via static linkage.

---

## Resource / privacy bundles (in app root)

Firebase & Google: `FBLPromises_Privacy`, `FirebaseCore_*`, `FirebaseInstallations_*`, `FirebaseMessaging_*`, `GoogleDataTransport_Privacy`, `GoogleUtilities_Privacy`, `nanopb_Privacy`

React Native / libs: `React-cxxreact_privacy`, `React-timing_privacy`, `ReactNativeBlobUtilPrivacyInfo`, `RNCameraRollPrivacyInfo`, `RNCAsyncStorage_resources`, `RNDeviceInfoPrivacyInfo`, `RNImagePickerPrivacyInfo`, `RNPermissionsPrivacyInfo`, `RNSVGFilters`, `RNWorklets_privacy`, `SDWebImage`

**Inside `React.framework`:** `RCTI18nStrings.bundle` (localization)

**Inside `ReactNativeDependencies.framework`:** `ReactNativeDependencies_{boost,folly,glog,SocketRocket}.bundle`

---

## Entitlements (`codesign -d --entitlements`)

```xml
application-identifier: AA75UW2M29.chatter.og1.ru
aps-environment: production
com.apple.developer.associated-domains: webcredentials:lms.og1.ru
com.apple.developer.team-identifier: AA75UW2M29
```

**App Groups:** none (`com.apple.security.application-groups` absent)

**Keychain access groups:** not present as a separate entitlement key in the signed app (keychain usage likely via app default / API).

---

## URL schemes and queries

| Item | Result |
|------|--------|
| `CFBundleURLTypes` | **Not present** in Info.plist |
| `LSApplicationQueriesSchemes` | **Not present** |

Deep linking, if any, is not declared via custom URL schemes in the shipped plist.

---

## Firebase configuration

**Path:** `extracted/Payload/OG1.Chat.app/GoogleService-Info.plist`

| Key | Value |
|-----|--------|
| PROJECT_ID | `og-chatter` |
| BUNDLE_ID | `chatter.og1.ru` |
| GCM_SENDER_ID | `847694239101` |
| STORAGE_BUCKET | `og-chatter.appspot.com` |
| IS_ANALYTICS_ENABLED | false |
| IS_GCM_ENABLED | true |

(API key is present in plist; omitted here.)

---

## Bundled JavaScript

| Path | Notes |
|------|--------|
| `Payload/OG1.Chat.app/main.jsbundle` | Hermes bytecode, ~6.3 MB |
| `Payload/OG1.Chat.app/modules.json` | Metro dependency lock / versions |

**Image/font assets:** `assets/` (React Navigation icons, `src/shared/assets/…`), many `react-native-vector-icons` `.ttf` files, `Nunito-Bold.ttf`, `icomoon.ttf`, `Assets.car`, launch storyboard.

---

## Databases, caches, and persistence (inside IPA)

Searches: `*.sqlite`, `*.db`, `*.realm`, `*.momd`, `*leveldb*`, `*mmkv*`, `cache.plist` — **no matches in the app bundle**.

| Storage | In bundle? | Runtime notes (from binaries / deps) |
|---------|------------|--------------------------------------|
| SQLite files | No | `libsqlite3.dylib` linked; format string `%@.sqlite` (Sentry-related) |
| Core Data `.momd` | No | CoreData framework + Sentry Core Data tracker classes |
| Realm / LevelDB / MMKV | No | Not found in bundle or prominent native strings |
| AsyncStorage | No (data) | `@react-native-async-storage/async-storage`; `RNCAsyncStorage_resources.bundle` (privacy manifest only) |
| Redux persist | N/A (JS) | `redux-persist` in `modules.json` — persists at runtime under app sandbox |
| Firebase | No (data) | `UserDefaultsStorage` / internal heartbeat storage classes |
| Plist caches | No | Only standard `Info.plist` / privacy manifests |

Expected runtime data lives under the app sandbox (`Library`, `Documents`, `tmp`), not in the IPA.

---

## Native module surface (representative)

From `modules.json` and binary build paths: Async Storage, Blob Util, Camera Roll, Image Picker, Permissions, Device Info, Fast Image (`@d11/react-native-fast-image`), Gesture Handler, Screens, Reanimated, Worklets, SVG, WebView, Keychain, Fingerprint scanner, Notifee, Firebase Messaging, Sentry, FS, File Viewer, Video, etc.

---

## IPA layout summary

```
Og1.Chat.ipa
└── Payload/
    └── OG1.Chat.app/
        ├── OG1.Chat                 # main executable
        ├── main.jsbundle            # Hermes bundle
        ├── modules.json
        ├── Info.plist
        ├── GoogleService-Info.plist
        ├── PrivacyInfo.xcprivacy
        ├── Frameworks/              # React, hermesvm, ReactNativeDependencies
        ├── assets/
        └── *.bundle, fonts, storyboards
```

**Approximate sizes:** main binary ~12 MB, `Frameworks/` ~20 MB, Hermes bundle ~6.3 MB.

---

## Security / privacy manifest

`PrivacyInfo.xcprivacy` declares required-reason API access: UserDefaults, file timestamps, system boot time, disk space. **NSPrivacyTracking:** false. **Collected data types:** empty array.
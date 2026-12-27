/**
 * OG1.Chat (chatter.og1.ru) — Frida 16+ research hooks
 * Usage (jailbreak): frida -U -f chatter.og1.ru -l og1_hooks.js --no-pause
 *
 * NOT verified on device in CI. Adjust class names if RN New Arch differs.
 */

'use strict';

const CFG = {
  logAsyncStorage: true,
  logHttpUrls: true,
  urlSubstrings: ['chatter.og1.ru', 'api.og1.ru', '/gw/v1/chatter'],
};

function safeJson(s) {
  try {
    return JSON.stringify(s);
  } catch (_) {
    return String(s);
  }
}

if (CFG.logAsyncStorage) {
  // RCTAsyncStorage (Old Arch module name; may differ on New Arch)
  const tryHookAsync = () => {
    const cls = ObjC.classes.RNCAsyncStorage;
    if (!cls) {
      console.log('[og1] RNCAsyncStorage not found — try TurboModule path');
      return;
    }
    const setItem = cls['- setItem:value:resolver:rejecter:'];
    if (setItem) {
      Interceptor.attach(setItem.implementation, {
        onEnter(args) {
          const key = ObjC.Object(args[2]).toString();
          const val = ObjC.Object(args[3]).toString();
          if (key.indexOf('persist') !== -1 || val.indexOf('is_deleted') !== -1) {
            console.log('[og1][AsyncStorage set]', key, val.substring(0, 500));
          }
        },
      });
    }
    const multiGet = cls['- multiGet:callback:'];
    if (multiGet) {
      Interceptor.attach(multiGet.implementation, {
        onEnter(args) {
          const keys = ObjC.Object(args[2]).toString();
          console.log('[og1][AsyncStorage multiGet]', keys);
        },
      });
    }
    console.log('[og1] RNCAsyncStorage hooks installed');
  };
  if (ObjC.available) tryHookAsync();
}

if (CFG.logHttpUrls && ObjC.available) {
  // Generic NSURLSession dataTask logging
  const NSURLSession = ObjC.classes.NSURLSession;
  if (NSURLSession) {
    const method = NSURLSession['- dataTaskWithRequest:completionHandler:'];
    if (method) {
      Interceptor.attach(method.implementation, {
        onEnter(args) {
          const req = ObjC.Object(args[2]);
          const url = req.URL().absoluteString().toString();
          if (CFG.urlSubstrings.some((s) => url.indexOf(s) !== -1)) {
            console.log('[og1][HTTP]', req.HTTPMethod().toString(), url);
            const body = req.HTTPBody();
            if (body && !body.isNull()) {
              const len = body.length();
              if (len > 0 && len < 8192) {
                const bytes = Memory.readByteArray(body.bytes(), len);
                console.log('[og1][HTTP body]', bytes);
              }
            }
          }
        },
      });
      console.log('[og1] NSURLSession hook installed');
    }
  }
}

// Hermes: log when JS prints strings containing delete markers (if app logs to NSLog)
if (ObjC.available) {
  const NSLog = Module.findExportByName('Foundation', 'NSLog');
  if (NSLog) {
    Interceptor.attach(NSLog, {
      onEnter(args) {
        try {
          const fmt = ObjC.Object(args[0]).toString();
          if (
            fmt.indexOf('delete') !== -1 ||
            fmt.indexOf('is_deleted') !== -1 ||
            fmt.indexOf('markMessage') !== -1
          ) {
            console.log('[og1][NSLog]', fmt);
          }
        } catch (_) {}
      },
    });
  }
}

console.log('[og1] og1_hooks.js loaded', safeJson(CFG));
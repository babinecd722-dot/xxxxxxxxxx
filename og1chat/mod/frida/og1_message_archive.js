/**
 * OG1.Chat message archive — log HTTP JSON for chatter API to Documents/og1_archive.jsonl
 * Requires jailbreak + frida-server. Not verified on device.
 *
 * frida -U -f chatter.og1.ru -l og1_message_archive.js --no-pause
 */

'use strict';

const OUT = '/var/mobile/Containers/Data/Application/REPLACE_UUID/Documents/og1_archive.jsonl';
// Set OG1_ARCHIVE_PATH env or edit after first launch (Documents path is per-install).

function appendLine(line) {
  const path = (globalThis.OG1_ARCHIVE_PATH || OUT).toString();
  try {
    const NSData = ObjC.classes.NSData;
    const NSString = ObjC.classes.NSString;
    const NSFileManager = ObjC.classes.NSFileManager;
    const lineStr = NSString.stringWithString_(line + '\n');
    const data = lineStr.dataUsingEncoding_(4); // NSUTF8
    const fm = NSFileManager.defaultManager();
    if (fm.fileExistsAtPath_(path)) {
      const handle = ObjC.classes.NSFileHandle.fileHandleForWritingAtPath_(path);
      handle.seekToEndOfFile();
      handle.writeData_(data);
      handle.closeFile();
    } else {
      data.writeToFile_atomically_(path, true);
    }
  } catch (e) {
    console.log('[og1-archive] write failed', e);
  }
}

function logHttp(url, method, bodyPtr) {
  const u = url.toString();
  if (u.indexOf('chatter.og1.ru') === -1 && u.indexOf('/gw/v1/chatter') === -1) return;
  let body = '';
  if (bodyPtr && !bodyPtr.isNull()) {
    const len = bodyPtr.length();
    if (len > 0 && len < 256 * 1024) {
      body = Memory.readUtf8String(bodyPtr.bytes(), len);
    }
  }
  const entry = JSON.stringify({
    ts: Date.now(),
    method: method.toString(),
    url: u,
    body: body,
  });
  console.log('[og1-archive]', entry.substring(0, 300));
  appendLine(entry);
}

if (ObjC.available) {
  const session = ObjC.classes.NSURLSession;
  const m = session['- dataTaskWithRequest:completionHandler:'];
  if (m) {
    Interceptor.attach(m.implementation, {
      onEnter(args) {
        const req = ObjC.Object(args[2]);
        logHttp(req.URL().absoluteString(), req.HTTPMethod(), req.HTTPBody());
      },
    });
    console.log('[og1-archive] NSURLSession hook ready');
  }
}
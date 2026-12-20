#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <substrate_shim.h>

// Fast static IMPs (no blocks — avoids heap + retain traffic on every call).
static BOOL YTPB_ReturnYES(id self, SEL _cmd) {
    (void)self;
    (void)_cmd;
    return YES;
}

static BOOL YTPB_ReturnNO(id self, SEL _cmd) {
    (void)self;
    (void)_cmd;
    return NO;
}

static BOOL YTPB_ReturnYESPin(id self, SEL _cmd, NSString *pin) {
    (void)self;
    (void)_cmd;
    (void)pin;
    return YES;
}

static double YTPB_ReturnZeroDouble(id self, SEL _cmd) {
    (void)self;
    (void)_cmd;
    return 0.0;
}

static void YTPB_ReturnVoid(id self, SEL _cmd) {
    (void)self;
    (void)_cmd;
}

static void YTPB_ReturnVoidPinHandler(id self, SEL _cmd, NSString *msg, id unlockHandler, id closeHandler) {
    (void)self;
    (void)_cmd;
    (void)msg;
    (void)unlockHandler;
    (void)closeHandler;
}

static void YTPB_ReturnVoidTitleMsg(id self, SEL _cmd, NSString *title, NSString *msg) {
    (void)self;
    (void)_cmd;
    (void)title;
    (void)msg;
}

static void YTPB_HookReplace(Class cls, SEL sel, IMP imp) {
    if (!cls || !sel || !imp) {
        return;
    }
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) {
        m = class_getClassMethod(cls, sel);
    }
    if (m) {
        MSHookMessageEx(cls, sel, imp, NULL);
    }
}

static void YTPB_ApplyFeatureDefaults(void) {
    static const char *kKeys[] = {
        "FEsubscriptions", "FEshorts", "FEuploads", "FEwhat_to_watch", "FElibrary",
    };
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    for (size_t i = 0; i < sizeof(kKeys) / sizeof(kKeys[0]); i++) {
        NSString *key = @(kKeys[i]);
        if (![defs boolForKey:key]) {
            [defs setBool:YES forKey:key];
        }
    }
    [defs removeObjectForKey:@"parentalURL"];
}

static void YTPB_HookParentalManager(void) {
    Class parental = objc_getClass("ParentalManager");
    if (!parental) {
        return;
    }

    YTPB_HookReplace(parental, @selector(isUnlocked), (IMP)YTPB_ReturnYES);
    YTPB_HookReplace(parental, @selector(needsUnlock), (IMP)YTPB_ReturnNO);
    YTPB_HookReplace(parental, @selector(isEnabled), (IMP)YTPB_ReturnYES);
    YTPB_HookReplace(parental, @selector(restrictsContent), (IMP)YTPB_ReturnNO);
    YTPB_HookReplace(parental, @selector(isValidPin:), (IMP)YTPB_ReturnYESPin);
    YTPB_HookReplace(parental, @selector(verifyPin:), (IMP)YTPB_ReturnYESPin);
    YTPB_HookReplace(parental, @selector(lockoutRemaining), (IMP)YTPB_ReturnZeroDouble);

    YTPB_HookReplace(parental, @selector(refreshLockout), (IMP)YTPB_ReturnVoid);
    YTPB_HookReplace(parental, @selector(showBlockWithTitle:message:), (IMP)YTPB_ReturnVoidTitleMsg);
    YTPB_HookReplace(parental, @selector(showBlockWithMessage:unlockHandler:closeHandler:),
                     (IMP)YTPB_ReturnVoidPinHandler);
}

static void YTPB_HookDonationNags(void) {
    Class cls = objc_getClass("YTPDonationView");
    if (!cls) {
        return;
    }
    YTPB_HookReplace(cls, @selector(showDonationSheet), (IMP)YTPB_ReturnVoid);
    YTPB_HookReplace(cls, @selector(showDonationReminder:), (IMP)YTPB_ReturnVoid);
}

static void YTPBypassInstall(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        YTPB_ApplyFeatureDefaults();
        YTPB_HookParentalManager();
        YTPB_HookDonationNags();
#ifdef YTPB_DEBUG
        NSLog(@"[YTPBypass] install complete (ParentalManager=%p)", objc_getClass("ParentalManager"));
#endif
    });
}

@interface YTPBypassLoader : NSObject
@end

@implementation YTPBypassLoader
+ (void)load {
    YTPBypassInstall();
}
@end
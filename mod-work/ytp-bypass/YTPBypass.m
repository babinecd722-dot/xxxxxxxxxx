#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <substrate_shim.h>

static BOOL YTPB_HookBool(Class cls, SEL sel, BOOL value) {
    if (!cls || !sel) {
        return NO;
    }
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) {
        m = class_getClassMethod(cls, sel);
    }
    if (!m) {
        return NO;
    }
    IMP hook = imp_implementationWithBlock(^BOOL(id _self) {
        (void)_self;
        return value;
    });
    MSHookMessageEx(cls, sel, hook, NULL);
    return YES;
}

static BOOL YTPB_HookBoolArg(Class cls, SEL sel, BOOL value) {
    if (!cls || !sel) {
        return NO;
    }
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) {
        return NO;
    }
    IMP hook = imp_implementationWithBlock(^BOOL(id _self, NSString *pin) {
        (void)_self;
        (void)pin;
        return value;
    });
    MSHookMessageEx(cls, sel, hook, NULL);
    return YES;
}

static BOOL YTPB_HookDoubleZero(Class cls, SEL sel) {
    if (!cls || !sel) {
        return NO;
    }
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) {
        return NO;
    }
    IMP hook = imp_implementationWithBlock(^double(id _self) {
        (void)_self;
        return 0.0;
    });
    MSHookMessageEx(cls, sel, hook, NULL);
    return YES;
}

static BOOL YTPB_HookVoid(Class cls, SEL sel) {
    if (!cls || !sel) {
        return NO;
    }
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) {
        m = class_getClassMethod(cls, sel);
    }
    if (!m) {
        return NO;
    }
    IMP hook = imp_implementationWithBlock(^void(id _self) {
        (void)_self;
    });
    MSHookMessageEx(cls, sel, hook, NULL);
    return YES;
}

static void YTPB_ApplyFeatureDefaults(void) {
    NSUserDefaults *defs = [NSUserDefaults standardUserDefaults];
    NSArray<NSString *> *keys = @[
        @"FEsubscriptions",
        @"FEshorts",
        @"FEuploads",
        @"FEwhat_to_watch",
        @"FElibrary",
    ];
    for (NSString *key in keys) {
        [defs setBool:YES forKey:key];
        [defs setObject:@YES forKey:key];
    }
    [defs removeObjectForKey:@"parentalURL"];
    [defs synchronize];
}

static void YTPB_HookParentalManager(void) {
    Class parental = objc_getClass("ParentalManager");
    if (!parental) {
        return;
    }

    YTPB_HookBool(parental, @selector(isUnlocked), YES);
    YTPB_HookBool(parental, @selector(needsUnlock), NO);
    YTPB_HookBool(parental, @selector(isEnabled), YES);
    YTPB_HookBool(parental, @selector(restrictsContent), NO);
    YTPB_HookBool(parental, @selector(isValidPin:), YES);
    YTPB_HookBoolArg(parental, @selector(verifyPin:), YES);
    YTPB_HookDoubleZero(parental, @selector(lockoutRemaining));

    YTPB_HookVoid(parental, @selector(refreshLockout));
    YTPB_HookVoid(parental, @selector(showBlockWithTitle:message:));
    YTPB_HookVoid(parental, @selector(showBlockWithMessage:unlockHandler:closeHandler:));
}

static void YTPB_HookDonationNags(void) {
    Class cls = objc_getClass("YTPDonationView");
    if (cls) {
        YTPB_HookVoid(cls, @selector(showDonationSheet));
        YTPB_HookVoid(cls, @selector(showDonationReminder:));
    }
}

static void YTPBypassInstall(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        YTPB_ApplyFeatureDefaults();
        YTPB_HookParentalManager();
        YTPB_HookDonationNags();
    });
}

@interface YTPBypassLoader : NSObject
@end

@implementation YTPBypassLoader
+ (void)load {
    YTPBypassInstall();
}
@end

__attribute__((constructor(0))) static void YTPBypassInit(void) {
    YTPBypassInstall();
}
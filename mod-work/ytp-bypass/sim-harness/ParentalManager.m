#import <Foundation/Foundation.h>

@interface ParentalManager : NSObject
+ (instancetype)sharedManager;
- (BOOL)isUnlocked;
- (BOOL)needsUnlock;
- (BOOL)isEnabled;
- (BOOL)restrictsContent;
- (BOOL)isValidPin:(NSString *)pin;
- (BOOL)verifyPin:(NSString *)pin;
- (double)lockoutRemaining;
- (void)refreshLockout;
- (void)showBlockWithTitle:(NSString *)t message:(NSString *)m;
- (void)showBlockWithMessage:(NSString *)m unlockHandler:(id)u closeHandler:(id)c;
@end

@implementation ParentalManager

+ (instancetype)sharedManager {
    static ParentalManager *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [ParentalManager new]; });
    return s;
}

- (BOOL)isUnlocked { return NO; }
- (BOOL)needsUnlock { return YES; }
- (BOOL)isEnabled { return NO; }
- (BOOL)restrictsContent { return YES; }
- (BOOL)isValidPin:(NSString *)pin {
    (void)pin;
    return NO;
}
- (BOOL)verifyPin:(NSString *)pin {
    (void)pin;
    return NO;
}
- (double)lockoutRemaining { return 120.0; }
- (void)refreshLockout {}
- (void)showBlockWithTitle:(NSString *)t message:(NSString *)m {
    (void)t;
    (void)m;
}
- (void)showBlockWithMessage:(NSString *)m unlockHandler:(id)u closeHandler:(id)c {
    (void)m;
    (void)u;
    (void)c;
}

@end
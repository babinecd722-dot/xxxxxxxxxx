#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <objc/runtime.h>

@interface ParentalManager : NSObject
+ (instancetype)sharedManager;
- (BOOL)isUnlocked;
- (BOOL)needsUnlock;
- (BOOL)isEnabled;
- (BOOL)restrictsContent;
- (BOOL)isValidPin:(NSString *)pin;
- (BOOL)verifyPin:(NSString *)pin;
- (double)lockoutRemaining;
@end

static BOOL runChecks(void) {
    ParentalManager *mgr = [ParentalManager sharedManager];
    BOOL ok = YES;
    ok = ok && [mgr isUnlocked];
    ok = ok && ![mgr needsUnlock];
    ok = ok && [mgr isEnabled];
    ok = ok && ![mgr restrictsContent];
    ok = ok && [mgr isValidPin:@"0000"];
    ok = ok && [mgr verifyPin:@"0000"];
    ok = ok && ([mgr lockoutRemaining] < 0.01);
    return ok;
}

int main(int argc, char **argv) {
    (void)argc;
    const char *bypassPath = argv[1];
    if (!bypassPath) {
        fprintf(stderr, "usage: sim-harness <YTPBypass_sim.dylib>\n");
        return 2;
    }

    Class pmClass = objc_getClass("ParentalManager");
    if (!pmClass) {
        fprintf(stderr, "FAIL: ParentalManager missing before bypass\n");
        return 1;
    }

    if (runChecks()) {
        fprintf(stderr, "FAIL: pre-bypass should be locked\n");
        return 1;
    }

    void *h = dlopen(bypassPath, RTLD_NOW);
    if (!h) {
        fprintf(stderr, "dlopen: %s\n", dlerror());
        return 1;
    }

    if (!runChecks()) {
        fprintf(stderr, "FAIL: post-bypass checks\n");
        return 1;
    }

    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if (![d boolForKey:@"FEsubscriptions"]) {
        fprintf(stderr, "FAIL: FEsubscriptions not set\n");
        return 1;
    }

    // Hot-path timing (hooks should be cheap).
    uint64_t t0 = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    for (int i = 0; i < 200000; i++) {
        (void)[[ParentalManager sharedManager] isUnlocked];
    }
    uint64_t dt = clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - t0;
    NSLog(@"sim-harness OK — 200k isUnlocked in %.2f ms", dt / 1e6);

    return 0;
}
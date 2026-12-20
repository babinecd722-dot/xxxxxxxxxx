#pragma once

#import <objc/runtime.h>

#ifdef __cplusplus
extern "C" {
#endif

void MSHookMessageEx(Class _class, SEL selector, IMP replacement, IMP *result);

#ifdef __cplusplus
}
#endif
#import <objc/runtime.h>

void MSHookMessageEx(Class _class, SEL selector, IMP replacement, IMP *result) {
    if (!_class || !selector || !replacement) {
        return;
    }
    Method method = class_getInstanceMethod(_class, selector);
    if (!method) {
        method = class_getClassMethod(_class, selector);
    }
    if (!method) {
        return;
    }
    if (result) {
        *result = method_getImplementation(method);
    }
    method_setImplementation(method, replacement);
}
// CapCutPro.m — dylib payload for com.lemon.lvoverseas
// Built with: clang -arch arm64 -arch arm64e -miphoneos-version-min=15.0
//             -dynamiclib -framework Foundation -framework UIKit -framework StoreKit

#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <StoreKit/StoreKit.h>

static const NSInteger kFakeExpire = 4102444800; // 2100-01-01 UTC

static BOOL strHasAny(NSString *s, NSArray<NSString *> *arr) {
    if (![s isKindOfClass:[NSString class]] || s.length == 0) return NO;
    NSString *low = s.lowercaseString;
    for (NSString *w in arr) {
        if ([low containsString:w]) return YES;
    }
    return NO;
}

// ---------- StoreKit 1 bypass ----------
static IMP orig_tx_state = NULL;
static NSInteger hook_tx_state(id self, SEL _cmd) {
    return SKPaymentTransactionStatePurchased;
}

static IMP orig_queue_add = NULL;
static void hook_queue_add(id self, SEL _cmd, SKPayment *payment) {
    if (payment) {
        // simulate purchase success to observers
        [[NSNotificationCenter defaultCenter]
            postNotificationName:SKPaymentTransactionStatePurchased
                          object:payment];
    }
    if (orig_queue_add) {
        ((void(*)(id,SEL,id))orig_queue_add)(self, _cmd, payment);
    }
}

static IMP orig_receipt_url = NULL;
static NSURL* hook_receipt_url(id self, SEL _cmd) {
    // ensure a non-nil receipt URL exists
    NSURL *u = orig_receipt_url ? ((NSURL*(*)(id,SEL))orig_receipt_url)(self, _cmd) : nil;
    if (u) return u;
    return [NSURL fileURLWithPath:@"/var/mobile/Media/receipt"];
}

// ---------- CapCut / ByteDance runtime swizzle ----------
static NSArray<NSString *> *kClassHints;
static NSArray<NSString *> *kBoolHints;
static NSArray<NSString *> *kIntHints;
static NSArray<NSString *> *kDateHints;

static NSArray<NSString *> *makeHints(void) {
    kClassHints = @[
        @"capcut", @"lemon", @"lvcommercial", @"lynx", @"commerce",
        @"iap", @"pay", @"vip", @"pro", @"subscri", @"entitle",
        @"purchase", @"receipt", @"storekit", @"ttinstall", @"bdug",
        @"toutiao", @"byte"
    ];
    kBoolHints = @[
        @"isvip", @"is_vip", @"ispro", @"is_pro", @"ispremium",
        @"issubscrib", @"issubscribed", @"ispaid", @"is_paid",
        @"hasvip", @"has_vip", @"haspro", @"hassub", @"isactive",
        @"isvalid", @"istrial", @"cantuse", @"canuse", @"isunlocked",
        @"is_enabled", @"enablepro", @"vipenabled", @"proenabled",
        @"haspremium", @"hasentitlement", @"userisvip", @"userispro"
    ];
    kIntHints = @[
        @"vipstatus", @"prostatus", @"substatus", @"subscriptionstatus",
        @"vipstate", @"prostate", @"entitlement", @"is_subscribe",
        @"vip_level", @"pro_level"
    ];
    kDateHints = @[
        @"vip_expire", @"vip_expire_time", @"pro_expire", @"expire_time",
        @"expiretime", @"end_time", @"endtime", @"valid_until",
        @"validuntil", @"subscription_end", @"sub_end", @"expiry",
        @"expiration", @"vip_end", @"pro_end"
    ];
    return kClassHints;
}

static BOOL hasPrefixOrHint(NSString *clsName) {
    NSString *low = clsName.lowercaseString;
    for (NSString *h in kClassHints) {
        if ([low containsString:h]) return YES;
    }
    return NO;
}

static void swizzleBool(Class cls, Method m, SEL sel) {
    if (!m) return;
    const char *ret = method_getTypeEncoding(m);
    if (!ret || ret[0] != 'B' && ret[0] != 'c') return; // BOOL / char
    IMP fake = imp_implementationWithBlock(^BOOL(id _self) { return YES; });
    method_setImplementation(m, fake);
}

static void swizzleInt(Class cls, Method m) {
    if (!m) return;
    const char *ret = method_getTypeEncoding(m);
    if (!ret) return;
    if (ret[0] == 'q' || ret[0] == 'Q' || ret[0] == 'i' || ret[0] == 'I' || ret[0] == 'l' || ret[0] == 'L') {
        IMP fake = imp_implementationWithBlock(^long long(id _self) { return 1; });
        method_setImplementation(m, fake);
    }
}

static void swizzleDate(Class cls, Method m) {
    if (!m) return;
    const char *ret = method_getTypeEncoding(m);
    if (!ret) return;
    if (ret[0] == 'q' || ret[0] == 'Q' || ret[0] == 'd' || ret[0] == 'f' || ret[0] == 'i' || ret[0] == 'I') {
        IMP fake = imp_implementationWithBlock(^long long(id _self) { return (long long)kFakeExpire; });
        method_setImplementation(m, fake);
    } else if (ret[0] == '@') {
        IMP fake = imp_implementationWithBlock(^id(id _self) {
            return [NSDate dateWithTimeIntervalSince1970:kFakeExpire];
        });
        method_setImplementation(m, fake);
    }
}

static void hookAllClasses(void) {
    int num = objc_getClassList(NULL, 0);
    if (num <= 0) return;
    Class *classes = (Class *)malloc(sizeof(Class) * num);
    num = objc_getClassList(classes, num);

    for (int i = 0; i < num; i++) {
        Class cls = classes[i];
        const char *cname = class_getName(cls);
        if (!cname) continue;
        NSString *ns = [NSString stringWithUTF8String:cname];
        if (!hasPrefixOrHint(ns)) continue;

        unsigned int mcount = 0;
        Method *methods = class_copyMethodList(cls, &mcount);
        for (unsigned int j = 0; j < mcount; j++) {
            Method m = methods[j];
            SEL sel = method_getName(m);
            NSString *sname = NSStringFromSelector(sel).lowercaseString;

            for (NSString *h in kBoolHints) {
                if ([sname containsString:h]) {
                    swizzleBool(cls, m, sel);
                    break;
                }
            }
            for (NSString *h in kIntHints) {
                if ([sname containsString:h]) {
                    swizzleInt(cls, m);
                    break;
                }
            }
            for (NSString *h in kDateHints) {
                if ([sname containsString:h]) {
                    swizzleDate(cls, m);
                    break;
                }
            }
        }
        if (methods) free(methods);
    }
    free(classes);
}

static void hookUserDefaults(void) {
    Class cls = NSClassFromString(@"NSUserDefaults");
    if (!cls) return;
    Method m = class_getInstanceMethod(cls, @selector(boolForKey:));
    if (m) {
        IMP fake = imp_implementationWithBlock(^BOOL(id _self, NSString *key) {
            if (strHasAny(key, @[@"vip",@"pro",@"premium",@"sub",@"paid",@"trial",@"member"])) {
                return YES;
            }
            BOOL (*orig)(id, SEL, NSString*) = (BOOL(*)(id,SEL,NSString*))method_getImplementation(m);
            // fallback: return YES for all vip-like or original
            return YES;
        });
        method_setImplementation(m, fake);
    }
}

__attribute__((constructor))
static void capcut_pro_init(void) {
    makeHints();
    hookUserDefaults();

    // StoreKit 1
    Class tx = NSClassFromString(@"SKPaymentTransaction");
    if (tx) {
        Method m = class_getInstanceMethod(tx, @selector(transactionState));
        if (m) method_setImplementation(m, (IMP)hook_tx_state);
    }
    Class q = NSClassFromString(@"SKPaymentQueue");
    if (q) {
        Method m = class_getInstanceMethod(q, @selector(addPayment:));
        if (m) {
            orig_queue_add = method_getImplementation(m);
            method_setImplementation(m, (IMP)hook_queue_add);
        }
    }
    Class bundle = NSClassFromString(@"NSBundle");
    if (bundle) {
        Method m = class_getInstanceMethod(bundle, @selector(appStoreReceiptURL));
        if (m) {
            orig_receipt_url = method_getImplementation(m);
            method_setImplementation(m, (IMP)hook_receipt_url);
        }
    }

    hookAllClasses();
}

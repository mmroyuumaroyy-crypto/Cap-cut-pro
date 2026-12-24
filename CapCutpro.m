// CapCutpro.m — ProTweak.dylib payload for com.lemon.lvoverseas
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <StoreKit/StoreKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dispatch/dispatch.h>

static const long long kFakeExpire = 4102444800LL;

static NSArray<NSString *> *kClassHints;
static NSArray<NSString *> *kBoolHints;
static NSArray<NSString *> *kIntHints;
static NSArray<NSString *> *kDateHints;

static IMP gOrigTxState = NULL;
static IMP gOrigAddPayment = NULL;
static IMP gOrigReceiptURL = NULL;
static IMP gOrigCanMakePayments = NULL;
static IMP gOrigBoolForKey = NULL;
static IMP gOrigIntForKey = NULL;
static IMP gOrigDoubleForKey = NULL;

static BOOL gHookedDefaults = NO;
static BOOL gHookedStoreKit = NO;
static BOOL gHookedClasses = NO;

static BOOL strHasAny(NSString *s, NSArray<NSString *> *arr) {
    if (![s isKindOfClass:[NSString class]] || s.length == 0) return NO;
    NSString *low = s.lowercaseString;
    for (NSString *w in arr) {
        if ([low containsString:w]) return YES;
    }
    return NO;
}

static void makeHints(void) {
    if (kClassHints) return;
    kClassHints = @[
        @"capcut", @"lemon", @"lvcommercial", @"lv_", @"lynx", @"commerce",
        @"ttinstall", @"bdug", @"toutiao", @"bytedance", @"byte",
        @"ies", @"ttvideo", @"veeditor", @"dysdk", @"ttaccount",
        @"aweme", @"douyin", @"vip", @"pro_", @"_pro", @"prostatus",
        @"premium", @"subscri", @"entitle", @"purchase", @"receipt",
        @"storekit", @"skpayment", @"iap", @"paywall", @"payment", @"billing"
    ];
    kBoolHints = @[
        @"isvip", @"is_vip", @"vipstatus", @"vip_status", @"vipflag",
        @"userisvip", @"hasvip", @"has_vip", @"ispro", @"is_pro",
        @"prostatus", @"pro_status", @"proflag", @"userispro", @"haspro",
        @"has_pro", @"ispremium", @"is_premium", @"premiumstatus",
        @"haspurchase", @"has_purchase", @"ispurchased", @"is_purchased",
        @"issubscribed", @"is_subscribed", @"issubscription",
        @"hasactive", @"isactive", @"is_active", @"isvalid", @"is_valid",
        @"isunlocked", @"is_unlocked", @"ispaid", @"is_paid",
        @"istrial", @"is_trial", @"isentitled", @"is_entitled",
        @"canuse", @"can_use", @"cantuse", @"cannotuse",
        @"isallowed", @"isenabled", @"enablepro", @"enablevip",
        @"proenabled", @"vipenabled", @"allowvip", @"allowpro",
        @"subscribestatus", @"subscriptionstatus"
    ];
    kIntHints = @[
        @"vipstatus", @"vip_status", @"vipstate", @"vip_level", @"viplevel",
        @"prostatus", @"pro_status", @"prostate", @"pro_level", @"prolevel",
        @"subscriptionstatus", @"subscription_status", @"substatus",
        @"sub_status", @"substate", @"sub_state", @"entitlement", @"entitlements",
        @"purchasestate", @"purchase_state", @"paymentstatus", @"payment_status"
    ];
    kDateHints = @[
        @"vip_expire", @"vip_expire_time", @"viewexpire", @"pro_expire",
        @"pro_expire_time", @"expiretime", @"expire_time", @"expire_timestamp",
        @"expirationtime", @"expiration_time", @"endtime", @"end_time",
        @"validuntil", @"valid_until", @"subscriptionend", @"subscription_end",
        @"subend", @"sub_end", @"expiry", @"expiration", @"vipend", @"vip_end",
        @"proend", @"pro_end", @"expiredate", @"expire_date", @"vip_expiredate"
    ];
}

static void swizzleBoolMethod(Method m) {
    if (!m) return;
    if (method_getNumberOfArguments(m) != 2) return;
    const char *enc = method_getTypeEncoding(m);
    if (!enc || enc[0] == '\0') return;
    if (enc[0] != 'B' && enc[0] != 'c') return;
    IMP fake = imp_implementationWithBlock(^BOOL(id _self) { return YES; });
    method_setImplementation(m, fake);
}

static void swizzleIntMethod(Method m) {
    if (!m) return;
    if (method_getNumberOfArguments(m) != 2) return;
    const char *enc = method_getTypeEncoding(m);
    if (!enc || enc[0] == '\0') return;
    char t = enc[0];
    if (t == 'q' || t == 'Q' || t == 'l' || t == 'L' || t == 'i' || t == 'I' || t == 's' || t == 'S') {
        IMP fake = imp_implementationWithBlock(^NSInteger(id _self) { return 1; });
        method_setImplementation(m, fake);
    }
}

static void swizzleDateMethod(Method m) {
    if (!m) return;
    if (method_getNumberOfArguments(m) != 2) return;
    const char *enc = method_getTypeEncoding(m);
    if (!enc || enc[0] == '\0') return;
    char t = enc[0];
    if (t == 'q' || t == 'Q' || t == 'l' || t == 'L' || t == 'i' || t == 'I') {
        IMP fake = imp_implementationWithBlock(^NSInteger(id _self) { return (NSInteger)kFakeExpire; });
        method_setImplementation(m, fake);
    } else if (t == 'd') {
        IMP fake = imp_implementationWithBlock(^double(id _self) { return (double)kFakeExpire; });
        method_setImplementation(m, fake);
    } else if (t == 'f') {
        IMP fake = imp_implementationWithBlock(^float(id _self) { return (float)kFakeExpire; });
        method_setImplementation(m, fake);
    } else if (t == '@') {
        IMP fake = imp_implementationWithBlock(^id(id _self) {
            return [NSDate dateWithTimeIntervalSince1970:(NSTimeInterval)kFakeExpire];
        });
        method_setImplementation(m, fake);
    }
}

static void hookAllClasses(void) {
    if (gHookedClasses) return;
    gHookedClasses = YES;
    makeHints();
    int num = objc_getClassList(NULL, 0);
    if (num <= 0) return;
    Class *classes = (Class *)malloc(sizeof(Class) * (size_t)num);
    if (!classes) return;
    num = objc_getClassList(classes, num);
    for (int i = 0; i < num; i++) {
        Class cls = classes[i];
        if (!cls) continue;
        const char *cname = class_getName(cls);
        if (!cname) continue;
        NSString *ns = [NSString stringWithUTF8String:cname];
        if (!ns || !strHasAny(ns, kClassHints)) continue;
        unsigned int mcount = 0;
        Method *methods = class_copyMethodList(cls, &mcount);
        if (!methods) continue;
        for (unsigned int j = 0; j < mcount; j++) {
            Method m = methods[j];
            if (!m) continue;
            SEL sel = method_getName(m);
            if (!sel) continue;
            NSString *sname = NSStringFromSelector(sel).lowercaseString;
            if (!sname || sname.length == 0) continue;
            if ([sname isEqualToString:@"dealloc"] || [sname isEqualToString:@"init"] ||
                [sname isEqualToString:@"copy"] || [sname isEqualToString:@"mutablecopy"]) continue;
            for (NSString *h in kBoolHints) if ([sname containsString:h]) { swizzleBoolMethod(m); break; }
            for (NSString *h in kIntHints) if ([sname containsString:h]) { swizzleIntMethod(m); break; }
            for (NSString *h in kDateHints) if ([sname containsString:h]) { swizzleDateMethod(m); break; }
        }
        free(methods);
    }
    free(classes);
}

static void hookUserDefaults(void) {
    if (gHookedDefaults) return;
    gHookedDefaults = YES;
    Class cls = NSClassFromString(@"NSUserDefaults");
    if (!cls) return;
    Method mb = class_getInstanceMethod(cls, @selector(boolForKey:));
    if (mb) {
        gOrigBoolForKey = method_getImplementation(mb);
        IMP fake = imp_implementationWithBlock(^BOOL(id _self, NSString *key) {
            if (strHasAny(key, @[@"vip", @"pro", @"premium", @"sub", @"paid", @"trial", @"member", @"entitle", @"purchase", @"receipt"])) return YES;
            if (gOrigBoolForKey) return ((BOOL (*)(id, SEL, NSString *))gOrigBoolForKey)(_self, @selector(boolForKey:), key);
            return NO;
        });
        method_setImplementation(mb, fake);
    }
    Method mi = class_getInstanceMethod(cls, @selector(integerForKey:));
    if (mi) {
        gOrigIntForKey = method_getImplementation(mi);
        IMP fake = imp_implementationWithBlock(^NSInteger(id _self, NSString *key) {
            if (strHasAny(key, @[@"expire", @"end_time", @"endtime", @"valid_until", @"validuntil", @"expiry", @"expiration"])) return (NSInteger)kFakeExpire;
            if (strHasAny(key, @[@"vip", @"pro", @"premium", @"sub", @"paid", @"trial", @"member", @"entitle", @"purchase", @"status", @"level"])) return 1;
            if (gOrigIntForKey) return ((NSInteger (*)(id, SEL, NSString *))gOrigIntForKey)(_self, @selector(integerForKey:), key);
            return 0;
        });
        method_setImplementation(mi, fake);
    }
    Method md = class_getInstanceMethod(cls, @selector(doubleForKey:));
    if (md) {
        gOrigDoubleForKey = method_getImplementation(md);
        IMP fake = imp_implementationWithBlock(^double(id _self, NSString *key) {
            if (strHasAny(key, @[@"expire", @"end_time", @"endtime", @"valid_until", @"validuntil", @"expiry", @"expiration"])) return (double)kFakeExpire;
            if (strHasAny(key, @[@"vip", @"pro", @"premium", @"sub", @"paid", @"trial", @"member", @"entitle", @"purchase", @"status", @"level"])) return 1.0;
            if (gOrigDoubleForKey) return ((double (*)(id, SEL, NSString *))gOrigDoubleForKey)(_self, @selector(doubleForKey:), key);
            return 0.0;
        });
        method_setImplementation(md, fake);
    }
}

static void hookStoreKit(void) {
    if (gHookedStoreKit) return;
    gHookedStoreKit = YES;
    Class tx = NSClassFromString(@"SKPaymentTransaction");
    if (tx) {
        Method m = class_getInstanceMethod(tx, @selector(transactionState));
        if (m) {
            gOrigTxState = method_getImplementation(m);
            IMP fake = imp_implementationWithBlock(^NSInteger(id _self) { return (NSInteger)SKPaymentTransactionStatePurchased; });
            method_setImplementation(m, fake);
        }
    }
    Class q = NSClassFromString(@"SKPaymentQueue");
    if (q) {
        Method m = class_getInstanceMethod(q, @selector(addPayment:));
        if (m) {
            gOrigAddPayment = method_getImplementation(m);
            IMP fake = imp_implementationWithBlock(^(id _self, SKPayment *payment) {
                [[NSNotificationCenter defaultCenter] postNotificationName:@"SKPaymentTransactionStatePurchased" object:payment];
            });
            method_setImplementation(m, fake);
        }
        Method can = class_getInstanceMethod(q, @selector(canMakePayments));
        if (can) {
            gOrigCanMakePayments = method_getImplementation(can);
            IMP fake = imp_implementationWithBlock(^BOOL(id _self) { return YES; });
            method_setImplementation(can, fake);
        }
    }
    Class bundle = [NSBundle class];
    if (bundle) {
        Method m = class_getInstanceMethod(bundle, @selector(appStoreReceiptURL));
        if (m) {
            gOrigReceiptURL = method_getImplementation(m);
            IMP fake = imp_implementationWithBlock(^NSURL *(id _self) {
                NSURL *u = nil;
                if (gOrigReceiptURL) u = ((NSURL *(*)(id, SEL))gOrigReceiptURL)(_self, @selector(appStoreReceiptURL));
                if (!u) u = [NSURL fileURLWithPath:@"/var/mobile/Media/receipt"];
                return u;
            });
            method_setImplementation(m, fake);
        }
    }
}

__attribute__((constructor))
static void capcut_pro_init(void) {
    makeHints();
    hookUserDefaults();
    hookStoreKit();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        hookAllClasses();
    });
}

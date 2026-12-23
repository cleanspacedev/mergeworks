// The iPhone half of the bridge: App Store purchases, Game Center, the keychain, finer vibration.
// Compiled on the Mac that builds the app (native/build_ios.sh).
#import <Foundation/Foundation.h>
#import <GameKit/GameKit.h>
#import <Security/Security.h>
#import <StoreKit/StoreKit.h>
#import <UIKit/UIKit.h>
#include "bridge.h"

// The first StoreKit is used on purpose: it keeps unfinished purchases by itself and hands them over at
// every start, which is what makes late ones safe. Apple still supports it for apps on sale.
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

static void answer(NSDictionary *d) {
	NSData *j = [NSJSONSerialization dataWithJSONObject:d options:0 error:nil];
	if (j) {
		NSString *s = [[NSString alloc] initWithData:j encoding:NSUTF8StringEncoding];
		mw_answer(s.UTF8String);
	}
}

static UIViewController *top_view(void) {
	UIWindow *w = nil;
	for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
		if ([s isKindOfClass:UIWindowScene.class]) {
			for (UIWindow *x in ((UIWindowScene *)s).windows) {
				if (x.isKeyWindow || w == nil) w = x;
			}
		}
	}
	UIViewController *v = w.rootViewController;
	while (v.presentedViewController) v = v.presentedViewController;
	return v;
}

// ------------------------------------------------------------------ purchases
@interface MWStore : NSObject <SKProductsRequestDelegate, SKPaymentTransactionObserver>
@property(nonatomic, strong) NSMutableDictionary<NSString *, SKProduct *> *products;
@property(nonatomic, strong) SKProductsRequest *request;
@end

@implementation MWStore

- (instancetype)init {
	if ((self = [super init])) {
		_products = [NSMutableDictionary dictionary];
	}
	return self;
}

- (void)look:(NSArray *)ids {
	self.request = [[SKProductsRequest alloc] initWithProductIdentifiers:[NSSet setWithArray:ids]];
	self.request.delegate = self;
	[self.request start];
}

- (void)productsRequest:(SKProductsRequest *)request didReceiveResponse:(SKProductsResponse *)response {
	NSMutableArray *list = [NSMutableArray array];
	BOOL may = [SKPaymentQueue canMakePayments];
	for (SKProduct *p in response.products) {
		self.products[p.productIdentifier] = p;
		NSNumberFormatter *f = [NSNumberFormatter new];
		f.numberStyle = NSNumberFormatterCurrencyStyle;
		f.locale = p.priceLocale;
		if (may) [list addObject:@{@"id" : p.productIdentifier, @"price" : [f stringFromNumber:p.price] ?: @"", @"title" : p.localizedTitle ?: @""}];
	}
	answer(@{@"ev" : @"products", @"list" : list});
}

- (void)request:(SKRequest *)request didFailWithError:(NSError *)error {
	answer(@{@"ev" : @"products", @"list" : @[], @"error" : error.localizedDescription ?: @""});
}

- (void)buy:(NSString *)pid {
	SKProduct *p = self.products[pid];
	if (p == nil || ![SKPaymentQueue canMakePayments]) {
		answer(@{@"ev" : @"tx", @"tx" : @"", @"product" : pid, @"state" : @"failed", @"error" : @"not available"});
		return;
	}
	[SKPaymentQueue.defaultQueue addPayment:[SKPayment paymentWithProduct:p]];
}

- (void)paymentQueue:(SKPaymentQueue *)queue updatedTransactions:(NSArray<SKPaymentTransaction *> *)list {
	for (SKPaymentTransaction *t in list) {
		NSString *pid = t.payment.productIdentifier ?: @"";
		NSString *tx = t.transactionIdentifier ?: @"";
		switch (t.transactionState) {
			case SKPaymentTransactionStatePurchased:
				answer(@{@"ev" : @"tx", @"tx" : tx, @"product" : pid, @"state" : @"purchased"});
				break; // not finished here: the game says when it is safely saved
			case SKPaymentTransactionStateRestored:
				answer(@{@"ev" : @"tx", @"tx" : tx, @"product" : pid, @"state" : @"restored"});
				break;
			case SKPaymentTransactionStateDeferred:
				answer(@{@"ev" : @"tx", @"tx" : tx, @"product" : pid, @"state" : @"waiting"});
				break;
			case SKPaymentTransactionStateFailed: {
				BOOL canceled = [t.error.domain isEqualToString:SKErrorDomain] && t.error.code == SKErrorPaymentCancelled;
				[queue finishTransaction:t];
				answer(@{@"ev" : @"tx", @"tx" : @"", @"product" : pid, @"state" : @"failed", @"canceled" : @(canceled), @"error" : t.error.localizedDescription ?: @""});
				break;
			}
			default:
				break;
		}
	}
}

- (void)finish:(NSString *)tx {
	if (tx.length == 0) return;
	for (SKPaymentTransaction *t in SKPaymentQueue.defaultQueue.transactions) {
		if ([t.transactionIdentifier isEqualToString:tx] && t.transactionState != SKPaymentTransactionStatePurchasing) {
			[SKPaymentQueue.defaultQueue finishTransaction:t];
		}
	}
}

- (void)paymentQueueRestoreCompletedTransactionsFinished:(SKPaymentQueue *)queue {
	answer(@{@"ev" : @"restored_all"});
}

- (void)paymentQueue:(SKPaymentQueue *)queue restoreCompletedTransactionsFailedWithError:(NSError *)error {
	BOOL canceled = [error.domain isEqualToString:SKErrorDomain] && error.code == SKErrorPaymentCancelled;
	answer(@{@"ev" : @"restored_all", @"error" : canceled ? @"" : (error.localizedDescription ?: @"failed")});
}

@end

// ------------------------------------------------------------------ keychain
// Google's sign-in library keeps its entry as a generic password: service "firebase_auth_" plus the
// app's id at Google, account "firebase_auth_1_" plus the app name plus "_firebase_user". Only read here.
static NSDictionary *keychain(void) {
	NSDictionary *q = @{
		(__bridge id)kSecClass : (__bridge id)kSecClassGenericPassword,
		(__bridge id)kSecMatchLimit : (__bridge id)kSecMatchLimitAll,
		(__bridge id)kSecReturnAttributes : @YES,
		(__bridge id)kSecReturnData : @YES,
		(__bridge id)kSecUseDataProtectionKeychain : @YES,
	};
	CFTypeRef found = NULL;
	OSStatus s = SecItemCopyMatching((__bridge CFDictionaryRef)q, &found);
	if (s == errSecItemNotFound) return @{@"ev" : @"keychain", @"status" : @0, @"items" : @[]};
	if (s != errSecSuccess) return @{@"ev" : @"keychain", @"status" : @(s), @"items" : @[]};
	NSMutableArray *items = [NSMutableArray array];
	for (NSDictionary *i in (__bridge_transfer NSArray *)found) {
		id service = i[(__bridge id)kSecAttrService], account = i[(__bridge id)kSecAttrAccount], data = i[(__bridge id)kSecValueData];
		if (![data isKindOfClass:NSData.class] || ![account isKindOfClass:NSString.class]) continue;
		NSString *sv = [service isKindOfClass:NSString.class] ? service : @"";
		if ([sv isEqualToString:@"mergeworks2"] || [(NSString *)account hasSuffix:@"_firebase_user"]) {
			[items addObject:@{@"service" : sv, @"account" : account, @"data" : [(NSData *)data base64EncodedStringWithOptions:0]}];
		}
	}
	return @{@"ev" : @"keychain", @"status" : @0, @"items" : items};
}

static void keychain_set(NSString *service, NSString *account, NSData *data) {
	if (![service isEqualToString:@"mergeworks2"] || data == nil) return; // never touches anyone else's entry
	NSDictionary *q = @{
		(__bridge id)kSecClass : (__bridge id)kSecClassGenericPassword,
		(__bridge id)kSecAttrService : service,
		(__bridge id)kSecAttrAccount : account,
		(__bridge id)kSecUseDataProtectionKeychain : @YES,
	};
	NSDictionary *v = @{
		(__bridge id)kSecValueData : data,
		(__bridge id)kSecAttrAccessible : (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
	};
	if (SecItemUpdate((__bridge CFDictionaryRef)q, (__bridge CFDictionaryRef)v) == errSecItemNotFound) {
		NSMutableDictionary *n = [q mutableCopy];
		[n addEntriesFromDictionary:v];
		SecItemAdd((__bridge CFDictionaryRef)n, NULL);
	}
}

// ------------------------------------------------------------------ Game Center
@interface MWGames : NSObject <GKGameCenterControllerDelegate>
@end

@implementation MWGames

- (void)sign_in {
	GKLocalPlayer.localPlayer.authenticateHandler = ^(UIViewController *v, NSError *e) {
		if (v) {
			[top_view() presentViewController:v animated:YES completion:nil];
		} else {
			answer(@{@"ev" : @"gc", @"on" : @(GKLocalPlayer.localPlayer.isAuthenticated)});
		}
	};
}

- (void)score:(NSString *)board value:(NSInteger)value {
	if (!GKLocalPlayer.localPlayer.isAuthenticated) return;
	[GKLeaderboard submitScore:value context:0 player:GKLocalPlayer.localPlayer leaderboardIDs:@[ board ] completionHandler:^(NSError *e) {}];
}

- (void)feat:(NSString *)name {
	if (!GKLocalPlayer.localPlayer.isAuthenticated) return;
	GKAchievement *a = [[GKAchievement alloc] initWithIdentifier:name];
	a.percentComplete = 100.0;
	a.showsCompletionBanner = YES;
	[GKAchievement reportAchievements:@[ a ] withCompletionHandler:^(NSError *e) {}];
}

- (void)show {
	if (!GKLocalPlayer.localPlayer.isAuthenticated) {
		[self sign_in];
		return;
	}
	GKGameCenterViewController *v = [[GKGameCenterViewController alloc] initWithState:GKGameCenterViewControllerStateDefault];
	v.gameCenterDelegate = self;
	[top_view() presentViewController:v animated:YES completion:nil];
}

- (void)gameCenterViewControllerDidFinish:(GKGameCenterViewController *)v {
	[v dismissViewControllerAnimated:YES completion:nil];
}

@end

// ------------------------------------------------------------------ requests from the game
static MWStore *store_;
static MWGames *games_;

void mw_start() {
	dispatch_async(dispatch_get_main_queue(), ^{
		store_ = [MWStore new];
		games_ = [MWGames new];
		[SKPaymentQueue.defaultQueue addTransactionObserver:store_];
	});
}

void mw_send(const char *json) {
	NSData *raw = [NSData dataWithBytes:json length:strlen(json)];
	NSDictionary *d = [NSJSONSerialization JSONObjectWithData:raw options:0 error:nil];
	if (![d isKindOfClass:NSDictionary.class]) return;
	NSString *what = d[@"do"];
	dispatch_async(dispatch_get_main_queue(), ^{
		if ([what isEqualToString:@"products"]) [store_ look:d[@"ids"]];
		else if ([what isEqualToString:@"buy"]) [store_ buy:d[@"id"]];
		else if ([what isEqualToString:@"finish"]) [store_ finish:d[@"tx"]];
		else if ([what isEqualToString:@"restore"]) [SKPaymentQueue.defaultQueue restoreCompletedTransactions];
		else if ([what isEqualToString:@"keychain"]) answer(keychain());
		else if ([what isEqualToString:@"keychain_set"]) keychain_set(d[@"service"], d[@"account"], [[NSData alloc] initWithBase64EncodedString:d[@"data"] ?: @"" options:0]);
		else if ([what isEqualToString:@"gc_auth"]) [games_ sign_in];
		else if ([what isEqualToString:@"gc_score"]) [games_ score:d[@"id"] value:[d[@"value"] integerValue]];
		else if ([what isEqualToString:@"gc_feat"]) [games_ feat:d[@"id"]];
		else if ([what isEqualToString:@"gc_show"]) [games_ show];
		else if ([what isEqualToString:@"haptic"]) {
			NSString *k = d[@"kind"];
			UIImpactFeedbackStyle s = [k isEqualToString:@"heavy"] ? UIImpactFeedbackStyleHeavy : ([k isEqualToString:@"medium"] ? UIImpactFeedbackStyleMedium : UIImpactFeedbackStyleLight);
			[[[UIImpactFeedbackGenerator alloc] initWithStyle:s] impactOccurred];
		}
	});
}

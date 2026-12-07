#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Owns the floating action button: creates it in the key window,
/// handles drag / snap-to-edge / tap-to-toggle, and persists its
/// position per bundle ID.
@interface FABController : NSObject

+ (instancetype)sharedController;

/// Add the FAB to the current key window (no-op if already added).
/// Safe to call repeatedly — e.g. on launch and on every activation.
- (void)installFAB;

@end

NS_ASSUME_NONNULL_END

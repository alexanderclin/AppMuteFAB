#import "FABController.h"

#import <UIKit/UIKit.h>

#import "MuteManager.h"

static const CGFloat kFABSize = 56.0;
static const CGFloat kFABEdgeMargin = 12.0;

@interface FABController ()
@property (nonatomic, strong) UIButton *button;
@property (nonatomic, assign) CGPoint dragStartCenter;
@property (nonatomic, assign) BOOL dragged;
@end

@implementation FABController

+ (instancetype)sharedController {
    static FABController *controller;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        controller = [[self alloc] init];
    });
    return controller;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(refreshAppearance)
                                                     name:MuteManagerStateDidChangeNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma mark - Window lookup

- (UIWindow *)keyWindow {
    // iOS 13+ scene-aware lookup, with the classic fallback.
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive ||
            ![scene isKindOfClass:[UIWindowScene class]]) {
            continue;
        }
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) {
                return window;
            }
        }
    }
    // Fallback: any window from any connected scene. UIApplication.keyWindow
    // is deprecated and treated as an error (-Werror) by current SDKs, so it
    // must not be referenced. Returning nil is fine — installFAB retries.
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) {
            continue;
        }
        UIWindow *window = ((UIWindowScene *)scene).windows.firstObject;
        if (window) {
            return window;
        }
    }
    return nil;
}

#pragma mark - Install

- (void)installFAB {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self installFAB];
        });
        return;
    }

    UIWindow *window = [self keyWindow];
    if (!window) {
        // Window not ready yet (early launch) — retry shortly.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [self installFAB];
        });
        return;
    }

    if (self.button) {
        if (self.button.superview != window) {
            [self.button removeFromSuperview];
            [window addSubview:self.button];
            [self restorePositionInWindow:window];
        }
        [window bringSubviewToFront:self.button];
        return;
    }

    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.frame = CGRectMake(0, 0, kFABSize, kFABSize);
    button.layer.cornerRadius = kFABSize / 2.0;
    button.layer.shadowColor = [UIColor blackColor].CGColor;
    button.layer.shadowOpacity = 0.3;
    button.layer.shadowOffset = CGSizeMake(0, 2);
    button.layer.shadowRadius = 4;
    button.tintColor = [UIColor whiteColor];
    button.accessibilityLabel = @"Toggle app mute";

    UITapGestureRecognizer *tap =
        [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
    [button addGestureRecognizer:tap];

    UIPanGestureRecognizer *pan =
        [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    [button addGestureRecognizer:pan];

    self.button = button;
    [window addSubview:button];
    [self restorePositionInWindow:window];
    [self refreshAppearance];
}

#pragma mark - Appearance

- (void)refreshAppearance {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self refreshAppearance];
        });
        return;
    }
    BOOL muted = [MuteManager sharedManager].isMuted;
    NSString *symbol = muted ? @"speaker.slash.fill" : @"speaker.wave.2.fill";
    UIImage *image = [UIImage systemImageNamed:symbol];
    [self.button setImage:image forState:UIControlStateNormal];
    self.button.backgroundColor = muted
        ? [[UIColor systemRedColor] colorWithAlphaComponent:0.92]
        : [[UIColor systemBlueColor] colorWithAlphaComponent:0.92];
    self.button.accessibilityValue = muted ? @"Muted" : @"Unmuted";
}

#pragma mark - Gestures

- (void)handleTap:(UITapGestureRecognizer *)recognizer {
    if (recognizer.state == UIGestureRecognizerStateEnded && !self.dragged) {
        [[MuteManager sharedManager] toggleMuted];
        [self refreshAppearance];
    }
    self.dragged = NO;
}

- (void)handlePan:(UIPanGestureRecognizer *)recognizer {
    UIView *view = recognizer.view;
    if (!view || !view.superview) {
        return;
    }
    CGPoint translation = [recognizer translationInView:view.superview];

    switch (recognizer.state) {
        case UIGestureRecognizerStateBegan:
            self.dragStartCenter = view.center;
            self.dragged = NO;
            break;
        case UIGestureRecognizerStateChanged: {
            if (fabs(translation.x) > 4 || fabs(translation.y) > 4) {
                self.dragged = YES;
            }
            CGPoint center = CGPointMake(self.dragStartCenter.x + translation.x,
                                         self.dragStartCenter.y + translation.y);
            // Keep the whole button inside its superview.
            CGFloat half = kFABSize / 2.0;
            CGSize bounds = view.superview.bounds.size;
            center.x = MAX(half, MIN(center.x, bounds.width - half));
            center.y = MAX(half, MIN(center.y, bounds.height - half));
            view.center = center;
            break;
        }
        case UIGestureRecognizerStateEnded:
        case UIGestureRecognizerStateCancelled: {
            [self snapToNearestEdge];
            [self persistPosition];
            // Let the tap recogniser see the final dragged flag, then reset.
            dispatch_async(dispatch_get_main_queue(), ^{
                self.dragged = NO;
            });
            break;
        }
        default:
            break;
    }
}

- (void)snapToNearestEdge {
    UIView *view = self.button;
    if (!view || !view.superview) {
        return;
    }
    CGSize bounds = view.superview.bounds.size;
    UIEdgeInsets safe = view.superview.safeAreaInsets;
    CGFloat half = kFABSize / 2.0;
    BOOL snapLeft = view.center.x < bounds.width / 2.0;
    CGFloat x = snapLeft ? (safe.left + kFABEdgeMargin + half)
                         : (bounds.width - safe.right - kFABEdgeMargin - half);
    CGFloat y = MAX(safe.top + kFABEdgeMargin + half,
                    MIN(view.center.y, bounds.height - safe.bottom - kFABEdgeMargin - half));
    [UIView animateWithDuration:0.2 animations:^{
        view.center = CGPointMake(x, y);
    }];
}

#pragma mark - Position persistence (per bundle ID)

- (NSString *)positionDefaultsKey {
    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier] ?: @"unknown";
    return [NSString stringWithFormat:@"AppMuteFAB.fabPosition.%@", bundleID];
}

- (void)persistPosition {
    if (!self.button.superview) {
        return;
    }
    CGSize bounds = self.button.superview.bounds.size;
    if (bounds.width <= 0 || bounds.height <= 0) {
        return;
    }
    // Store side + vertical fraction so the spot survives rotation/resizing.
    NSDictionary *position = @{
        @"left" : @(self.button.center.x < bounds.width / 2.0),
        @"yFraction" : @(self.button.center.y / bounds.height),
    };
    [[NSUserDefaults standardUserDefaults] setObject:position
                                              forKey:[self positionDefaultsKey]];
}

- (void)restorePositionInWindow:(UIWindow *)window {
    CGSize bounds = window.bounds.size;
    UIEdgeInsets safe = window.safeAreaInsets;
    CGFloat half = kFABSize / 2.0;

    NSDictionary *position =
        [[NSUserDefaults standardUserDefaults] dictionaryForKey:[self positionDefaultsKey]];
    BOOL left = position ? [position[@"left"] boolValue] : NO; // default: right edge
    CGFloat yFraction = position ? [position[@"yFraction"] doubleValue] : 0.7;

    CGFloat x = left ? (safe.left + kFABEdgeMargin + half)
                     : (bounds.width - safe.right - kFABEdgeMargin - half);
    CGFloat y = MAX(safe.top + kFABEdgeMargin + half,
                    MIN(yFraction * bounds.height,
                        bounds.height - safe.bottom - kFABEdgeMargin - half));
    self.button.center = CGPointMake(x, y);
}

@end

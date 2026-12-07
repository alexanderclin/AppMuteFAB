#import <AVFoundation/AVFoundation.h>
#import <Foundation/Foundation.h>
#import <WebKit/WebKit.h>
#import <objc/runtime.h>

#import "MuteManager.h"

// ---------------------------------------------------------------------------
// Plain Objective-C method swizzling (no Logos / no private headers), so the
// tweak builds with a stock Theos + public iOS SDK toolchain.
//
// Convention: each category method is named `amf_<originalSelector>`. After
// the exchange in +load, calling `amf_...` from inside the replacement runs
// the ORIGINAL implementation.
// ---------------------------------------------------------------------------

static void AMFSwizzle(Class cls, SEL originalSelector, SEL replacementSelector) {
    Method original = class_getInstanceMethod(cls, originalSelector);
    Method replacement = class_getInstanceMethod(cls, replacementSelector);
    if (!original || !replacement) {
        return;
    }
    if (class_addMethod(cls, originalSelector,
                        method_getImplementation(replacement),
                        method_getTypeEncoding(replacement))) {
        class_replaceMethod(cls, replacementSelector,
                            method_getImplementation(original),
                            method_getTypeEncoding(original));
    } else {
        method_exchangeImplementations(original, replacement);
    }
}

#pragma mark - AVPlayer

@interface AVPlayer (AppMuteFAB)
- (instancetype)amf_init;
- (instancetype)amf_initWithURL:(NSURL *)url;
- (instancetype)amf_initWithPlayerItem:(AVPlayerItem *)item;
- (void)amf_setMuted:(BOOL)muted;
- (void)amf_setVolume:(float)volume;
- (void)amf_play;
- (void)amf_playImmediatelyAtRate:(float)rate;
@end

@implementation AVPlayer (AppMuteFAB)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        AMFSwizzle(self, @selector(init), @selector(amf_init));
        AMFSwizzle(self, @selector(initWithURL:), @selector(amf_initWithURL:));
        AMFSwizzle(self, @selector(initWithPlayerItem:), @selector(amf_initWithPlayerItem:));
        AMFSwizzle(self, @selector(setMuted:), @selector(amf_setMuted:));
        AMFSwizzle(self, @selector(setVolume:), @selector(amf_setVolume:));
        AMFSwizzle(self, @selector(play), @selector(amf_play));
        AMFSwizzle(self, @selector(playImmediatelyAtRate:), @selector(amf_playImmediatelyAtRate:));
    });
}

- (instancetype)amf_init {
    AVPlayer *player = [self amf_init];
    [[MuteManager sharedManager] registerPlayer:player];
    return player;
}

- (instancetype)amf_initWithURL:(NSURL *)url {
    AVPlayer *player = [self amf_initWithURL:url];
    [[MuteManager sharedManager] registerPlayer:player];
    return player;
}

- (instancetype)amf_initWithPlayerItem:(AVPlayerItem *)item {
    AVPlayer *player = [self amf_initWithPlayerItem:item];
    [[MuteManager sharedManager] registerPlayer:player];
    return player;
}

- (void)amf_setMuted:(BOOL)muted {
    // While globally muted, nothing the app does can unmute this player.
    [self amf_setMuted:([MuteManager sharedManager].isMuted ? YES : muted)];
}

- (void)amf_setVolume:(float)volume {
    if ([MuteManager sharedManager].isMuted) {
        [self amf_setVolume:0];
    } else {
        [self amf_setVolume:volume];
    }
}

- (void)amf_play {
    [[MuteManager sharedManager] applyStateToPlayer:self];
    [self amf_play];
}

- (void)amf_playImmediatelyAtRate:(float)rate {
    [[MuteManager sharedManager] applyStateToPlayer:self];
    [self amf_playImmediatelyAtRate:rate];
}

@end

#pragma mark - AVAudioPlayer

@interface AVAudioPlayer (AppMuteFAB)
- (instancetype)amf_initWithContentsOfURL:(NSURL *)url error:(NSError **)outError;
- (instancetype)amf_initWithData:(NSData *)data error:(NSError **)outError;
- (void)amf_setVolume:(float)volume;
- (BOOL)amf_play;
- (BOOL)amf_playAtTime:(NSTimeInterval)time;
@end

@implementation AVAudioPlayer (AppMuteFAB)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        AMFSwizzle(self, @selector(initWithContentsOfURL:error:),
                   @selector(amf_initWithContentsOfURL:error:));
        AMFSwizzle(self, @selector(initWithData:error:), @selector(amf_initWithData:error:));
        AMFSwizzle(self, @selector(setVolume:), @selector(amf_setVolume:));
        AMFSwizzle(self, @selector(play), @selector(amf_play));
        AMFSwizzle(self, @selector(playAtTime:), @selector(amf_playAtTime:));
    });
}

- (instancetype)amf_initWithContentsOfURL:(NSURL *)url error:(NSError **)outError {
    AVAudioPlayer *player = [self amf_initWithContentsOfURL:url error:outError];
    if (player) {
        [[MuteManager sharedManager] registerAudioPlayer:player];
    }
    return player;
}

- (instancetype)amf_initWithData:(NSData *)data error:(NSError **)outError {
    AVAudioPlayer *player = [self amf_initWithData:data error:outError];
    if (player) {
        [[MuteManager sharedManager] registerAudioPlayer:player];
    }
    return player;
}

- (void)amf_setVolume:(float)volume {
    if ([MuteManager sharedManager].isMuted) {
        [self amf_setVolume:0];
    } else {
        [self amf_setVolume:volume];
    }
}

- (BOOL)amf_play {
    [[MuteManager sharedManager] applyStateToAudioPlayer:self];
    return [self amf_play];
}

- (BOOL)amf_playAtTime:(NSTimeInterval)time {
    [[MuteManager sharedManager] applyStateToAudioPlayer:self];
    return [self amf_playAtTime:time];
}

@end

#pragma mark - WKWebView

@interface WKWebView (AppMuteFAB)
- (instancetype)amf_initWithFrame:(CGRect)frame configuration:(WKWebViewConfiguration *)configuration;
- (WKNavigation *)amf_loadRequest:(NSURLRequest *)request;
@end

@implementation WKWebView (AppMuteFAB)

+ (void)load {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        AMFSwizzle(self, @selector(initWithFrame:configuration:),
                   @selector(amf_initWithFrame:configuration:));
        AMFSwizzle(self, @selector(loadRequest:), @selector(amf_loadRequest:));
    });
}

- (instancetype)amf_initWithFrame:(CGRect)frame configuration:(WKWebViewConfiguration *)configuration {
    WKWebView *webView = [self amf_initWithFrame:frame configuration:configuration];
    if (webView) {
        [[MuteManager sharedManager] registerWebView:webView];
    }
    return webView;
}

- (WKNavigation *)amf_loadRequest:(NSURLRequest *)request {
    WKNavigation *navigation = [self amf_loadRequest:request];
    if ([MuteManager sharedManager].isMuted) {
        // Best effort: re-apply once the page has had a moment to build
        // its media elements. See README "Limitations" — this is not a
        // navigation-delegate hook, by design (fragile across apps).
        __weak WKWebView *weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [[MuteManager sharedManager] applyStateToWebView:weakSelf];
        });
    }
    return navigation;
}

@end

// NOTE: AVAudioSession is intentionally NOT hooked. Player-level muting
// covers AVPlayer / AVAudioPlayer / web media without breaking the host
// app's audio routing, recording, or interruption handling.

#import "MuteManager.h"

#import <AVFoundation/AVFoundation.h>
#import <WebKit/WebKit.h>
#import <objc/runtime.h>

NSNotificationName const MuteManagerStateDidChangeNotification = @"AppMuteFABStateDidChange";

// Associated-object keys holding each player's pre-mute volume, so unmuting
// restores what the app itself had set instead of blasting everything to 1.0.
static const void *kAMFSavedPlayerVolumeKey = &kAMFSavedPlayerVolumeKey;
static const void *kAMFSavedAudioPlayerVolumeKey = &kAMFSavedAudioPlayerVolumeKey;

@interface MuteManager ()
@property (nonatomic, strong) NSHashTable<AVPlayer *> *players;
@property (nonatomic, strong) NSHashTable<AVAudioPlayer *> *audioPlayers;
@property (nonatomic, strong) NSHashTable<WKWebView *> *webViews;
@end

@implementation MuteManager

+ (instancetype)sharedManager {
    static MuteManager *manager;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        manager = [[self alloc] init];
    });
    return manager;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _players = [NSHashTable weakObjectsHashTable];
        _audioPlayers = [NSHashTable weakObjectsHashTable];
        _webViews = [NSHashTable weakObjectsHashTable];
        _muted = [[NSUserDefaults standardUserDefaults] boolForKey:[self mutedDefaultsKey]];
    }
    return self;
}

#pragma mark - Persistence (per bundle ID)

- (NSString *)mutedDefaultsKey {
    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier] ?: @"unknown";
    return [NSString stringWithFormat:@"AppMuteFAB.muted.%@", bundleID];
}

#pragma mark - State

- (void)setMuted:(BOOL)muted {
    if (_muted == muted) {
        return;
    }
    _muted = muted;
    [[NSUserDefaults standardUserDefaults] setBool:muted forKey:[self mutedDefaultsKey]];
    [self applyStateToAllPlayers];
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:MuteManagerStateDidChangeNotification
                                                            object:self];
    });
}

- (void)toggleMuted {
    self.muted = !self.muted;
}

#pragma mark - Registry

- (void)registerPlayer:(AVPlayer *)player {
    @synchronized (self) {
        [self.players addObject:player];
    }
    [self applyStateToPlayer:player];
}

- (void)registerAudioPlayer:(AVAudioPlayer *)audioPlayer {
    @synchronized (self) {
        [self.audioPlayers addObject:audioPlayer];
    }
    [self applyStateToAudioPlayer:audioPlayer];
}

- (void)registerWebView:(WKWebView *)webView {
    @synchronized (self) {
        [self.webViews addObject:webView];
    }
    [self applyStateToWebView:webView];
}

#pragma mark - Applying state

- (void)applyStateToAllPlayers {
    NSArray<AVPlayer *> *players;
    NSArray<AVAudioPlayer *> *audioPlayers;
    NSArray<WKWebView *> *webViews;
    @synchronized (self) {
        players = self.players.allObjects;
        audioPlayers = self.audioPlayers.allObjects;
        webViews = self.webViews.allObjects;
    }
    for (AVPlayer *player in players) {
        [self applyStateToPlayer:player];
    }
    for (AVAudioPlayer *audioPlayer in audioPlayers) {
        [self applyStateToAudioPlayer:audioPlayer];
    }
    for (WKWebView *webView in webViews) {
        [self applyStateToWebView:webView];
    }
}

- (void)applyStateToPlayer:(AVPlayer *)player {
    if (!player) {
        return;
    }
    if (self.muted) {
        NSNumber *saved = objc_getAssociatedObject(player, kAMFSavedPlayerVolumeKey);
        if (!saved && player.volume > 0) {
            objc_setAssociatedObject(player, kAMFSavedPlayerVolumeKey, @(player.volume),
                                     OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        // These calls go through the swizzled setters in Hooks.m, which
        // force mute/volume 0 while muted — so this stays consistent.
        player.muted = YES;
        player.volume = 0;
    } else {
        NSNumber *saved = objc_getAssociatedObject(player, kAMFSavedPlayerVolumeKey);
        player.muted = NO;
        player.volume = saved ? saved.floatValue : 1.0f;
        objc_setAssociatedObject(player, kAMFSavedPlayerVolumeKey, nil,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

- (void)applyStateToAudioPlayer:(AVAudioPlayer *)audioPlayer {
    if (!audioPlayer) {
        return;
    }
    if (self.muted) {
        NSNumber *saved = objc_getAssociatedObject(audioPlayer, kAMFSavedAudioPlayerVolumeKey);
        if (!saved && audioPlayer.volume > 0) {
            objc_setAssociatedObject(audioPlayer, kAMFSavedAudioPlayerVolumeKey, @(audioPlayer.volume),
                                     OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        audioPlayer.volume = 0;
    } else {
        NSNumber *saved = objc_getAssociatedObject(audioPlayer, kAMFSavedAudioPlayerVolumeKey);
        audioPlayer.volume = saved ? saved.floatValue : 1.0f;
        objc_setAssociatedObject(audioPlayer, kAMFSavedAudioPlayerVolumeKey, nil,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

- (void)applyStateToWebView:(WKWebView *)webView {
    if (!webView) {
        return;
    }
    // Mute/unmute every <video>/<audio> element currently in the page.
    // Limitation: elements created by later navigations are only covered
    // when the web view is created / a load starts while already muted
    // (see Hooks.m), or on the next toggle. See README "Limitations".
    NSString *script = self.muted
        ? @"document.querySelectorAll('video,audio').forEach(function(el){el.muted=true;el.volume=0;});"
        : @"document.querySelectorAll('video,audio').forEach(function(el){el.muted=false;el.volume=1;});";
    dispatch_async(dispatch_get_main_queue(), ^{
        [webView evaluateJavaScript:script completionHandler:nil];
    });
}

@end

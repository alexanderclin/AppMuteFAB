#import <Foundation/Foundation.h>

@class AVPlayer;
@class AVAudioPlayer;
@class WKWebView;

NS_ASSUME_NONNULL_BEGIN

/// Central, app-wide mute state for the process this dylib is injected into.
///
/// Muting is enforced at the *player* level (AVPlayer / AVAudioPlayer /
/// WKWebView media elements). The shared AVAudioSession is deliberately
/// left alone: re-categorising or deactivating it breaks recording,
/// routing, and other apps' expectations, and player-level muting covers
/// the media an app actually plays.
@interface MuteManager : NSObject

+ (instancetype)sharedManager;

/// Current mute state. Persisted per bundle ID in NSUserDefaults.
@property (nonatomic, assign, getter=isMuted) BOOL muted;

/// Flip the mute state, persist it, apply it to every live player,
/// and post a notification so the FAB can refresh itself.
- (void)toggleMuted;

/// Re-apply the current mute state to every registered live player.
- (void)applyStateToAllPlayers;

/// Live-instance registry (weak — players unregister themselves by dying).
- (void)registerPlayer:(AVPlayer *)player;
- (void)registerAudioPlayer:(AVAudioPlayer *)audioPlayer;
- (void)registerWebView:(WKWebView *)webView;

/// Apply the current state to one player (used from the hooks on play/init).
- (void)applyStateToPlayer:(AVPlayer *)player;
- (void)applyStateToAudioPlayer:(AVAudioPlayer *)audioPlayer;
- (void)applyStateToWebView:(WKWebView *)webView;

@end

/// Posted on the main queue whenever `muted` changes.
extern NSNotificationName const MuteManagerStateDidChangeNotification;

NS_ASSUME_NONNULL_END

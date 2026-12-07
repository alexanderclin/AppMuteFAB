#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

#import "FABController.h"
#import "MuteManager.h"

// Entry point: the dylib is filtered on com.apple.UIKit (see
// AppMuteFAB.plist), so it loads into every UIKit app it is injected
// into. The hooks live in Hooks.m (category +load methods); this file
// only installs the FAB once the host app has finished launching, and
// re-installs it on activation in case the key window changed.

static void AMFInstallFAB(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        // Touch the manager first so a persisted muted state is applied
        // to any players created during early launch.
        (void)[MuteManager sharedManager];
        [[FABController sharedController] installFAB];
    });
}

__attribute__((constructor)) static void AppMuteFABInit(void) {
    @autoreleasepool {
        [[NSNotificationCenter defaultCenter]
            addObserverForName:UIApplicationDidFinishLaunchingNotification
                        object:nil
                         queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *note) {
            (void)note;
            AMFInstallFAB();
        }];

        [[NSNotificationCenter defaultCenter]
            addObserverForName:UIApplicationDidBecomeActiveNotification
                        object:nil
                         queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *note) {
            (void)note;
            AMFInstallFAB();
        }];
    }
}

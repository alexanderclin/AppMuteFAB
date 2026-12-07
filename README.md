# AppMuteFAB

A universal iOS tweak that adds a **floating action button (FAB)** to any
app it's injected into. Tap the FAB to **mute / unmute that app** — no
jailbreak required.

Built Theos-jailed style: the build produces a plain `AppMuteFAB.dylib`
you inject into an IPA, exactly like other sideload tweaks.

## What it does

- Adds a draggable 56pt circular FAB to the host app's key window.
  - Drag it anywhere; on release it **snaps to the nearest screen edge**
    (safe-area aware).
  - **Tap** toggles mute. The icon switches between
    `speaker.wave.2.fill` (unmuted, blue) and `speaker.slash.fill`
    (muted, red).
  - FAB position and muted state are **persisted per bundle ID**, so
    each app remembers its own spot and state across launches.
- While muted, every media player in the host process is forced silent
  — including players the app creates *after* you tap, and players the
  app itself tries to unmute.

## What the mute hooks cover

Player-level swizzles (plain Objective-C runtime swizzling, public SDK
headers only — no Logos, no private headers):

| Class | Hooked | Effect while muted |
|---|---|---|
| `AVPlayer` | `init` / `initWithURL:` / `initWithPlayerItem:`, `setMuted:`, `setVolume:`, `play`, `playImmediatelyAtRate:` | `muted = YES`, `volume = 0`, enforced again on every play |
| `AVAudioPlayer` | `initWithContentsOfURL:error:` / `initWithData:error:`, `setVolume:`, `play`, `playAtTime:` | `volume = 0`, enforced again on every play |
| `WKWebView` | `initWithFrame:configuration:`, `loadRequest:` | JS sets `muted = true; volume = 0` on all `<video>` / `<audio>` elements (on toggle, on creation, and ~1s after a load starts while muted) |

Live players are tracked in a weak registry, so toggling applies
**immediately** to everything currently playing. Unmuting restores each
player's own pre-mute volume (tracked per player), not a blanket 1.0 —
except players that were created already-muted, which restore to 1.0.

`AVAudioSession` is **deliberately not hooked**: changing its category
or active state breaks the host app's routing/recording, and
player-level muting already covers the media an app plays.

## Limitations

- Mutes **media players inside the injected app's process only**.
  System sounds, ringtones, haptics, and *other* apps are unaffected.
- Audio played through engines that bypass `AVPlayer`/`AVAudioPlayer`
  (e.g. raw `AudioQueue` / `AudioUnit` game audio, some cross-platform
  engines) is not covered.
- Web media: elements added long after a page load, or created by later
  in-page navigation that never calls `loadRequest:`, may not be muted
  until the next toggle.
- Apps that render no UIKit key window (pure SpriteKit/Metal games)
  have nowhere to put the FAB.

## How to inject

You need an **unsigned/decrypted IPA** of the target app plus the
`AppMuteFAB.dylib` from the
[Releases](../../releases) page (or your own build, below). Any
standard dylib-injection route works, for example:

- **Sideloadly** — add the dylib under "Inject dylibs/frameworks" in
  Advanced Options, then sideload.
- **ESign / Scarlet / AltStore-style tools** — use their
  "inject dylib into IPA" / tweak-injection option and select
  `AppMuteFAB.dylib`.
- **TrollStore** — inject with a TrollStore-compatible injector
  (e.g. TrollFools) into an installed app.
- **Azule** (macOS/Linux, command line) —
  `azule -i App.ipa -f AppMuteFAB.dylib -o Patched.ipa`, then install
  the patched IPA however you normally sideload.

After installing, open the app: the FAB appears at the lower-right.
Tap it — the app goes quiet. Tap again — sound comes back.

## Building locally

Requires macOS with Xcode and [Theos](https://theos.dev):

```sh
export THEOS=~/theos
git clone --recursive https://github.com/theos/theos.git $THEOS
# plus an iPhoneOS SDK in $THEOS/sdks (see .github/workflows/build.yml)
make package FINALPACKAGE=1
# .deb lands in ./packages, the dylib is inside it under
# /Library/MobileSubstrate/DynamicLibraries/AppMuteFAB.dylib
```

CI does the same on every push/PR; pushing a `v*` tag publishes a
GitHub Release with `AppMuteFAB.dylib` and the `.deb` attached.

## Project layout

- `Tweak.m` — constructor entry point; installs the FAB on launch/activation.
- `FABController.{h,m}` — the FAB: drag, edge snap, tap, persistence.
- `MuteManager.{h,m}` — central mute state, per-app persistence, live-player registry.
- `Hooks.m` — AVPlayer / AVAudioPlayer / WKWebView swizzles.
- `AppMuteFAB.plist` — substrate filter: `com.apple.UIKit` (any UIKit app).
- `Makefile` / `control` — Theos build (arm64, iOS 15.0+).

## License

MIT — see [LICENSE](LICENSE).

# Aurora OS 6.0 — Flow Edition

A customizable iPhone workspace built with SwiftUI and WebKit. Aurora runs as one iOS app. Its Store adds bundled tools and challenges to the Aurora home screen. It leaves the iPhone launcher and system lock screen unchanged.

<p>
  <img src="docs/home.png" width="300" alt="Aurora home screen with task and focus widgets, paged icons and dock">
  <img src="docs/store.png" width="300" alt="Aurora Store with featured games and tools">
</p>

*Browser captures at 390 × 844 CSS pixels. Device safe areas and fonts may differ.*

## Explore Aurora

- Swipe through home pages, customize the dock, switch wallpapers and themes, or find an app in the grouped library.
- Choose from **1,008 installable entries**, including **300 arcade challenges**. Related challenges share engines with different configurations. Six system entries are counted separately.
- Keep notes, manage tasks, run focus sessions and use calculators, timers, converters and study tools offline.
- Return to recent apps and export local data. The Aurora lock screen is cosmetic. Treat exported backups as private.
- Search Apple's online catalog through StoreKit and the iTunes Search API. External services need a network connection.

## Install on an iPhone

Requires iOS 16 or later, a Mac with Xcode and an Apple account for device signing.

1. Extract the source archive and open **AuroraOS.xcodeproj**.
2. In Xcode, add your Apple account. Select the AuroraOS target, open **Signing & Capabilities**, enable automatic signing, select your team and choose a unique bundle identifier.
3. Connect and trust your iPhone, select it as the destination and enable Developer Mode if prompted. Choose **Product → Run**.

**The Actions IPA is unsigned.** It cannot be installed directly on a stock iPhone. Device deployment requires a signing certificate with its private key and a matching provisioning profile covering the app and intended devices. Xcode can manage development signing. For distribution, use an eligible developer team and the appropriate distribution profile.

## Build

Run from the repository root on macOS with Xcode selected and the iOS SDK installed.

```sh
# Unsigned ARM64 iPhone package
bash unsigned.sh
cd build && shasum -a 256 -c AuroraOS.ipa.sha256
```

The script compiles for the device SDK, packages Payload/AuroraOS.app, extracts the result and checks the executable, platform, resources and signing state. Output goes to **build/AuroraOS.ipa**. These checks do not establish device compatibility by themselves.

For a signed development export, configure signing in Xcode first. From the repository root run `bash build-ipa.sh TEAM_ID your.unique.bundle.id` with your own values, or use **Product → Archive** and export from Organizer. Keep private keys, certificates and profiles outside the repository.

## Tests and releases

```sh
npm install --no-save playwright@1.56.1
npx playwright install webkit
ENGINE=webkit node smoke.cjs
```

With Chrome installed, run `node smoke.cjs` to test Chromium. Set `SCREENSHOTS=1` to refresh the README captures. The suite checks catalog identity and counts, every screen and inline click handler compilation, plus representative navigation, installation, game launch, stopwatch and calculator behavior.

[GitHub Actions](.github/workflows/iphone.yml) runs the WebKit checks and unsigned build on macOS for main, manual dispatch and version tags. Push a tag such as `v6.0.0` to publish a release after verification. Release assets include the unsigned IPA, SHA-256 checksum and matching source archive. Only the release job receives write permission. No Apple credentials are used in CI.

Before distribution, test on a physical iPhone with the keyboard open, check the dock and safe areas, resume timers after backgrounding, relaunch to confirm saved data, and exercise camera, photo selection, backup sharing and StoreKit.

# CloudSurf

<p align="center">
  <img src="https://raw.githubusercontent.com/Omi773/CloudSurf/main/CloudSurf/Assets.xcassets/AppIcon.appiconset/CloudSurf-Dark.svg" alt="CloudSurf app icon" width="128" />
</p>

CloudSurf is a native iOS browser built with SwiftUI and Apple's WebKit engine, with a cloud-first download workflow.

## App icon

CloudSurf uses the supplied hand-sketched compass artwork. iOS automatically displays the light icon in Light Appearance and the dark icon in Dark Appearance from the AppIcon asset's luminosity variants.


## Details

| | |
|---|---|
| Platform | iOS 17+ |
| Framework | SwiftUI + WebKit |
| Bundle ID | `com.omi773.CloudSurf` |
| Current release | `0.1.0` (first release target) |
| Distribution | GitHub Actions — unsigned IPA |
| License | See [LICENSE](LICENSE) |

## Implemented

- Address and web search navigation with back, forward, reload and swipe navigation.
- Multiple independent tabs with switching, closing and persisted tab state.
- Persistent browsing history and bookmarks; saved entries can be reopened.
- Persistent appearance, website dark-mode, page zoom and desktop-site preferences.
- Google OAuth sign-in foundation, Keychain refresh-token storage, Drive folder browsing and resumable uploads.
- Browser download interception with a choice of Google Drive or the app's Documents folder.
- Download status reporting for preparation, upload, completion and failures.
- Built-in starter blocking rules plus an optional AdGuard-compatible subscription importer for basic network host rules.
- Camera and microphone permission mediation with global defaults and per-host Ask / Allow / Block overrides.
- Domain-scoped JavaScript user scripts with enable/disable and delete controls.

## Google Drive setup

Google Drive sign-in will not work until an OAuth client is configured.

1. In Google Cloud Console, create a project and enable the Google Drive API.
2. Configure the OAuth consent screen and create an **iOS OAuth client ID** for bundle identifier `com.omi773.CloudSurf`.
3. Add these repository Actions secrets in **Settings → Secrets and variables → Actions**:
   - `GOOGLE_OAUTH_CLIENT_ID`: the complete iOS client ID ending in `.apps.googleusercontent.com`.
   - `GOOGLE_OAUTH_REVERSED_CLIENT_ID`: the reversed scheme supplied by Google, normally beginning with `com.googleusercontent.apps.`.
4. Run the **iOS Build** workflow again. The workflow passes the secrets to Xcode as build settings; the secrets are not committed to the repository.

Google may require OAuth consent-screen testing or verification for the requested Drive scope. Use test users while the app is in testing.

## Releases

Successful builds on `main` are automatically detected by the **IPA Release** workflow. It downloads the IPA from the latest successful **iOS Build**, creates a GitHub Release, and attaches both the unsigned IPA and a versioned copy of `changelogs/CHANGELOG.md`.

- First release: `v0.1.0`
- Later releases increment the patch version automatically: `v0.1.1`, `v0.1.2`, and so on.
- Bundle identifier: `com.omi773.CloudSurf`
- The release IPA is unsigned and must be signed before installation.

Update `changelogs/CHANGELOG.md` before a build when you want release notes included. The release workflow can also be started manually from **Actions → IPA Release**; it always selects the latest successful iOS build on `main`.

## Build

The GitHub Actions workflow uses a macOS runner, Xcode and XcodeGen to compile an **unsigned iOS device app** and an **unsigned iOS Simulator build**. Each successful run publishes a `CloudSurf-iOS-builds` artifact containing `CloudSurf-unsigned.ipa` and the simulator app ZIP. Download it from the run's **Artifacts** section. The IPA is unsigned and must be signed with a personal/team Apple certificate through a sideloading tool before it can be installed on an iPhone. The simulator ZIP is only for simulator use:

```sh
brew install xcodegen imagemagick
xcodegen generate
xcodebuild -project CloudSurf.xcodeproj -scheme CloudSurf \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

Installing on a physical iPhone requires signing with an appropriate Apple signing identity and provisioning profile. Do not commit certificates, private keys or provisioning profiles; use encrypted GitHub Actions secrets for a future fully signed distribution workflow.

## Current limitations

- AdGuard subscriptions currently import a **basic subset** of network rules such as `||ads.example.com^`, including common resource-type options. Cosmetic rules, exception rules, scriptlets, regex rules and the complete AdGuard syntax are not supported. The built-in starter rules remain active as well.
- Safari Web Extension packages cannot be installed inside a third-party `WKWebView`. CloudSurf instead provides a lightweight domain-scoped user-script manager. Scripts execute in the top-level page only and are not compatible with Safari extension packages or Safari extension APIs.
- Camera and microphone permission decisions support per-host overrides. The saved Location preference is informational only: this iOS 17 deployment does not provide the public per-origin geolocation delegate needed to enforce it inside WebKit.
- Google Drive upload requires a working OAuth configuration, an internet connection and the required Google Drive API consent. WebKit's download delegate requires a local file URL, so Drive downloads are staged in a non-backed-up app support queue while uploading or awaiting retry. Successfully uploaded files are deleted from that queue. CloudSurf cannot stream a WKDownload directly into Drive without local staging.
- GitHub Actions produces an unsigned IPA. A signing identity and provisioning profile are still required for an installable signed build.

## Requirements

- iOS 17+
- Swift 6
- Xcode 16 or newer
- XcodeGen

## Privacy

Google OAuth refresh tokens are stored in the iOS Keychain. Downloads configured for Google Drive are staged in a non-backed-up app support queue until upload succeeds, then removed. Local downloads are saved in CloudSurf's Documents directory and exposed through the Files app.

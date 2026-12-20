# CloudSurf

<p align="center">
  <img src="CloudSurf/Assets.xcassets/AppIcon.appiconset/CloudSurf-Dark.svg" alt="CloudSurf dark app icon" width="112" />
</p>

<p align="center">
  A native iOS browser built with SwiftUI and WebKit.
</p>

## Details

| | |
|---|---|
| Platform | iOS 17+ |
| Framework | SwiftUI + WebKit |
| Bundle identifier | `com.omi773.CloudSurf` |
| Release track | `0.1.x` |
| Build distribution | GitHub Actions — unsigned IPA |
| License | [LICENSE](LICENSE) |

## Add CloudSurf to your sideloading app

Tap the logo for the app you use. The link opens the sideloading app and passes it the CloudSurf source URL so you can add the source directly.

<p align="center">
  <a href="altstore://source?url=https%3A%2F%2Fraw.githubusercontent.com%2FOmi773%2FCloudSurf%2Fmain%2Fsource.json"><img src="docs/sideloaders/altstore.svg" alt="Add CloudSurf source to AltStore" width="190" /></a>
  &nbsp;
  <a href="sidestore://source?url=https%3A%2F%2Fraw.githubusercontent.com%2FOmi773%2FCloudSurf%2Fmain%2Fsource.json"><img src="docs/sideloaders/sidestore.svg" alt="Add CloudSurf source to SideStore" width="190" /></a>
  &nbsp;
  <a href="feather://source/https://raw.githubusercontent.com/Omi773/CloudSurf/main/source.json"><img src="docs/sideloaders/feather.svg" alt="Add CloudSurf source to Feather" width="190" /></a>
</p>

Source URL: [CloudSurf source.json](https://raw.githubusercontent.com/Omi773/CloudSurf/main/source.json)

> The sideloading app must already be installed. CloudSurf builds are distributed as unsigned IPAs, so your app must sign the IPA with a compatible certificate before installation.

## Features

- Web browsing with address and search navigation.
- Back, forward, reload and swipe navigation.
- Multiple tabs with saved tab state.
- Browsing history and bookmarks.
- Light and dark appearance preferences.
- Website dark mode, page zoom and desktop-site controls.
- Google Drive sign-in foundation, folder browsing and uploads.
- Download handling with Google Drive or local Documents storage.
- Download progress and failure status.
- Built-in content blocking and basic AdGuard-compatible host-rule imports.
- Camera and microphone permission controls, including per-site overrides.
- Domain-scoped JavaScript user scripts.

## Google Drive configuration

Google Drive sign-in requires an OAuth client configured for this app.

1. Create a project in Google Cloud Console and enable the Google Drive API.
2. Configure the OAuth consent screen.
3. Create an iOS OAuth client for bundle identifier `com.omi773.CloudSurf`.
4. Add these GitHub Actions repository secrets under **Settings → Secrets and variables → Actions**:
   - `GOOGLE_OAUTH_CLIENT_ID`: the complete iOS OAuth client ID.
   - `GOOGLE_OAUTH_REVERSED_CLIENT_ID`: Google's reversed client ID URL scheme.
5. Run the **iOS Build** workflow.

Google may require consent-screen testing or verification for the requested Drive scope. Add test users while the app is in testing.

## Releases

A push to `main` starts the automated IPA release workflow. It waits for the matching successful iOS build, then creates a GitHub Release with the unsigned IPA and release notes.

- Initial version: `v0.1.0`
- Subsequent versions: patch increments (`v0.1.1`, `v0.1.2`, and so on).
- Release notes source: [`changelogs/CHANGELOG.md`](changelogs/CHANGELOG.md)

Update the changelog before pushing changes intended for a release. Releases can also be started manually from **Actions → IPA Release**.

**The generated IPA is unsigned.** It must be signed with a valid Apple signing identity and provisioning profile before installation on a physical iPhone.

## Build

The **iOS Build** GitHub Actions workflow uses a macOS runner, Xcode and XcodeGen to build:

- An unsigned iOS device app packaged as `CloudSurf-unsigned.ipa`.
- An iOS Simulator app ZIP.

Download the `CloudSurf-iOS-builds` artifact from a successful workflow run.

To build locally:

```sh
brew install xcodegen
xcodegen generate
xcodebuild -project CloudSurf.xcodeproj -scheme CloudSurf \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

## Known limitations

- AdGuard support covers a basic subset of network host rules. Cosmetic rules, scriptlets, regex rules and the complete AdGuard syntax are not supported.
- Safari Web Extension packages and Safari extension APIs are not supported inside WKWebView. CloudSurf provides its own domain-scoped user-script manager.
- Camera and microphone permissions support per-host overrides. The saved Location preference is informational and is not enforced as a per-origin WebKit permission.
- Google Drive uploads require valid OAuth configuration, network access and the required API consent. WebKit downloads are staged locally in the app support queue before upload.
- GitHub Actions currently produces an unsigned IPA. Physical-device installation requires signing.

## Requirements

- iOS 17 or later
- Swift 6
- Xcode 16 or later
- XcodeGen

## Privacy

Google OAuth refresh tokens are stored in the iOS Keychain. Downloads destined for Google Drive are temporarily staged in the app's non-backed-up support directory and removed after a successful upload. Local downloads are stored in the app's Documents directory and are accessible through the Files app.

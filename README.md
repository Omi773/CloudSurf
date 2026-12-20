# CloudSurf

<p align="center">
  <img src="CloudSurf/Assets.xcassets/AppIcon.appiconset/CloudSurf-Dark.svg" alt="CloudSurf app icon" width="104" />
</p>

<p align="center">
  A native iOS browser built with SwiftUI and WebKit.
</p>

## Project

CloudSurf is an iOS browser focused on a native interface and practical browsing tools, with optional Google Drive integration for file storage.

| Detail | Value |
|---|---|
| Platform | iOS 17 and later |
| UI and browser engine | SwiftUI and WebKit |
| Bundle ID | `com.omi773.CloudSurf` |
| Swift | Swift 6 |
| License | [See LICENSE](LICENSE) |

## Add the source

CloudSurf provides a source for compatible sideloading apps:

**[CloudSurf source.json](https://raw.githubusercontent.com/Omi773/CloudSurf/main/source.json)**

The source lists the latest published build and up to five previous successful development builds when available. Builds are distributed as unsigned IPAs. Your sideloading app must sign an IPA with a compatible certificate before installing it on a physical device.

## Features

- Web browsing with address-bar and search navigation.
- Back, forward, reload and swipe navigation.
- Multiple tabs with saved tab state.
- Browsing history and bookmarks.
- Light and dark appearance preferences.
- Website dark mode, page zoom and desktop-site controls.
- Google Drive sign-in foundation, folder browsing and uploads.
- Downloads stored locally or uploaded to Google Drive.
- Download progress and failure status.
- Basic host-rule content blocking and AdGuard-compatible host-rule imports.
- Camera and microphone permission controls with per-site overrides.
- Domain-scoped JavaScript user scripts.

## Google Drive setup

Google Drive integration requires an OAuth client configured for CloudSurf.

1. Create a project in Google Cloud Console and enable the Google Drive API.
2. Configure the OAuth consent screen.
3. Create an iOS OAuth client using bundle ID `com.omi773.CloudSurf`.
4. Add these repository secrets in **Settings → Secrets and variables → Actions**:
   - `GOOGLE_OAUTH_CLIENT_ID` — the complete iOS OAuth client ID.
   - `GOOGLE_OAUTH_REVERSED_CLIENT_ID` — the reversed client ID used as the URL scheme.
5. Run the **iOS Build** workflow.

Google may require test users to be added while the OAuth consent screen is in testing.

## Builds and releases

GitHub Actions builds CloudSurf on a macOS runner using Xcode and XcodeGen.

The **iOS Build** workflow produces:
- `CloudSurf-unsigned.ipa` for iOS devices.
- An iOS Simulator app ZIP.

Download the `CloudSurf-iOS-builds` artifact from a successful workflow run. Build artifacts are temporary and expire according to the workflow's retention setting.

The **IPA Release** workflow publishes a GitHub Release after its matching iOS build succeeds. Release notes are maintained in [changelogs/CHANGELOG.md](changelogs/CHANGELOG.md).

**Important:** GitHub Actions produces an unsigned IPA. It must be signed with a valid Apple signing identity and provisioning profile before it can be installed on a physical iPhone.

## Build locally

Requirements:
- macOS
- Xcode 16 or later
- XcodeGen
- iOS 17 SDK or later

Generate the Xcode project and build for the iOS Simulator:

```sh
brew install xcodegen
xcodegen generate
xcodebuild -project CloudSurf.xcodeproj -scheme CloudSurf \\
  -destination 'generic/platform=iOS Simulator' \\
  CODE_SIGNING_ALLOWED=NO build
```

## Current limitations

- Content blocking implements a basic subset of host-based rules; it is not the full AdGuard engine.
- CloudSurf's user scripts are managed by domain and are not Safari Web Extensions.
- Camera and microphone permissions support per-site overrides. The saved Location preference is informational and is not enforced as a per-origin WebKit permission.
- Downloads are staged locally before being uploaded to Google Drive.
- Physical-device installation requires a separately signed IPA.

## Privacy

Google OAuth refresh tokens are stored in the iOS Keychain. Files uploaded to Google Drive are temporarily staged in the app's non-backed-up support directory and removed after a successful upload. Local downloads are stored in the app's Documents directory and can be accessed through the Files app.

# CloudSurf

CloudSurf is a native iOS browser built with SwiftUI and Apple's WebKit engine, with a cloud-first download workflow.

## Implemented

- Address and web search navigation with back, forward, reload and swipe navigation.
- Multiple independent tabs with switching, closing and persisted tab state.
- Persistent browsing history and bookmarks; saved entries can be reopened.
- Persistent appearance, website dark-mode, page zoom and desktop-site preferences.
- Google OAuth sign-in foundation, Keychain refresh-token storage, Drive folder browsing and resumable uploads.
- Browser download interception with a choice of Google Drive or the app's Documents folder.
- Download status reporting for preparation, upload, completion and failures.
- Built-in starter rules for common advertising and tracking domains.
- Camera and microphone permission mediation using the browser's selected Ask / Allow / Block choices.

## Google Drive setup

Google Drive sign-in will not work until an OAuth client is configured.

1. In Google Cloud Console, create a project and enable the Google Drive API.
2. Configure the OAuth consent screen and create an **iOS OAuth client ID** for bundle identifier `com.omi773.CloudSurf`.
3. Add these repository Actions secrets in **Settings → Secrets and variables → Actions**:
   - `GOOGLE_OAUTH_CLIENT_ID`: the complete iOS client ID ending in `.apps.googleusercontent.com`.
   - `GOOGLE_OAUTH_REVERSED_CLIENT_ID`: the reversed scheme supplied by Google, normally beginning with `com.googleusercontent.apps.`.
4. Run the **iOS Build** workflow again. The workflow passes the secrets to Xcode as build settings; the secrets are not committed to the repository.

Google may require OAuth consent-screen testing or verification for the requested Drive scope. Use test users while the app is in testing.

## Build

The GitHub Actions workflow uses a macOS runner, Xcode and XcodeGen to compile an **unsigned iOS device app** and an **unsigned iOS Simulator build**. Each successful run publishes a `CloudSurf-iOS-builds` artifact containing `CloudSurf-unsigned.ipa` and the simulator app ZIP. Download it from the run's **Artifacts** section. The IPA is unsigned and must be signed with a personal/team Apple certificate through a sideloading tool before it can be installed on an iPhone. The simulator ZIP is only for simulator use:

```sh
brew install xcodegen
xcodegen generate
xcodebuild -project CloudSurf.xcodeproj -scheme CloudSurf \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

Installing on a physical iPhone requires signing with an appropriate Apple signing identity and provisioning profile. Do not commit certificates, private keys or provisioning profiles; use encrypted GitHub Actions secrets for a future fully signed distribution workflow.

## Current limitations

- The built-in content blocker is a small starter ruleset, **not the full AdGuard filter ecosystem** or a subscription-list parser.
- Safari app extensions cannot be installed directly inside a third-party `WKWebView`. CloudSurf would need its own compatible in-app extension system instead.
- iOS/WebKit controls geolocation permission prompts; the current location preference is saved but is not yet a per-site geolocation enforcement layer.
- A complete in-app extension manager is not implemented yet.
- Google Drive upload requires a working OAuth configuration and network access. Drive downloads use a temporary app-managed file while the upload runs; successful uploads are removed from that temporary location.

## Requirements

- iOS 17+
- Swift 6
- Xcode 16 or newer
- XcodeGen

## Privacy

Google OAuth refresh tokens are stored in the iOS Keychain. Downloads configured for Google Drive are staged temporarily during transfer and removed after a successful upload. Local downloads are saved in CloudSurf's Documents directory and exposed through the Files app.

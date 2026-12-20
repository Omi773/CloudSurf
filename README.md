# CloudSurf

A native iOS browser focused on privacy and cloud-first downloads.

## Product direction

- Native SwiftUI interface powered by Apple's WebKit browser engine.
- Google Drive as a first-class download destination, with manual folder selection.
- Optional local downloads to On My iPhone.
- AdGuard-compatible content filtering.
- Website dark mode, page zoom and desktop-site mode.
- Per-site microphone, camera and location permission controls.
- Browsing history, bookmarks and tab management.

## Current implementation

The initial project foundation includes XcodeGen project configuration, a SwiftUI application entry point, WKWebView navigation and browser state, address/search controls, persistent history and bookmarks, appearance and privacy settings, and an initial downloads screen.

Some settings are UI foundations and are not yet connected to their underlying services. Google OAuth and Drive uploads, content-filter rules, website permission mediation, tab persistence and actual download transfer handling remain planned implementation work.

## Build

Install Xcode and XcodeGen, then run:

    brew install xcodegen
    xcodegen generate
    xcodebuild -project CloudSurf.xcodeproj -scheme CloudSurf -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build

## Requirements

- iOS 17+
- Swift 6
- Xcode 16 or newer
- XcodeGen

## Privacy

CloudSurf should request camera, microphone and location access only when a website requests the corresponding capability and the user permits it. Google Drive access will use OAuth and the minimum required Drive scopes. Never commit OAuth client secrets, signing certificates or private keys.

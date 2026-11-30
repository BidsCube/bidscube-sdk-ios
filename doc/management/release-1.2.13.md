# Release 1.2.13 — Summary

**Version:** 1.2.13  
**Tag:** `v1.2.13`  
**Release date:** 2026-11-30  
**Focus:** App Store privacy manifest, ATT/IDFA, no-fill HTTP handling, WKWebView lifecycle

## Highlights

- **Privacy manifest** — `bidscubeSdk/PrivacyInfo.xcprivacy` in SPM resources and CocoaPods `resource_bundles`.
- **ATT / IDFA** — authorized tracking only; zero UUID when denied; COPPA gate in `DeviceInfo`.
- **noFill** — HTTP 204 / empty body → `NetworkError.noFill` (**-9**); banner/image callbacks propagate `errorCode`.
- **WKWebView** — `deinit` / `cleanup()` stops loading and clears delegates on ad views.
- **Tests** — URLProtocol mocks for ad fetch; weak teardown checks for web ad wrappers.

## Sign-off

- [ ] `pod lib lint bidscubeSdk.podspec --allow-warnings`
- [ ] `xcodebuild test` — `NetworkManagerTests`, `WebViewLifecycleTests`
- [ ] ATT off/on on device; verify `ifa` in request logs
- [ ] SSP 204 → `onAdFailed` with code -9
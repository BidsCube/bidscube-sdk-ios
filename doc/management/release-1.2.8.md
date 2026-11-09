# Release 1.2.8 — Summary

**Version:** 1.2.8  
**Tag:** `v1.2.8`  
**Focus:** Rewarded leave-confirm, honest ad-view callbacks, testable parsers/HTTP

## Highlights

- **Rewarded close confirm** — `RewardedClosePrompt` on the IMA rewarded path. Leave before `.COMPLETE` forfeits `onUserRewarded`; Keep watching resumes IMA.
- **`get*AdView` callbacks** — banner / image / native fire `onAdLoaded` + `onAdDisplayed` after parse/load, or `onAdFailed` on network/parse error. Removed the 1s facade timers.
- **Parsers** — `NativeAdParser`, `AdmMarkupExtractor`, `ClickURLExtractor`, `AdResponseEnvelope` (internal) with unit tests.
- **HTTP** — `HTTPClient` + `SDKServices.httpClient` (default `NetworkManager`) for ad requests and native impression trackers.
- **Logging** — `SDKLogger` delegates to `Logger`.
- **QA apps** — publisher CTV MP4s for interstitial (15s skip, no Close) and rewarded (leave-confirm) in `testApp-ios` and Apple TV `testApp-tvos`.

## Sign-off

- [ ] `xcodebuild test` — parser / URL / SKAd / config / rewarded-copy suites
- [ ] Rewarded: close mid-play → dialog; Leave → no reward; Keep watching → resume
- [ ] Interstitial QA: Skip after 15s, no Close chrome
- [ ] `getImageAdView` / `getNativeAdView` loaded after content, not after 1s

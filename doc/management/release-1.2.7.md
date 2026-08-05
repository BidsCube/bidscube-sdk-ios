# Release 1.2.7 — Summary

**Version:** 1.2.7  
**Tag:** `v1.2.7`  
**Focus:** Video interstitial UX — `autoClose`, skip policy, end card

## Highlights

- **`SDKConfig.Builder().autoClose(_:)`** — default `false`; when `true`, dismiss fullscreen video after complete/skip (no end card, `onAdClosed` once).
- **Skip countdown** — default **15 seconds** on all video interstitials; VAST `<Linear skipoffset>` overrides when present.
- **End card** — only when VAST includes `<CompanionAds>` / `<Companion>` with `StaticResource`, `HTMLResource`, or `IFrameResource`; **no close button** on end card.
- **Companion tracking** — fire companion view/click tracking URLs from VAST.
- **Session policy** — `VideoInterstitialSessionPolicy` + unit tests for post-video behavior.

## Sign-off

- [ ] `xcodebuild build -target bidscubeSdk`
- [ ] Video interstitial: skip at 15s (or VAST offset)
- [ ] Video interstitial with Companion: end card after video, no ✕ on end card
- [ ] `autoClose(true)`: dismiss after complete/skip, no end card
- [ ] `autoClose(false)` without Companion: last frame + manual ✕

See [release-1.2.6.md](release-1.2.6.md) for `user_id` on ad requests.

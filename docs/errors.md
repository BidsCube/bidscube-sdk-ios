# BidsCube iOS SDK — Error codes

Public error codes are defined in `Constants.ErrorCodes` and surfaced through `onAdFailed(placementId, errorCode, errorMessage)`.

| Code | Name | Meaning |
|------|------|---------|
| -1 | `invalidURL` | Request URL could not be built or SDK not initialized |
| -2 | `networkError` | Transport failure, unreachable network |
| -3 | `invalidResponse` | Empty body or non-HTTP response |
| -4 | `parsingError` | Response could not be parsed into ad markup |
| -5 | `timeoutError` | Request timed out |
| -6 | `consentError` | Consent gate (reserved) |
| -7 | `presenterUnavailable` | No host view controller / window scene for fullscreen presentation |
| -8 | `invalidAdMarkup` | VAST/HTML/native markup unusable for playback or render |
| -9 | `noFill` | HTTP 204 / empty fill — not a transport error |

Network layer: `NetworkError.noFill` maps to **-9**.
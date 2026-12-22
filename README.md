# Proofs for #1335: the close cross of the Pro hub does nothing on iPad

Proof-only branch, never merged. Filmed on headless simulators, Debug builds.

## Before (develop, `26fba91f`)

- `ipad-26.5-before.mp4`: iPad, iPadOS 26.5. Taps land on the cross of the Pro hub, the hub stays open.

## After

In each video, the cross closes the paywall, then the Pro hub.

| Video | System | Layout | Build |
| --- | --- | --- | --- |
| `ipad-26.5-fullscreen-after.mp4` | iPadOS 26.5 | Full screen apps | `459c41b2` |
| `ipad-26.5-stage-manager-after.mp4` | iPadOS 26.5 | Stage Manager, left half | `459c41b2` |
| `ipad-26.5-split-after.mp4` | iPadOS 26.5 | Side by side with Reminders | `8e6ab906` |
| `ipad-26.5-window-after.mp4` | iPadOS 26.5 | Floating window | `8e6ab906` |
| `ipad-27.2-window-after.mp4` | iPadOS 27.2 | Floating window | `459c41b2` |
| `iphone-26.5-after.mp4` | iOS 26.5 | iPhone 17 | `459c41b2` |

`8e6ab906` is the first commit of the PR. The second one, `459c41b2`, changes only the recording screen's cross for the user.

The captures (`*.png`) show the hub, the paywall and the recording screen's cross in the same layouts.

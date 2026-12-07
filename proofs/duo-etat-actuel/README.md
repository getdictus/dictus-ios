# Dictus on the iPhone Duo simulator, current state (not optimised)

Proof only. Never merged, no PR.

- Build: develop `36049b92`, Debug, iOS Simulator.
- Device: simulator `iris-duo` (iPhone Duo, iPhone19,4), iOS 27.2 (24B91016s), Xcode 27.2 (27B52).
- Every capture is the **folded** (cover) screen, 466x678 pt. The simulator has two panels
  (cover 1398x2034 px, inner 2007x2853 px). The fold is switched only by the hinge slider of
  DeviceHub's device window; `simctl` has no fold command and `simctl io screenConfig power` does
  not switch panels, so no unfolded capture was made headlessly.
- The iOS Simulator ships no Notes app: Reminders (new reminder) stands in for it.
- Input was driven by a throwaway XCUITest runner (axe's HID taps do not reach this device type).
- Onboarding stopped at the microphone permission (not answered); finished through the App Group
  flag `dictus.hasCompletedOnboarding`, as `scripts/simulator-smoke-test.sh` does.
- The video is cut and sped up (3x to 6x) from a 12-minute `simctl io recordVideo`.

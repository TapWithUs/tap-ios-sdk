---
name: tapkit-build-an-app
description: Build a complete iOS app or interactive experience controlled by a TAP device. Use when the user asks to build, make, or create something with their Tap, including games, presentations, media control, or creative tools.
---

# Build an iOS app with a TAP

The user may not be a developer. Keep the project small, explain how to run it in Xcode in plain words, and test with the real device. There is no TAP simulator.

## Workflow

1. **Ask** only what is missing: device (Tap Strap, Tap Strap 2, TapXR, or TapBand), UIKit or SwiftUI, and what the app should do. TapBand is coming soon, same BLE API as TapXR, not for sale: https://www.tapwithus.com/tapband-waitlist/ — still build against that API.
2. **Connect first.** Use `tapkit-getting-started`. Confirm `tapped` prints a combination before building anything else.
3. **Pick the input** and load that skill:
   - finger taps and combos: `tapkit-tapping`
   - swipes, pinches, fist: `tapkit-air-gestures` (TapXR / TapBand processed layer)
   - pointer, tilt, rotation: `tapkit-motion`
   - twist-to-adjust value: `tapkit-knob`
   - directions, select, drag or rotate: `tapkit-dpad`
   - data recording: `tapkit-raw-sensors`
   - standby and wake: `tapkit-standby`
4. **Pick the output** from the table below.
5. **Build one interaction, have the user try it, then add the next.**
6. **Give feedback:** show something on screen. For haptics, follow the Haptics section below and wait for the human to approve the plan before you wire `vibrate(durations:)`.
7. **Deliver** an Xcode project that builds the app with TAPKit embedded. Tell the user to select their iPhone, trust the developer certificate, pair the Tap in Settings, and press Run.

## Core pattern

Delegate methods already run on the main queue. Update UI in them. Do not parse, log, or compute a model there if it takes more than a moment; hop to a background queue and come back to the main queue to draw.

```swift
final class TapSession: TAPKitDelegate {
    var onTap: ((UInt8) -> Void)?

    func start() {
        TAPKit.sharedKit.addDelegate(self)
        TAPKit.sharedKit.setDefaultTAPInputMode(.controller(), immediate: true)
        TAPKit.sharedKit.setDefaultTAPXRState(.tapping(), applyImmediate: true)
        TAPKit.sharedKit.start()
    }

    func tapped(identifier: String, combination: UInt8, multitap: UInt8) {
        onTap?(combination)
    }
}
```

SwiftUI: own a `TapSession` on an `ObservableObject`, publish the latest event, and render from that. The delegate is still a class. Do not make the SwiftUI view itself the delegate unless it is a `UIViewController`.

## Air gestures

On TapXR and TapBand, TAPKit post-processes the raw class stream automatically (100 ms hold-release debounce, 300 ms swipe lockout, 200 ms cooldown, hold latching) and delivers edges on `tapXRAirGestured`. Use that callback. Do not filter those events a second time. Details and the raw table: `tapkit-air-gestures`.

```swift
func tapXRAirGestured(identifier: String, gesture: TAPXRAirGesture) {
    switch gesture {
    case .SwipeLeft: previousItem()
    case .ClickIndex: selectItem()
    case .DragIndex: beginGrab()
    case .Drop: endGrab()
    default: break
    }
}
```

## Haptics

Use haptics to tell the user that a gesture has been registered, without overwhelming them.

- **Agree on a plan first.** Before wiring in any haptic, follow the verification instruction in this section: propose which events buzz, with which pattern and duration, and wait for the human's approval.
- **One haptic per registered gesture.** Vibrate once when an actionable gesture is detected. Do not vibrate on repeated packets, every knob step, continuous dragging or cursor movement. If one gesture produces several events, choose one of them.
- **Send the vibration** with `TAPKit.sharedKit.vibrate(durations:forIdentifiers:)`. Pass alternating on and off durations in milliseconds, starting with on, in 10 ms steps. A sequence can contain up to 18 values. The minimums in this guidance are stricter than the values the SDK technically accepts.

| Device | Motors | Single haptic | Bursts |
|--------|--------|---------------|--------|
| TapXR, Tap Strap, Tap Strap 2 | TapXR: ERM, more prominent vibration | At least 100 ms | At least 50 ms per pulse |
| TapBand | LRA, subtler vibration | 100 ms | 40 ms per pulse |
| TapWB, TapClip | LRA, subtler vibration | 100 ms | 40 ms per pulse |

- Never go below these minimums. On TapXR, Tap Strap and Tap Strap 2, a single haptic is at least 100 ms; 50 ms pulses are only for bursts, for example 50 ms on, 100 ms off, 50 ms on. On TapBand, TapWB, and TapClip, use 100 ms for a single haptic and 40 ms per pulse in bursts. Limit bursts to 3 pulses, with at least a 100 ms pause between pulses.
- Several or unknown devices. If the app supports several device models, use the longest values: those for TapXR, Tap Strap and Tap Strap 2. If the device is unknown, ask the developer which device the app targets, and use the same longer values until then.
- **Reserve bursts** for less frequent events, such as an error or the end of a mode, so they remain distinct from ordinary confirmations.
- **Follow the approved plan.** Wire in exactly the haptics the human approved. Do not add separate settings to turn individual haptics on or off.

**Verify the haptics plan with the human.** Before adding or changing any vibration code, show the human a haptics plan. For each device the app supports, list every event that will vibrate, why it needs feedback, and the pattern: each vibration and pause in milliseconds, plus the total duration. Also list the main events that will stay silent. Check that every vibration meets the minimum for that device and that a single gesture does not trigger several vibrations. Combine the recommendations from all skills used in the app into one plan. Do not wire in haptics until the human explicitly approves the plan, even when copying a template that already contains vibrations. If the human requests changes, show the revised plan and wait again. Ask again if a later change adds a haptic event or changes a pattern. Wire in only the approved plan, without adding settings to enable or disable individual haptics.

## Standby

TapXR and TapBand can enter standby. Read `tapkit-standby` for the default double-pinch path and the host-only path.

## Output patterns

| Output | How |
|--------|-----|
| On-screen UI | UIKit views or SwiftUI. Show "Waiting…", "Connected", "Disconnected". |
| The Tap types letters | `TAPInputMode.text()` while a text field is focused. The delegate will not see those taps. |
| System cursor | `TAPInputMode.controllerWithMouseHID()` and AssistiveTouch (iOS 13+). |
| Sound | `AVAudioEngine` or a short `AVAudioPlayer` in the app bundle. |
| Another app | Not from this SDK. iOS apps do not inject global key presses. |

Add on-screen buttons that perform the same actions as the taps, so the UI can be tried without a device.

## Rules

- Do not modify TAPKit to make an app work. Call the public API in `README.md`.
- Do not add CocoaPods, SwiftPM, or Carthage instructions. This SDK is an embedded `TAPKit.framework` (build the TAPKit scheme, then Embed & Sign). There is no `Package.swift` or podspec.
- Do not invent enum cases, Bluetooth UUIDs, or a scanning API.
- Pairing happens in Settings → Bluetooth before launch.
- If the device does not connect or taps do not arrive, use the troubleshooting table in `tapkit-getting-started`.
- Unity games in this repository use `TAPKitUnityBridge`, which is a separate C callback surface. A normal iOS app should use `TAPKitDelegate`, not the Unity bridge.
- Read the Haptics section in this skill, and get the human's approval for the haptics plan before wiring it in.
- For standby, use `tapkit-standby`.

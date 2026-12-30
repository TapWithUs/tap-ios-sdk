---
name: tapkit-knob
description: Build a virtual knob on TapXR or TapBand. A pinch-hold (DragIndex through DragPinky) grabs a value and wrist roll turns it up or down. Drop releases. Use for knob, dial, twist, volume, brightness, or continuous value control.
---

# Knob (pinch-hold + twist)

TapXR (current developer firmware) and TapBand. It needs processed air-gesture holds and IMU roll. Tap Strap does not emit `Drag*` / `Drop` plus orientation together. Same idea as the Knob in the TAP_EV sandbox (https://tapwithus.github.io/TAP_EV/). TapBand is coming soon, same BLE API: https://www.tapwithus.com/tapband-waitlist/

## How it works

1. The user holds a pinch. `tapXRAirGestured` fires once with `DragIndex`, `DragMiddle`, `DragRing`, or `DragPinky` (raw 5–8). That **grabs** a knob. Each finger is its own knob, so one hand controls four values.
2. While the pinch is held, `tapDidChangeOrientation` `roll` turns the knob. The roll at the next sample after the grab is the reference. Every `stepDegrees` of roll away from it is one step. Clockwise rotation is a negative change in the roll angle. Counterclockwise rotation is a positive change in the roll angle. This applies to both left and right hands. By default, clockwise increases the value and counterclockwise decreases it, as with volume or brightness. To reverse this, set the knob so that clockwise decreases the value and counterclockwise increases it.
3. The user relaxes. The SDK emits a single `Drop` (raw 9). That **releases** the knob.

iOS does not deliver the repeating raw firmware class indexes (100–114) on this callback. TAPKit has already turned that stream into one drag edge and one drop edge, so there is nothing to debounce and no run of "none" packets to count. See `tapkit-air-gestures` for the raw table and the processed layer.

```mermaid
stateDiagram-v2
  idle --> grabbed: DragIndex..DragPinky
  grabbed --> grabbed: roll delta >= stepDegrees gives +/- steps
  grabbed --> idle: Drop
```

## Use the template

Copy [scripts/KnobTracker.swift](scripts/KnobTracker.swift). It has no Bluetooth in it. TAPKit-Example compiles that same file into the Knob / D-Pad screen (`GestureSampleViewController`). The example target is Swift 4, and the script stays on that syntax.

- `onGesture(rawValue)` returns `"start"`, `"release"`, or `nil`. Pass `gesture.rawValue` from `tapXRAirGestured`.
- `onRoll(roll)` returns signed steps, or 0 when idle. Pass `roll` from `tapDidChangeOrientation`. With the default `clockwiseIncreases = true`, clockwise returns positive steps.
- `clockwiseIncreases` defaults to `true`. Set it to `false` to make clockwise decrease the value.
- `active` is the knob index 0–3 (index, middle, ring, pinky pinch) or `nil`.

Required device setup, after `start()` and `tapConnected`:

```swift
let ids = [identifier]
TAPKit.sharedKit.setTAPInputMode(.controller(), forIdentifiers: ids)
TAPKit.sharedKit.setFeature(.modelDetection, enabled: true, forIdentifiers: ids)
TAPKit.sharedKit.setFeature(.imuMotionData, enabled: true, forIdentifiers: ids)
TAPKit.sharedKit.setVisionSensorModel(.airGesture, forIdentifiers: ids)
TAPKit.sharedKit.setVisionSensorOpMode(.stream, forIdentifiers: ids)
```

On TapXR and TapBand, `setTAPXRState(.airMouse(), forIdentifiers: ids)` with controller mode is the shorter path. It selects the air-gesture model and leaves IMU motion on.

Wiring:

```swift
func tapXRAirGestured(identifier: String, gesture: TAPXRAirGesture) {
    switch knob.onGesture(gesture.rawValue) {
    case "start":
        TAPKit.sharedKit.vibrate(durations: [100], forIdentifiers: [identifier])
    case "release":
        break
    default:
        break
    }
}

func tapDidChangeOrientation(roll: Int, pitch: Int, yaw: Int) {
    let steps = knob.onRoll(Double(roll))
    guard steps != 0, let index = knob.active else { return }
    values[index] = min(100, max(0, values[index] + steps))
}
```

`tapDidChangeOrientation` has no identifier. Use one Tap for a knob screen.

## Tuning

| Setting | Default | Effect |
|---------|---------|--------|
| `stepDegrees` | 2 | Degrees of roll per step. Larger is slower and more precise. 1–2 for a fine value, 5–10 for menu items. |
| `clockwiseIncreases` | `true` | Clockwise increases the value. Set `false` so clockwise decreases it. |

- Read the Haptics section in `tapkit-build-an-app`, and get the human's approval for the haptics plan before wiring it in. Propose one 100 ms vibration on knob grab. Do not buzz on every step.
- Clamp the value.
- Roll wraps at ±180. `KnobTracker.wrapDegrees` uses the short arc, so crossing the wrap is a few degrees, not a jump of about 360.

Standby: `tapkit-standby`.

## Ideas

- Four properties of one object: index pinch = size, middle = brightness, ring = opacity, pinky = roundness.
- Scroll a list: one step is one row, with `stepDegrees = 8`.

See also `tapkit-dpad` (pinch-hold that chooses rotate or drag) and `tapkit-air-gestures`.

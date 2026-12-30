---
name: tapkit-standby
description: Handle TapXR and TapBand standby and wake. By default the device enters and leaves standby on a double pinch. The app can take over every transition. Use for standby, wake, sleep, inactivity timeout, or standbyGestureDetection.
---

# Standby (TapXR and TapBand)

Standby applies to TapXR and TapBand. Tap Strap does not use this path.

Standby gesture detection (`standbyGestureDetection`) controls autonomous standby transitions. It is on by default. When it is on, the device IMU detects a double pinch: a double pinch while the device is active puts it into standby, and a double pinch during standby wakes it. The device changes state on its own. There is no separate double-pinch event; the app receives the resulting state change through `tapChangedStandbyState(identifier:isInStandby:)`.

- In standby, the camera is off and Bluetooth stays connected. Raw IMU data keeps streaming if that feature is enabled.
- Double pinches are ignored while haptics are playing and for 500 ms after any standby transition.
- The app can get or set the standby state at any time.
- On wake, the device restores the IMU settings, the detectors, the feature flags (which are kept during standby), and the camera with the last operating mode and model set by the app. The app does not need to re-apply anything. An operating mode or model set during standby is applied on wake.
- Default settings return only after a reboot or a wake from hibernation.

Keep the feature name `standbyGestureDetection`.

```swift
TAPKit.sharedKit.setFeature(.standbyGestureDetection, enabled: true, forIdentifiers: [id])
TAPKit.sharedKit.getFeature(.standbyGestureDetection, forIdentifier: id) { enabled in ... }
TAPKit.sharedKit.setStandbyState(true, forIdentifiers: [id])
TAPKit.sharedKit.getStandbyState(forIdentifier: id) { isInStandby in ... }
```

`setFeature` and `setStandbyState` queue a write. They do not confirm that the device applied it. Read the value back when the app must know the result.

Register `tapChangedStandbyState` and read the current standby state after connecting or reconnecting. Stop any inactivity timer on disconnect.

## (a) Default: the device handles double pinch

Leave standby gesture detection on, or turn it back on if the app previously disabled it. Listen for `tapChangedStandbyState` to keep the UI in sync, pause inactivity timing during standby, and ignore vision events until the device is active. Double pinch wakes the device.

Optionally, the app can also send the device to standby after 10–20 seconds of inactivity or when it recognizes a dedicated vision gesture, such as a fist hold. Reset the inactivity timer on meaningful gestures, not on continuous sensor data. The app implements the timer itself. Serialize calls to enter standby so a timeout and a vision gesture do not send the same transition twice.

```swift
let kit = TAPKit.sharedKit
var standby = false
let id: String = identifier

func syncStandby(_ isInStandby: Bool) {
    standby = isInStandby
    showStandby(isInStandby)
    if isInStandby {
        stopInactivityTimer()
    } else {
        restartInactivityTimer()        // device restored its settings
    }
}

func tapChangedStandbyState(identifier: String, isInStandby: Bool) {
    guard identifier == id else { return }
    DispatchQueue.main.async { self.syncStandby(isInStandby) }
}

func connect() {
    kit.getStandbyState(forIdentifier: id) { isInStandby in
        guard let isInStandby = isInStandby else { return }
        DispatchQueue.main.async { self.syncStandby(isInStandby) }
    }
}

func enterStandby() {                   // optional: timeout or fist hold
    guard !standby else { return }
    kit.setStandbyState(true, forIdentifiers: [id])
}
```

`showStandby`, `stopInactivityTimer`, and `restartInactivityTimer` are the app's own functions. After a host-initiated change, the app can read `getStandbyState` to confirm it.

## (b) Host-only: the app controls every transition

Turn standby gesture detection off. The device no longer enters or leaves standby on a double pinch, and only the app changes the standby state. The user then has no gesture to wake the device, so the app must provide its own wake path, such as a Wake button, before sending the device to standby. Keep using `tapChangedStandbyState` and read the current state after connecting.

When switching to host-only control, read back the feature and send the device to standby only after confirming that standby gesture detection is off.

```swift
func useHostOnly() {
    ensureWakeButton()
    kit.setFeature(.standbyGestureDetection, enabled: false, forIdentifiers: [id])
    kit.getFeature(.standbyGestureDetection, forIdentifier: id) { enabled in
        guard enabled == false else { return }
        // Host-only control is confirmed. The app may now send the device to standby.
    }
}

func onWakeButton() {                   // host-only wake path
    kit.setStandbyState(false, forIdentifiers: [id])
}
```

`ensureWakeButton` is the app's own function.

## Haptics

Read the Haptics section in `tapkit-build-an-app`, and get the human's approval for the haptics plan before wiring it in. Entering or leaving standby vibrates only if the approved plan includes that event.

## Docs

- Feature and standby APIs: `README.md` in the SDK repository
- Air gestures: `tapkit-air-gestures`

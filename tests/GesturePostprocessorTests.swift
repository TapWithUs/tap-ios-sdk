import Foundation

func expect(_ condition: Bool, _ message: String) {
    if !condition {
        fputs("FAIL: \(message)\n", stderr)
        exit(1)
    }
}

func makeProcessor() -> GesturePostprocessor {
    return GesturePostprocessor(holdDebounce: true, aggregatedDoubles: false)
}

func edges(_ processor: GesturePostprocessor, _ classIndex: Int, now: Double) -> [TAPXRAirGesture] {
    let step = processor.call(classIndex, now: now)
    guard let current = GesturePostprocessor.ToTapXRV2AirGesture(step.current),
          let previous = GesturePostprocessor.ToTapXRV2AirGesture(step.previous) else {
        return []
    }
    return TAPXRV2AirGestureConverter.convert(current: current, previous: previous)
}

// Production cooldown starts lastFiredAt at 0 and reads CLOCK_MONOTONIC, which is
// far above 0. Tests use a base time so the first event is outside that window.
let t0 = 10.0

func testHoldReleaseUsesTime() {
    let processor = makeProcessor()
    expect(processor.call(110, now: t0 + 0.00).current == 110, "hold latches")
    expect(processor.call(100, now: t0 + 0.01).current == 110, "first idle keeps the hold")
    expect(processor.call(100, now: t0 + 0.10).current == 110, "idle under 150 ms keeps the hold")
    expect(processor.call(100, now: t0 + 0.159).current == 110, "idle at 149 ms keeps the hold")
    expect(processor.call(100, now: t0 + 0.161).current == 100, "idle at 151 ms releases the hold")
}

func testHoldReleaseCancelsOnNonIdle() {
    let processor = makeProcessor()
    _ = processor.call(110, now: t0 + 0.00)
    expect(processor.call(100, now: t0 + 0.01).current == 110, "idle starts the release window")
    expect(processor.call(110, now: t0 + 0.05).current == 110, "hold frame cancels the pending release")
    expect(processor.call(100, now: t0 + 0.06).current == 110, "new idle window starts")
    expect(processor.call(105, now: t0 + 0.10).current == 110, "non-idle cancels the pending release")
    expect(processor.call(100, now: t0 + 0.11).current == 110, "idle after cancel starts again")
    expect(processor.call(100, now: t0 + 0.25).current == 110, "140 ms of idle is not enough")
    expect(processor.call(100, now: t0 + 0.26).current == 100, "150 ms of idle releases")
}

func testCooldownStartsAfterConfirmedRelease() {
    let processor = makeProcessor()
    _ = processor.call(110, now: t0 + 0.00)
    _ = processor.call(100, now: t0 + 0.01)
    expect(processor.call(100, now: t0 + 0.161).current == 100, "confirmed release")
    expect(processor.call(105, now: t0 + 0.20).current == 100, "cooldown still active 39 ms after release")
    expect(processor.call(100, now: t0 + 0.30).current == 100, "idle during cooldown")
    expect(processor.call(105, now: t0 + 0.362).current == 105, "pinch after 200 ms cooldown")
}

func testConverterDropFollowsReleaseTiming() {
    let processor = makeProcessor()
    expect(edges(processor, 110, now: t0 + 0.00) == [.DragIndex], "grab on hold start")
    expect(edges(processor, 100, now: t0 + 0.01) == [], "no drop on the first idle")
    expect(edges(processor, 100, now: t0 + 0.10) == [], "no drop while release is pending")
    expect(edges(processor, 100, now: t0 + 0.161) == [.Drop], "drop on confirmed release")
}

func testConverterFistEndFollowsReleaseTiming() {
    let processor = makeProcessor()
    expect(edges(processor, 114, now: t0 + 0.00) == [.FistBegin], "fist begin")
    expect(edges(processor, 100, now: t0 + 0.05) == [], "fist stays held during pending release")
    expect(edges(processor, 100, now: t0 + 0.201) == [.FistEnd], "fist end after 150 ms idle")
}

func testSwipeLockoutAnyDirection() {
    let processor = makeProcessor()
    expect(processor.call(101, now: t0 + 0.00).current == 101, "first swipe emits")
    expect(processor.call(100, now: t0 + 0.05).current == 100, "idle after swipe starts cooldown")
    expect(processor.call(102, now: t0 + 0.21).current == 100, "swipe inside 300 ms is suppressed")
    expect(processor.call(100, now: t0 + 0.25).current == 100, "idle")
    expect(processor.call(103, now: t0 + 0.299).current == 100, "swipe at 299 ms is suppressed")
    expect(processor.call(104, now: t0 + 0.300).current == 104, "swipe at 300 ms emits")
}

func testSwipeLockoutReplacesIdleGating() {
    let processor = makeProcessor()
    expect(processor.call(101, now: t0 + 0.00).current == 101, "first swipe")
    expect(processor.call(102, now: t0 + 0.35).current == 102, "later swipe emits without an idle frame")
}

@main
struct GesturePostprocessorTestRunner {
    static func main() {
        testHoldReleaseUsesTime()
        testHoldReleaseCancelsOnNonIdle()
        testCooldownStartsAfterConfirmedRelease()
        testConverterDropFollowsReleaseTiming()
        testConverterFistEndFollowsReleaseTiming()
        testSwipeLockoutAnyDirection()
        testSwipeLockoutReplacesIdleGating()
        print("Gesture postprocessor tests passed.")
    }
}

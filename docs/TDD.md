# Test-driven development

Write a failing test before you write or change code in `Sources/`. The test states what a person sees or does. The code follows it.

## The loop

1. **Say the behavior in one sentence.** Use the shape `should <outcome> [when <situation>]` and the words of the effect: blast, ember, wind, shield.
2. **Make the sentence the test name.** Put the test in the folder that matches the source, such as `Tests/PremiereEffectsTests/Elements/ExplosionTests.swift`.
3. **Run it and see it fail.** A compile error counts only when it names the thing the test asks for, such as `type 'Blast' has no member 'aim'`.
4. **Write the least code that passes.** Then clean up while the tests stay green.
5. **Look at it.** Tests can't tell whether fire looks like fire. Compare rendered frames with the reference, then run the Gallery app.

```sh
swift test --filter Explosion   # one suite, while you work
swift test                      # everything, before you finish
```

## Names

Tests use Swift Testing and raw identifiers, which need Swift 6.2 or later. We develop with Swift 6.4.

```swift
@Suite("Explosion")
struct ExplosionTests {
    @Test func `should throw the fire along the swipe`() {
        var blast = Blast()
        blast.detonate(at: [0.3, 0.5], toward: [1, 0])
        let source = blast.advance(dt: 1 / 60)
        #expect(source.to.x > source.from.x)
        #expect(source.to.y == source.from.y)
    }
}
```

| Write | Instead of | Why |
| --- | --- | --- |
| `should go out when the finger lifts` | `follow(nil) sets isBurning to false` | Names the behavior, not the method |
| `should rest only when the smoke has cleared` | `test clearTime` | Says what must be true |
| `should explode again when tapped during a blast` | `handles retrigger` | Names the situation |

Pair a normal case with the case that limits it: a swipe aims the blast, and the wobble of a tap doesn't.

## What to test

Keep decisions in small value types that take time as an argument and return a value. Tests can then run seconds of animation instantly, without a screen or a GPU.

| Part of an effect | Example | How to check it |
| --- | --- | --- |
| Timing and state | `Blast`, `FireClock`, `ImpactField` | Advance time, then check the state |
| Input | `Blast.aim(from:)`, `CGSize.wind(from:in:)` | Check typical, tiny and extreme gestures |
| Geometry | `IrisMask`, `FluidGrid` | Check centers, edges and odd sizes |
| Shaders and views | `Fluid.metal`, `Explosion` | Render frames and look at them |

Check returned values and state rather than which functions were called. When a visual bug comes from a decision in Swift, add a test for it before you fix it. Changes to documentation, demos, or only the look of a shader don't need a new test.

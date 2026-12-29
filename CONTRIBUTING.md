# Contributing to Premiere Effects

Start with a visual example. A short screen recording makes the timing, gesture and intended result easy to review.

## Where an effect goes

Group effects by what the person using the app sees or does. The implementation can use SwiftUI, Canvas, Metal or a combination.

| Group | Belongs here | Example |
| --- | --- | --- |
| Interactions | Responses to taps, gestures or input | Shield |
| Elements | Fire, smoke and other natural forces | Fire, Fireball, Explosion, Incense, Frozen Splash |
| Lenses | What a camera adds to light | Anamorphic Flare, Streak Flare |
| Materials | Surface finishes and lighting | Foil |
| Transitions | How views appear, disappear or change | Iris |

Add a group when the first example for it is ready. Keep variants of one effect together, as Shield does with liquid and glass.

1. Add a folder under `Sources/PremiereEffects/<Group>/<Effect>`. Document the public API. Put Metal files next to the Swift code, list them in `Package.swift`, and load them with `ShaderLibrary.bundle(.module)`.
2. Cover the effect’s behavior in `Tests/PremiereEffectsTests/<Group>`. Write the test first, as described in [test-driven development](docs/TDD.md).
   Effects made of fire, smoke or gas can share the solver in `Elements/Fluid`. Describe what burns with a `FluidScript`.
3. Put the interactive example in `Examples/Gallery/Gallery/<Group>`. Add a link to its group in `GalleryApp.swift`. Offer variants as a picker in the example rather than as separate links. Include a clear gesture hint and respect Reduce Motion.
4. Regenerate the checked-in Xcode project with `cd Examples/Gallery && xcodegen generate` after adding or removing demo files. Commit the project changes.
5. Save a short recording as `assets/recordings/<effect>.mp4` and link it from the gallery table in the README. List public references, such as papers and openly licensed photos, in the README rather than social media posts. Use only code and media you have permission to share.

## Check your changes

Run these commands from the repository root with Xcode 26 or later and its Metal toolchain installed.

```sh
swift test
xcodebuild -project Examples/Gallery/Gallery.xcodeproj \
  -scheme Gallery -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

Open the Gallery scheme on an iOS 26 or later simulator to check the effect in motion. Include the device and OS version with your recording.

Contributions use the [Apache License 2.0](LICENSE).

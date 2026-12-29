---
name: create-effect
description: |
  Create or refine a visual effect in the Premiere Effects Swift package, from a
  reference video, post, image or description to a tested SwiftUI effect with a
  Gallery demo and a recording. Use when asked to make "an effect like this", to
  add fire, smoke, an explosion, a material, a transition or a touch interaction
  to this package, or to make an existing effect look closer to its reference.
  Not for using a finished effect in an app; the README covers that.
---

# Create an effect

The work is a loop: **study the reference → test the behavior → build → compare frames**. Most of the quality comes from the last step, so expect to repeat it.

## 1. Study the reference

Get the clip itself, then look at real frames. A post or thumbnail hides motion and timing.

```sh
skills/create-effect/scripts/frames.sh clip.mp4 out.png          # 9 frames across the clip
skills/create-effect/scripts/frames.sh clip.mp4 out.png 0 0.8    # 9 frames from the first 0.8 s
```

If a post has several clips, ask which one matters or say which one you chose. Write down what you see before you code:

- **Shape and motion:** What moves first? Is there a direction? Is it symmetric?
- **Timing:** When does it start, peak and end?
- **Light:** What glows, what blocks light, and what does it light up nearby?
- **Color:** The brightest, middle and darkest colors.
- **Small parts:** Sparks, fragments, trails and edges.
- **Input:** What would a finger do here?

Use a reference for its look, and write your own code. If its source is visible but has no license, don't copy it. In the README, list public references: papers for the methods you used, and openly licensed photos or videos of the real thing, with their authors and licenses. Leave out social media posts.

## 2. Choose a technique

Pick the simplest one that can produce the motion.

| Look | Technique | Start from |
| --- | --- | --- |
| Finish, tint or shine on a view | `colorEffect` shader | `Materials/Foil` |
| Ripples or refraction of a view | `layerEffect` shader | `Interactions/Shield` |
| Light that spreads far from its source, such as flares and glow | A few `layerEffect` passes, each reaching eight times farther | `Lenses/Flare` |
| Reveal or hide a view | `Shape` or modifier transition | `Transitions/Iris` |
| Glow or flame that repeats and reacts a little | Ray-marched `colorEffect` | `Elements/Fire` |
| Smoke, fire or gas that swirls and remembers touch | 3D simulation with a `FluidScript` | `Elements/Fireball`, `Elements/Explosion` |
| Thin smoke, silk or ink with sharp folds | Hundreds of soft filaments that flow with the air and add up | `Elements/Incense` |
| Drops or grains that each leave a trail in the air | The same simulation with droplets | `Elements/FrozenSplash` |

For the last row, read [references/fluid.md](references/fluid.md) first.

## 3. Test the behavior first

Follow [docs/TDD.md](../../docs/TDD.md). Put timing, input and geometry in a value type, write `` `should …` `` tests for it, and see them fail before you write the code.

## 4. Build it

- Put the effect in `Sources/PremiereEffects/<Group>/<Effect>` and list new Metal files in `Package.swift`.
- Keep the public API small: a view or modifier, with documented parameters.
- Keep the background transparent with premultiplied alpha. Scenery belongs in the demo.
- Draw soft effects at a lower resolution. A full-screen ray march at 3x is too slow for a phone. So is a full-screen `layerEffect`, even with a simple shader. When an effect is slow, switch its parts off one by one on a device to find the cause.
- Stop work when nothing is visible or moving. Give the view an accessibility label, and an action if a tap does something.

## 5. Compare frames

Render your effect and view it next to the reference at the same moments and the same aspect ratio. For effects that use the fluid solver:

```sh
skills/create-effect/scripts/preview-blast.sh out.png
```

List the differences in order of how much they matter: silhouette and motion, then timing, brightness and contrast, color, and small detail. Fix the first few, render again, and repeat until what's left is taste. Zoom in on both, since jagged edges and flat fills hide at normal size. Look for repeated patterns, hard edges at the frame, banding, and color that has washed out to white.

## 6. Finish

1. Add `Examples/Gallery/Gallery/<Group>/<Effect>Study.swift` with a gesture hint, and link it in `GalleryApp.swift`. Turn off automatic motion when Reduce Motion is on. Then run `cd Examples/Gallery && xcodegen generate`.
2. Run the checks in [CONTRIBUTING.md](../../CONTRIBUTING.md#check-your-changes), and try the gesture in a simulator.
3. Save a recording as `assets/recordings/<effect>.mp4`:

   ```sh
   skills/create-effect/scripts/record.sh <simulator-udid> <effect> 10
   ```

4. Update the README table, usage and references, and the changelog.

Tell the user what you compared, what still differs, and whether you measured speed on a real device. A simulator uses the Mac's GPU, so it says nothing about a phone.

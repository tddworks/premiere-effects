# The fluid solver

`Elements/Fluid` simulates air in a slab of cells and carries smoke and heat through it. Effects don't touch the solver. They describe what burns, and the solver does the rest.

## Add an effect

1. Write a value type that conforms to `FluidScript`. Each frame, `advance(dt:)` returns a `FluidSource`. `isResting` tells the renderer when it can stop.
2. Test that type. `ExplosionTests.swift` shows the pattern.
3. Show it with `FluidView(size:floor:isPaused:script:update:)`. Pass touches to the script in `update`.

Positions are unit coordinates of the view with y pointing down. Lengths are fractions of the view's short side, so the effect looks the same at every size.

## Controls

| To change | Adjust |
| --- | --- |
| Size of the fire | `FluidSource.radius`, then `expansion` |
| Direction | The distance from `from` to `to`; the air takes on that speed |
| Raggedness | `churn` |
| Sparks | `embers`, the chance that each idle ember is thrown |
| Burning pieces with trails | `fragments`, at most four |
| Drops that leave vapor along their path | `pour`, with a look whose `medium` is `.frost` |
| Silky strands of smoke instead of a cloud | `thread`, with a look whose `medium` is `.silk` |
| Light and landing on the ground | `floor` on `FluidView` |
| How long orange fire burns | `FluidSource.fuel`; vary it during a burst so that one part outlasts the rest |
| How fast fire cools or uses fuel | `FluidLook.cooling`; lower burns longer |
| How fast it rises | `FluidLook.lift` |
| How long smoke stays | `FluidLook.clearing`; lower stays longer |
| Color | `FluidLook.blaze` mixes the blue and orange palettes in `Fluid.metal` |

Change one or two values per render. Raising several at once makes it hard to tell what helped.

## Problems and causes

| You see | Likely cause |
| --- | --- |
| Fire that fades everywhere at once | The same `fuel` throughout; give the front more than the trail |
| A smooth ball | Too little `churn`, or fuel with no noise |
| Large smooth sheets | Swirl at a scale that is too big; move it to finer scales |
| Zigzags or a woven pattern | Detail made from sines; use `noise` instead |
| Fire that looks like clay | Too much shading on hot gas, or soot that absorbs too much |
| Pale pink fire | Too much green and blue in the flame color, or too much brightness overall |
| Straight streaks, blocks or fine hatching when enlarged | Traces of the grid; pass `style: .smooth` to `FluidView` |
| Hard, dotted or jagged edges on thin smoke | It is drawn as a surface; draw a soft blot for each point, stretched toward its neighbors, and add them up |
| Thin smoke that kinks instead of curling | Vortices that don't travel with the smoke; move them at the speed it rises |
| A box or diamond around the glow | A blur with too few sample directions |
| The whole screen fills | `expansion` or `radius` is too high |

## Speed

Cost grows with the number of cells (`FluidGrid`), pressure steps, and pixels drawn (the 1.25 scale in `FluidView`). When you add uniforms, keep `FluidUniforms` in Swift and `Fluid` in Metal in the same order. Check every effect that shares the solver after you change it.

A function whose name ends in `Smooth` or `Frost` replaces the plain one in that variant. Shader functions with a `Smooth` twin share one template. Keep them as separate entry points. A function constant changes how the compiler rounds, and a simulation turns that into a different picture.

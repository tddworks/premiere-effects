<p align="center"><img src="assets/logo/black-hole/icon.png" width="128" alt="A glass letter P. Smoke rises from an ember into a black hole."></p>

<h1 align="center">Premiere Effects</h1>

<p align="center">Fire, smoke, ice, glass and light you can touch.<br>Interactive SwiftUI and Metal effects for iOS and macOS.</p>

<p align="center">
  <a href="https://github.com/tddworks/premiere-effects/actions/workflows/ci.yml"><img src="https://github.com/tddworks/premiere-effects/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/Swift-6-orange?logo=swift" alt="Swift 6">
  <img src="https://img.shields.io/badge/iOS-17%2B-1677dd?logo=apple" alt="iOS 17+">
  <img src="https://img.shields.io/badge/macOS-14%2B-1677dd?logo=apple" alt="macOS 14+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-blue" alt="Apache 2.0"></a>
</p>

<p align="center"><img src="assets/gallery.webp" width="828" alt="Effects in motion. Top: an explosion, boiling water freezing in the air, incense smoke in a breeze and a blue fireball. Bottom: a glass shield, a colorful flame, rainbow foil and incense smoke in still air."></p>

## Gallery

| Group | Effect | Try it |
| --- | --- | --- |
| [Interactions](Sources/PremiereEffects/Interactions) | [Shield](Sources/PremiereEffects/Interactions/Shield) | Tap a sphere to send a liquid wave around it or fracture its glass shell. [Demo](Examples/Gallery/Gallery/Interactions/ShieldStudy.swift) |
| [Elements](Sources/PremiereEffects/Elements) | [Fire](Sources/PremiereEffects/Elements/Fire) | Drag to blow a volumetric flame sideways, then let it spring back. [Demo](Examples/Gallery/Gallery/Elements/FireStudy.swift) · [Video](assets/recordings/fire.mp4) |
| [Elements](Sources/PremiereEffects/Elements) | [Fireball](Sources/PremiereEffects/Elements/Fireball) | Swing a blue fireball through smoke simulated in 3D. [Demo](Examples/Gallery/Gallery/Elements/FireballStudy.swift) · [Video](assets/recordings/fireball.mp4) |
| [Elements](Sources/PremiereEffects/Elements) | [Explosion](Sources/PremiereEffects/Elements/Explosion) | Tap for a blast, or swipe to throw its fire, fragments and embers. [Demo](Examples/Gallery/Gallery/Elements/ExplosionStudy.swift) · [Video](assets/recordings/explosion.mp4) |
| [Elements](Sources/PremiereEffects/Elements) | [Incense](Sources/PremiereEffects/Elements/Incense) | Drag through a thin thread of smoke that folds and curls. [Demo](Examples/Gallery/Gallery/Elements/IncenseStudy.swift) · [Video](assets/recordings/incense.mp4) |
| [Elements](Sources/PremiereEffects/Elements) | [Frozen Splash](Sources/PremiereEffects/Elements/FrozenSplash) | Throw boiling water into icy air and watch it turn into a cloud. [Demo](Examples/Gallery/Gallery/Elements/FrozenSplashStudy.swift) · [Video](assets/recordings/frozen-splash.mp4) |
| [Lenses](Sources/PremiereEffects/Lenses) | [Anamorphic Flare](Sources/PremiereEffects/Lenses/Flare) | Stretch lights into long blue streaks, as movie lenses do. [Demo](Examples/Gallery/Gallery/Lenses/FlareStudy.swift) · [Video](assets/recordings/anamorphic-flare.mp4) |
| [Lenses](Sources/PremiereEffects/Lenses) | [Streak Flare](Sources/PremiereEffects/Lenses/Flare) | Shoot rays out of every light, like a star filter. [Demo](Examples/Gallery/Gallery/Lenses/FlareStudy.swift) · [Video](assets/recordings/streak-flare.mp4) |
| [Materials](Sources/PremiereEffects/Materials) | [Foil](Sources/PremiereEffects/Materials/Foil) | Drag across a card to move its iridescent highlight. [Demo](Examples/Gallery/Gallery/Materials/FoilStudy.swift) |
| [Transitions](Sources/PremiereEffects/Transitions) | [Iris](Sources/PremiereEffects/Transitions/Iris) | Tap the sky to reveal the night through an expanding circle. [Demo](Examples/Gallery/Gallery/Transitions/IrisStudy.swift) |

To try them all, open the included [Gallery project](Examples/Gallery) in Xcode 26 or later. Run the **Gallery** scheme on an iOS 26 or later simulator. The app uses the local package.

```sh
git clone https://github.com/tddworks/premiere-effects.git
open premiere-effects/Examples/Gallery/Gallery.xcodeproj
```

## Install

Add `https://github.com/tddworks/premiere-effects.git` in Xcode under **File → Add Package Dependencies**. Select **PremiereEffects** for your target.

For a Swift package, add this dependency and link the product below.

```swift
.package(url: "https://github.com/tddworks/premiere-effects.git", from: "0.1.0")
```

```swift
.product(name: "PremiereEffects", package: "premiere-effects")
```

The library targets iOS 17 and macOS 14 or later. It has no third-party dependencies. Xcode compiles the Metal shaders into the package resource bundle. If the Metal toolchain is missing, install it in **Xcode → Settings → Components**.

## Use an effect

Import `SwiftUI` and `PremiereEffects` in each file that uses an effect.

### Shield

Wrap a SwiftUI view in a circular shield. Switch to `.glass` for branching fractures. Up to three impacts can overlap.

```swift
ProtectionShield(material: .liquid) {
    Image(systemName: "bolt.fill")
        .font(.system(size: 76))
        .foregroundStyle(.yellow)
}
.frame(width: 240, height: 240)
```

### Fire

Place a flame over any view. Its background is transparent. Choose `.spectrum` or `.ember`, and pause it when Reduce Motion is on.

```swift
@Environment(\.accessibilityReduceMotion) private var reduceMotion

var body: some View {
    Fire(palette: .ember, isPaused: reduceMotion)
        .frame(width: 320, height: 480)
        .background(.black)
}
```

### Fireball

Give the smoke plenty of room and a mid-tone background. The simulation runs on the GPU while the view is on screen, so show one large fireball at a time. For softer smoke without a pixel texture, use `Fireball(style: .smooth)`. It takes about a third more GPU time. [Video](assets/recordings/fireball-smooth.mp4)

```swift
Fireball(autoplay: true)
    .background(Color(white: 0.3))
    .ignoresSafeArea()
```

### Explosion

Tap for a burst that rises, or swipe to throw the fire. Set `floor` to where the ground begins in your scene, so that fire lights it and embers land on it. The simulation stops by itself once the smoke clears. For softer smoke without a pixel texture, use `Explosion(style: .smooth)`. It takes about a third more GPU time. [Video](assets/recordings/explosion-smooth.mp4)

```swift
Explosion(floor: 0.8)
    .background(.black)
    .ignoresSafeArea()
```

### Incense

Set where the smoke rises from, its color, and a `breeze` from -1 to 1. The smoke adds light, so place it over something dark.

```swift
Incense(from: UnitPoint(x: 0.5, y: 0.8), tint: .purple, breeze: 0.5)
    .background(.black)
    .ignoresSafeArea()
```

### Frozen Splash

Tap to throw a cup overhead, or swipe to aim it. Vapor is white, so give it a darker sky. Set `floor` to where the ground begins, so that ice comes to rest on it.

```swift
FrozenSplash(floor: 0.8)
    .background(Color(red: 0.2, green: 0.35, blue: 0.55))
    .ignoresSafeArea()
```

### Flares

Both lenses find the bright lights in a view by themselves. Use them on photos, drawings or moving scenes.

```swift
Image("night-street").resizable().scaledToFit()
    .anamorphicFlare(amount: 0.8)

Image("night-street").resizable().scaledToFit()
    .streakFlare(rays: 6, angle: .degrees(20))
```

`anamorphicFlare` also bends the edges and frames the picture at 2.39:1. Pass `hasBars: false` to leave out the bars. The lenses can't see into views that UIKit or AppKit draws, such as video players and maps.

### Foil

Drive the light position with a value between zero and one. The shader preserves the view’s alpha, so the foil also works on text and symbols.

```swift
@State private var light = 0.5

var body: some View {
    VStack {
        RoundedRectangle(cornerRadius: 24)
            .fill(.gray)
            .foil(position: light, intensity: 0.85)
            .frame(width: 280, height: 176)
        Slider(value: $light)
    }
}
```

### Iris

Choose a reveal origin using a SwiftUI unit point. The circle grows far enough to cover the most distant corner.

```swift
@State private var visible = false

var body: some View {
    ZStack {
        Color.orange
        if visible {
            Color.indigo.transition(.iris(from: .bottomLeading))
        }
    }
    .onTapGesture {
        withAnimation(.easeInOut(duration: 0.7)) { visible.toggle() }
    }
}
```

## References

These open photos and videos show the real thing, for comparison with the effects:

| Effect | Reference | Author | License |
| --- | --- | --- | --- |
| Fire | [Smoke Photography 5](https://commons.wikimedia.org/wiki/File:Smoke_Photography_5.jpg) | Benjamin Nelson | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/) |
| Explosion | [A fireball at a training range](https://commons.wikimedia.org/wiki/File:%27Breacher_you_have_control!%27_120110-M-WC184-004.jpg) | Lance Cpl. Austin Long | Public domain |
| Incense | [Smoke by THOR](https://commons.wikimedia.org/wiki/File:Smoke_by_THOR.jpg), in still air | THOR | [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/) |
| Incense | [Smoke](https://commons.wikimedia.org/wiki/File:Smoke_%2832985211%29.jpeg), in a draft | Mark Bucayan | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| Frozen Splash | [Boiling water in freezing cold air](https://commons.wikimedia.org/wiki/File:Boiling_water_in_freezing_cold_air.jpg) | Bylo4ka | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Frozen Splash | [Boiling water thrown into cold air](https://commons.wikimedia.org/wiki/File:Boiling_water_thrown_into_cold_air.webm), video | Sillerkiil | [CC0](https://creativecommons.org/publicdomain/zero/1.0/) |

Cropped copies that we compare against are in [assets/references](assets/references), with their credits.

The smoke solver builds on published methods:

- [Stable Fluids](https://doi.org/10.1145/311535.311548), Stam, 1999: moving air and smoke without instability.
- [Visual Simulation of Smoke](https://doi.org/10.1145/383259.383260), Fedkiw, Stam and Jensen, 2001: keeping small swirls alive.
- [Animating Suspended Particle Explosions](https://doi.org/10.1145/882262.882336), Feldman, O’Brien and Arikan, 2003: gas that expands as it burns.
- [An Unconditionally Stable MacCormack Method](https://doi.org/10.1007/s10915-007-9166-4), Selle and others, 2007: sharper smoke.
- [Real-Time Simulation and Rendering of 3D Fluids](https://developer.nvidia.com/gpugems/gpugems3/part-v-physics-simulation/chapter-30-real-time-simulation-and-rendering-3d-fluids), GPU Gems 3: solving and drawing it on the GPU.

The preview at the top was recorded from the Gallery app on an iPhone 17 Pro simulator.

## Create an effect with an agent

The [create-effect](skills/create-effect/SKILL.md) skill guides a coding agent from a reference video to a tested effect with a demo and a recording. Claude Code finds it when you open this repository. Ask for an effect and share a link or a clip.

[Contributing](CONTRIBUTING.md) · [Changelog](CHANGELOG.md) · [Apache License 2.0](LICENSE)

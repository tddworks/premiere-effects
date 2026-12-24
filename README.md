<h1 align="center">Premiere Effects</h1>

<p align="center">Interactive SwiftUI effects for iOS and macOS. Explore by interaction, material, or transition.</p>

<p align="center">
  <a href="https://github.com/tddworks/premiere-effects/actions/workflows/ci.yml"><img src="https://github.com/tddworks/premiere-effects/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/Swift-6-orange?logo=swift" alt="Swift 6">
  <img src="https://img.shields.io/badge/iOS-17%2B-1677dd?logo=apple" alt="iOS 17+">
  <img src="https://img.shields.io/badge/macOS-14%2B-1677dd?logo=apple" alt="macOS 14+">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-blue" alt="Apache 2.0"></a>
</p>

<p align="center"><img src="assets/gallery.gif" width="828" alt="From left to right, a shield ripples and fractures, rainbow foil moves across a pass, and an iris changes day into night."></p>

## Gallery

| Group | Effect | Try it |
| --- | --- | --- |
| [Interactions](Sources/PremiereEffects/Interactions) | [Shield](Sources/PremiereEffects/Interactions/Shield) | Tap a sphere to send a liquid wave around it or fracture its glass shell. [Demo](Examples/Gallery/Gallery/Interactions/ShieldStudy.swift) |
| [Materials](Sources/PremiereEffects/Materials) | [Foil](Sources/PremiereEffects/Materials/Foil) | Drag across a card to move its iridescent highlight. [Demo](Examples/Gallery/Gallery/Materials/FoilStudy.swift) |
| [Transitions](Sources/PremiereEffects/Transitions) | [Iris](Sources/PremiereEffects/Transitions/Iris) | Tap the sky to reveal the night through an expanding circle. [Demo](Examples/Gallery/Gallery/Transitions/IrisStudy.swift) |

To try all three, open the included [Gallery project](Examples/Gallery) in Xcode 26 or later. Run the **Gallery** scheme on an iOS 26 or later simulator. The app uses the local package.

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

## Credits

Shield draws visual inspiration from [FX102’s shield studies](https://x.com/kyeonghoonm/status/2135415817693245688). The preview shows the SwiftUI Gallery running on an iPhone 17 Pro simulator.

[Contributing](CONTRIBUTING.md) · [Changelog](CHANGELOG.md) · [Apache License 2.0](LICENSE)

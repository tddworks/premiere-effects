// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PremiereEffects",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "PremiereEffects", targets: ["PremiereEffects"])
    ],
    targets: [
        .target(
            name: "PremiereEffects",
            resources: [
                .process("Elements/Fire/Fire.metal"),
                .process("Elements/Fluid/Fluid.metal"),
                .process("Interactions/Shield/Shield.metal"),
                .process("Lenses/Flare/Flare.metal"),
                .process("Materials/Foil/Foil.metal")
            ]
        ),
        .testTarget(name: "PremiereEffectsTests", dependencies: ["PremiereEffects"])
    ]
)

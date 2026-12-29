import SwiftUI

/// The colors of a flame, from its base to its tip.
public enum FirePalette: Sendable {
    /// Cyan through magenta to yellow.
    case spectrum
    /// Gold through orange to red.
    case ember
}

/// A volumetric flame that bends as you drag across it.
///
/// The background is transparent. The flame rises from the bottom edge,
/// so align that edge with the source of the fire.
public struct Fire: View {
    private let palette: FirePalette
    private let isPaused: Bool

    /// Creates a flame. A paused flame holds its shape and still responds to drags.
    public init(palette: FirePalette = .spectrum, isPaused: Bool = false) {
        self.palette = palette
        self.isPaused = isPaused
    }

    @State private var clock = FireClock()
    @GestureState(resetTransaction: Transaction(animation: .spring(duration: 0.9, bounce: 0.45)))
    private var wind = CGSize.zero

    public var body: some View {
        GeometryReader { geometry in
            TimelineView(.animation(minimumInterval: 1 / 60, paused: isPaused)) { timeline in
                Flame(palette: palette, time: clock.time(at: timeline.date), wind: wind)
            }
            .contentShape(.rect)
            .gesture(
                DragGesture().updating($wind) { drag, wind, transaction in
                    transaction.animation = .interactiveSpring
                    wind = .wind(from: drag.translation, in: geometry.size)
                })
        }
        .onChange(of: isPaused, initial: true) { _, paused in
            if paused { clock.pause(at: .now) } else { clock.resume(at: .now) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Fire", bundle: .module))
        .accessibilityAddTraits(.isImage)
    }
}

/// Counts only the time spent burning, so a resumed flame continues from the same shape.
struct FireClock {
    // Start with a developed flame, since a paused view shows this moment.
    private var elapsed: TimeInterval = 2
    private var resumed: Date?

    func time(at date: Date) -> TimeInterval {
        elapsed + (resumed.map { max(0, date.timeIntervalSince($0)) } ?? 0)
    }

    mutating func resume(at date: Date) {
        if resumed == nil { resumed = date }
    }

    mutating func pause(at date: Date) {
        elapsed = time(at: date)
        resumed = nil
    }
}

extension CGSize {
    /// Converts a drag to a wind between -1 and 1 on each axis, with up as positive.
    static func wind(from translation: CGSize, in size: CGSize) -> CGSize {
        func strength(_ distance: CGFloat, _ length: CGFloat) -> CGFloat {
            min(max(2 * distance / max(1, length), -1), 1)
        }
        return CGSize(
            width: strength(translation.width, size.width),
            height: strength(-translation.height, size.height))
    }
}

private struct Flame: Animatable {
    let palette: FirePalette
    let time: TimeInterval
    var wind: CGSize
    @Environment(\.displayScale) private var displayScale

    var animatableData: CGSize.AnimatableData {
        get { wind.animatableData }
        set { wind.animatableData = newValue }
    }
}

extension Flame: View {
    var body: some View {
        GeometryReader { geometry in
            // Ray marching is costly and the flame is soft, so draw fewer pixels and enlarge them.
            let scale = max(1, displayScale / 1.25)
            Rectangle()
                .fill(.white)
                .frame(width: geometry.size.width / scale, height: geometry.size.height / scale)
                .colorEffect(
                    ShaderLibrary.bundle(.module).fireVolume(
                        .boundingRect, .float(time), .float2(wind), .float(palette == .ember ? 1 : 0)
                    )
                )
                .drawingGroup()
                .scaleEffect(scale, anchor: .topLeading)
        }
    }
}

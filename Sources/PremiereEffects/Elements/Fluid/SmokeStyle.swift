/// How an effect renders its smoke and fire.
public enum SmokeStyle: Sendable {
    /// Busy detail with a visible texture. The fastest style.
    case original
    /// Soft, flowing smoke without a pixel pattern. Takes about a third more GPU time.
    case smooth
}

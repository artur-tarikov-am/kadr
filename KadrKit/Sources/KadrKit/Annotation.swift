import CoreGraphics

public enum Tool: String, CaseIterable, Codable, Sendable {
    case arrow, rectangle, censor
}

public enum Ink: String, CaseIterable, Codable, Sendable {
    case red, yellow, green, blue

    public var color: CGColor {
        switch self {
        case .red: CGColor(srgbRed: 1.00, green: 0.20, blue: 0.18, alpha: 1)
        case .yellow: CGColor(srgbRed: 1.00, green: 0.80, blue: 0.00, alpha: 1)
        case .green: CGColor(srgbRed: 0.15, green: 0.75, blue: 0.30, alpha: 1)
        case .blue: CGColor(srgbRed: 0.05, green: 0.50, blue: 1.00, alpha: 1)
        }
    }
}

public enum Annotation: Equatable, Sendable {
    case arrow(from: CGPoint, to: CGPoint, Ink)
    case rectangle(CGRect, Ink)
    case censor(CGRect)
}

public struct Pen: Sendable {
    public var tool = Tool.arrow
    public var ink = Ink.red

    public init() {}

    /// Nothing for a click or a twitch of the hand.
    public func annotation(from start: CGPoint, to end: CGPoint) -> Annotation? {
        guard hypot(end.x - start.x, end.y - start.y) >= 4 else { return nil }
        return switch tool {
        case .arrow: .arrow(from: start, to: end, ink)
        case .rectangle: .rectangle(CGRect(from: start, to: end), ink)
        case .censor: .censor(CGRect(from: start, to: end))
        }
    }
}

import Foundation

/// Editor zoom, 10%–500% in 10% steps, as in Notepad.
public struct Zoom: Codable, Equatable, Sendable {
    public static let minimum = 10
    public static let maximum = 500
    public static let step = 10
    public static let actualSize = Zoom(percent: 100)

    public private(set) var percent: Int

    public init(percent: Int) {
        self.percent = min(max(percent, Self.minimum), Self.maximum)
    }

    public var factor: Double { Double(percent) / 100 }

    /// The next step up, snapping to a multiple of 10.
    public func zoomedIn() -> Zoom {
        Zoom(percent: (percent / Self.step + 1) * Self.step)
    }

    /// The next step down, snapping to a multiple of 10.
    public func zoomedOut() -> Zoom {
        let snapped = percent % Self.step == 0 ? percent - Self.step : (percent / Self.step) * Self.step
        return Zoom(percent: snapped)
    }

    public var label: String { "\(percent)%" }

    /// The font point size at this zoom.
    public func scaled(_ pointSize: Double) -> Double {
        max(1, pointSize * factor)
    }
}

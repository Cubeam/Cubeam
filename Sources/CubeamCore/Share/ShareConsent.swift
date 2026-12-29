import Foundation

/// What the person has answered, and to which terms. A yes holds for the very terms that were read and for no others:
/// with new ones the sending stops by itself, and nobody's silence is taken for a yes.
public struct ShareConsent: Sendable, Equatable {
    public let isOn: Bool
    /// The number of the terms that were answered. 0: nobody has been asked yet.
    public let answered: Int
    public init(isOn: Bool, answered: Int) { self.isOn = isOn; self.answered = answered }

    public func holds(for terms: Int) -> Bool { isOn && answered == terms }
    /// Whoever has agreed is asked again when the terms change. A no stays a no; it can be taken back in Settings.
    public func isAskedAgain(for terms: Int) -> Bool { answered == 0 || isOn && answered < terms }
}

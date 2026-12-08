import SwiftUI

/// Every spacing, size and colour the sample sets, in one place. The rest is
/// the system's own styling.
enum Theme {
    enum Spacing {
        static let small: CGFloat = 4
        static let medium: CGFloat = 8
    }

    enum Size {
        static let meterHeight: CGFloat = 12
        static let photoMaxHeight: CGFloat = 320
        static let scriptMinHeight: CGFloat = 140
        /// The glass camera's picture shape.
        static let videoAspect: CGFloat = 16.0 / 9.0
        /// The smallest side of a copied photo or video in the album grid.
        static let albumTile: CGFloat = 96
        /// Keeps white marks readable on a light picture.
        static let tileShadow: CGFloat = 2
    }

    enum Count {
        /// The wearer's gestures the controls screen lists.
        static let gesturesKept = 20
    }

    enum Timing {
        /// Between words when the AI screen demo types a reply out.
        static let typingStep = Duration.milliseconds(250)
    }

    /// Log lines: small and fixed-width, so columns line up.
    static let logFont = Font.caption.monospaced()
    static let cornerRadius: CGFloat = 6
    static let error = Color.red
    static let good = Color.green
    static let busy = Color.orange
    static let meterTrack = Color.secondary.opacity(0.2)
    static let meterFill = Color.accentColor
}
